"""Windows entry-point discovery contracts; fake engine files are never executed."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
RESOLVER = ROOT / "tools/resolve_godot.ps1"
ENGINE_NAME = "Godot_v4.7.2-stable_win64_console.exe"
POWERSHELL = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32/WindowsPowerShell/v1.0/powershell.exe"


class GodotEntryPoints(unittest.TestCase):
    def setUp(self):
        scratch = (ROOT / ".local/WorktreeSetup").resolve()
        self.assertTrue(scratch.is_relative_to(ROOT))
        scratch.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(prefix="locator-", dir=scratch)
        self.base = Path(temporary.name).resolve()
        self.assertTrue(self.base.is_relative_to(scratch))
        self.addCleanup(temporary.cleanup)
        self.checkout = self.base / "工作树 with spaces"
        (self.checkout / "tools").mkdir(parents=True)
        self.resolver = self.checkout / "tools/resolve_godot.ps1"
        shutil.copyfile(RESOLVER, self.resolver)

    def engine(self, checkout, gui=False):
        name = ENGINE_NAME.replace("_console", "") if gui else ENGINE_NAME
        engine = checkout / ".tools/godot" / name
        engine.parent.mkdir(parents=True, exist_ok=True)
        engine.touch()
        return engine.resolve()

    def run_resolver(self, override=None, resolver=None, gui=False):
        env = dict(os.environ)
        env.pop("SGS_GODOT_EXE", None)
        if override is not None:
            env["SGS_GODOT_EXE"] = str(override)
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
        return subprocess.run(
            [str(POWERSHELL), "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(resolver or self.resolver),
             *(["-Gui"] if gui else [])],
            cwd=self.base, env=env, capture_output=True, encoding="utf-8", timeout=15, startupinfo=startup,
        )

    def assert_resolved(self, result, expected):
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(Path(result.stdout.strip()), expected)

    def link_main_checkout(self):
        main = self.base / "主仓库 with spaces"
        metadata = main / ".git/worktrees/test"
        metadata.mkdir(parents=True)
        (metadata / "commondir").write_text("../..\n", encoding="utf-8")
        relative = os.path.relpath(metadata, self.checkout)
        # Git pointer files are UTF-8, independent of the Windows system locale.
        (self.checkout / ".git").write_text("gitdir: " + relative + "\n", encoding="utf-8")
        return main

    def test_local_engine_without_git(self):
        expected = self.engine(self.checkout)
        self.assert_resolved(self.run_resolver(), expected)

    def test_gui_and_console_select_separate_engines(self):
        console = self.engine(self.checkout)
        gui = self.engine(self.checkout, gui=True)
        self.assert_resolved(self.run_resolver(), console)
        self.assert_resolved(self.run_resolver(gui=True), gui)

    def test_explicit_absolute_override(self):
        local = self.engine(self.checkout)
        external = self.engine(self.base / "custom engine")
        self.assertNotEqual(local, external)
        self.assert_resolved(self.run_resolver(external), external)

    def test_relative_override_uses_checkout_not_cwd(self):
        expected = self.engine(self.checkout)
        self.assert_resolved(self.run_resolver(".tools/godot/" + ENGINE_NAME), expected)

    def test_invalid_override_never_falls_back(self):
        self.engine(self.checkout)
        result = self.run_resolver("absent.exe")
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")

    def test_wrapper_script_override_rejected(self):
        wrapper = self.checkout / "godot.cmd"
        wrapper.write_text("@echo off\n", encoding="ascii")
        self.assertEqual(self.run_resolver(wrapper).returncode, 2)

    def test_linked_worktree_discovers_main_engine(self):
        expected = self.engine(self.link_main_checkout())
        self.assert_resolved(self.run_resolver(), expected)

    def test_local_engine_wins_over_main_engine(self):
        self.engine(self.link_main_checkout())
        expected = self.engine(self.checkout)
        self.assert_resolved(self.run_resolver(), expected)

    def test_missing_engine_has_actionable_error(self):
        result = self.run_resolver()
        self.assertEqual(result.returncode, 2)
        self.assertIn("SGS_GODOT_EXE", result.stderr)

    def test_batch_entries_propagate_missing_engine_without_pause(self):
        env = dict(os.environ, SGS_GODOT_EXE=str(self.base / "absent.exe"))
        entries = ["tools/godot.cmd", "开始试玩.cmd", "打开项目编辑器.cmd", "检查基础功能.cmd",
                   "检查F2黄金路径.cmd", "检查F5整局.cmd", "检查F6三档AI.cmd"]
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
        for entry in entries:
            with self.subTest(entry=entry):
                result = subprocess.run(
                    [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c", str(ROOT / entry), "--no-pause"],
                    cwd=self.base, env=env, capture_output=True, timeout=15, startupinfo=startup,
                )
                self.assertNotEqual(result.returncode, 0, result.stdout)
                self.assertIn(b"SGS_GODOT_EXE", result.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
