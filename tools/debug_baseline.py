"""Freeze and replay the exact dirty project content, without changing Git state."""
from datetime import datetime, timezone
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile
from godot_runtime import resolve_godot

ROOT = Path(__file__).resolve().parents[1]
ACTIVE_DIRS = ("src", "data", "scenes", "tests", "tools")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def active_files(root):
    paths = []
    for directory in ACTIVE_DIRS:
        paths.extend(p for p in (root / directory).rglob("*") if p.is_file())
    paths.extend(p for p in root.iterdir() if p.is_file() and
                 (p.suffix == ".cmd" or p.name in ("project.godot", ".gitignore")))
    return sorted((p for p in paths if "__pycache__" not in p.parts and
                   p.suffix not in (".uid", ".import", ".pyc")),
                  key=lambda p: p.relative_to(root).as_posix())


def fingerprint(root):
    rows = [{"path":p.relative_to(root).as_posix(), "bytes":p.stat().st_size,
             "sha256":digest(p.read_bytes())} for p in active_files(root)]
    return rows


def verify(root, manifest):
    actual = fingerprint(root)
    if actual != manifest["files"]:
        expected = {row["path"]:row for row in manifest["files"]}
        found = {row["path"]:row for row in actual}
        changed = sorted(path for path in expected.keys() | found.keys()
                         if expected.get(path) != found.get(path))
        raise RuntimeError("Baseline drift: " + ", ".join(changed[:20]))


def restore(baseline, target):
    manifest = json.loads((baseline / "manifest.json").read_text(encoding="utf-8"))
    archive_path = baseline / "project.zip"
    if digest(archive_path.read_bytes()) != manifest["archive_sha256"]:
        raise RuntimeError("Archive hash mismatch")
    # Never overlay a working copy or an existing run.
    if target.exists():
        raise RuntimeError("Restore target already exists: " + str(target))
    with zipfile.ZipFile(archive_path) as archive:
        names = [row["path"] for row in manifest["files"]]
        if sorted(archive.namelist()) != sorted(names):
            raise RuntimeError("Unexpected archive entries")
        for row in manifest["files"]:
            path = target / row["path"]
            if not path.resolve().is_relative_to(target.resolve()):
                raise RuntimeError("Unsafe archive path")
            if digest(archive.read(row["path"])) != row["sha256"]:
                raise RuntimeError("Archive file hash mismatch")
        target.mkdir(parents=True)
        for name in names:
            path = target / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(archive.read(name))
    verify(target, manifest)
    return manifest


def capture(output):
    if output.exists():
        raise RuntimeError("Baseline already exists: " + str(output))
    rows = fingerprint(ROOT)
    engine = resolve_godot()
    gui = engine.with_name(engine.name.replace("_console", ""))
    engines = [{"path":str(path), "sha256":digest(path.read_bytes())}
               for path in dict.fromkeys([engine, gui]) if path.is_file()]
    git = lambda *args: subprocess.run(["git", *args], cwd=ROOT,
                                      capture_output=True, check=True).stdout
    versions = dict(re.findall(r'^const\s+(\w+)\s*(?::=|=)\s*"([^"]*)"',
                               (ROOT/"src/version_declaration.gd").read_text(encoding="utf-8"), re.M))
    output.mkdir(parents=True)
    with zipfile.ZipFile(output/"project.zip", "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for row in rows:
            data = (ROOT/row["path"]).read_bytes()
            if digest(data) != row["sha256"]:
                raise RuntimeError("Concurrent edit: " + row["path"])
            archive.writestr(row["path"], data)
    manifest = {"format":1, "captured_utc":datetime.now(timezone.utc).isoformat(),
                "source_root":str(ROOT), "head":git("rev-parse", "HEAD").decode().strip(),
                "versions":versions, "files":rows, "engines":engines,
                "content_sha256":digest(json.dumps(rows,sort_keys=True).encode()),
                "archive_sha256":digest((output/"project.zip").read_bytes()),
                "scope":"Active source/data/scenes/tests/tools and root launchers; ignored saves, caches, engine and historical delivery assets excluded."}
    verify(ROOT, manifest)
    (output/"manifest.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding="utf-8")
    (output/"dirty.patch").write_bytes(git("diff", "--binary", "HEAD"))
    (output/"staged.patch").write_bytes(git("diff", "--cached", "--binary"))
    (output/"git_status.bin").write_bytes(git("status", "--porcelain=v1", "-z"))
    print(json.dumps({"files":len(rows), "content_sha256":manifest["content_sha256"],
                      "zip_bytes":(output/"project.zip").stat().st_size}),flush=True)


def run(baseline, output):
    if output.exists():
        raise RuntimeError("Run output already exists: " + str(output))
    manifest = restore(baseline, output/"project")
    engine = Path(manifest["engines"][0]["path"])
    for item in manifest["engines"]:
        if digest(Path(item["path"]).read_bytes()) != item["sha256"]:
            raise RuntimeError("Engine drift: " + item["path"])
    project = output/"project"
    # The snapshot/control-record disk suites require this parent to exist.
    # Leave their deliberately missing/subdirectory negative fixture absent.
    (project/".local/F4-B").mkdir(parents=True)
    evidence = output/"evidence"
    evidence.mkdir()
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    results = []
    steps = [("structure", [sys.executable,"tools/checks/lint_gdscript_structure.py"],None),
             ("api", [sys.executable,"tools/checks/check_gdscript_api.py"],None)]
    for name, script, directory in [
        ("deck","run_deck_check.gd",False),
        ("aoe","run_aoe_response_tests.gd",False),
        ("targets","run_complete_target_tests.gd",False),
        ("f4b","run_f4b_tests.gd",False),
        ("f6_ai","run_f6_unit_tests.gd",False),
        ("seats","run_seat_numbering_tests.gd",False),
        ("prototype","run_prototype_tests.gd",True),
        ("ui","run_ui_interaction_tests.gd",True),
        ("aoe_repeat","run_aoe_response_tests.gd",False)]:
        report = evidence/(name if directory else name+".md")
        if directory: report.mkdir()
        command = [str(engine),"--headless","--path",str(project),"--script",
                   "res://tools/headless/"+script,"--",str(report)]
        steps.append((name,command,report/"results.md" if directory else report))
    steps.append(("scene",[str(engine),"--path",str(project),"--rendering-method",
                           "gl_compatibility","--quit-after","10"],None))
    for name, command, report in steps:
        print("START="+name,flush=True)
        with (evidence/(name+"_stdout.txt")).open("wb") as stdout, (evidence/(name+"_stderr.txt")).open("wb") as stderr:
            process = subprocess.Popen(command,cwd=project,stdout=stdout,stderr=stderr,startupinfo=startup)
            timed_out = False
            try:
                process.wait(timeout=180)
            except subprocess.TimeoutExpired:
                timed_out = True
                subprocess.run(["taskkill","/PID",str(process.pid),"/T","/F"],capture_output=True,startupinfo=startup)
                process.wait(timeout=10)
        text = (evidence/(name+"_stdout.txt")).read_text(encoding="utf-8",errors="replace")+\
               (evidence/(name+"_stderr.txt")).read_text(encoding="utf-8",errors="replace")
        errors = [line for line in text.splitlines() if re.match(r"^\s*(?:SCRIPT ERROR:|Parse Error:|Compile Error:|ERROR:)",line)]
        report_text = report.read_text(encoding="utf-8") if report and report.is_file() else ""
        # Stable signature excludes paths, wall time and machine display strings.
        summary = re.findall(r"套件数：\d+，用例数：\d+，断言数：\d+|通过用例：\d+，失败用例：\d+，失败断言：\d+|运行期错误：\d+",text)
        failures = [line.lstrip("- ") for line in report_text.splitlines() if line.startswith("- [")]
        result = {"name":name,"command":command,"exit":process.returncode,"timed_out":timed_out,
                  "engine_errors":errors,"report_written":bool(report_text) if report else None,
                  "report_sha256":digest(report_text.encode()) if report else None,
                  "summary":summary,"failure_details":failures}
        results.append(result)
        (output/"execution.json").write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding="utf-8")
        print(json.dumps({k:v for k,v in result.items() if k not in ("command","failure_details")},ensure_ascii=False),flush=True)
    verify(project,manifest)
    statuses = {row["name"]:row for row in results}
    repeat = all(statuses["aoe"][key] == statuses["aoe_repeat"][key]
                 for key in ("exit","summary","failure_details","report_sha256"))
    passed = repeat and all(row["exit"]==0 and not row["timed_out"] and not row["engine_errors"]
                            and row["report_written"] is not False for row in results)
    (output/"summary.json").write_text(json.dumps({"content_sha256":manifest["content_sha256"],
        "aoe_repeat_identical":repeat,"all_checks_passed":passed,
        "failed_checks":[row["name"] for row in results if row["exit"] or row["timed_out"] or
                         row["engine_errors"] or row["report_written"] is False]},indent=2),encoding="utf-8")
    return 0 if passed else 1


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser=argparse.ArgumentParser(description=__doc__)
    sub=parser.add_subparsers(dest="command",required=True)
    freeze=sub.add_parser("capture"); freeze.add_argument("output",type=Path)
    check=sub.add_parser("verify"); check.add_argument("baseline",type=Path); check.add_argument("--root",type=Path,default=ROOT)
    replay=sub.add_parser("run"); replay.add_argument("baseline",type=Path); replay.add_argument("output",type=Path)
    args=parser.parse_args()
    if args.command=="capture": capture(args.output.resolve())
    elif args.command=="verify":
        verify(args.root.resolve(),json.loads((args.baseline/"manifest.json").read_text(encoding="utf-8")))
        print("Baseline content matches")
    else: return run(args.baseline.resolve(),args.output.resolve())
    return 0


if __name__=="__main__":
    raise SystemExit(main())
