"""Snapshot guard checks: safe restore, no overwrite, and drift detection."""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools"))
spec=importlib.util.spec_from_file_location("debug_baseline",ROOT/"tools/debug_baseline.py")
baseline=importlib.util.module_from_spec(spec)
spec.loader.exec_module(baseline)

class BaselineGuards(unittest.TestCase):
    def setUp(self):
        scratch=ROOT/".local/DebugBaseline/tests"
        scratch.mkdir(parents=True,exist_ok=True)
        temp=tempfile.TemporaryDirectory(dir=scratch)
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name)
        self.source=self.root/"source"
        (self.source/"src").mkdir(parents=True)
        (self.source/"src/main.gd").write_bytes(b"extends RefCounted\r\n")
        (self.source/"project.godot").write_bytes(b"config_version=5\n")
        self.package=self.root/"package"
        self.package.mkdir()
        rows=baseline.fingerprint(self.source)
        with zipfile.ZipFile(self.package/"project.zip","w") as archive:
            for row in rows: archive.writestr(row["path"],(self.source/row["path"]).read_bytes())
        self.manifest={"files":rows,"archive_sha256":baseline.digest((self.package/"project.zip").read_bytes())}
        (self.package/"manifest.json").write_text(json.dumps(self.manifest),encoding="utf-8")

    def test_restore_is_byte_exact_and_existing_target_rejected(self):
        target=self.root/"restored"
        baseline.restore(self.package,target)
        self.assertEqual((target/"src/main.gd").read_bytes(),(self.source/"src/main.gd").read_bytes())
        with self.assertRaisesRegex(RuntimeError,"already exists"):
            baseline.restore(self.package,target)

    def test_added_changed_and_deleted_code_all_detected(self):
        target=self.root/"restored"
        baseline.restore(self.package,target)
        (target/"src/new.gd").write_text("extends RefCounted",encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError,"drift"): baseline.verify(target,self.manifest)
        (target/"src/new.gd").unlink()
        (target/"src/main.gd").write_text("extends Node",encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError,"drift"): baseline.verify(target,self.manifest)
        (target/"src/main.gd").unlink()
        with self.assertRaisesRegex(RuntimeError,"drift"): baseline.verify(target,self.manifest)

    def test_traversal_archive_rejected_before_writing(self):
        with zipfile.ZipFile(self.package/"project.zip","w") as archive:
            archive.writestr("../escape.gd",b"unsafe")
        manifest={"files":[{"path":"../escape.gd","sha256":baseline.digest(b"unsafe")}],
                  "archive_sha256":baseline.digest((self.package/"project.zip").read_bytes())}
        (self.package/"manifest.json").write_text(json.dumps(manifest),encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError,"Unsafe"):
            baseline.restore(self.package,self.root/"restored")
        self.assertFalse((self.root/"escape.gd").exists())

if __name__=="__main__": unittest.main(verbosity=2)
