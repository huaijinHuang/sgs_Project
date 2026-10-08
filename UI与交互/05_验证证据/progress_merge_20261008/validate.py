import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
parser = argparse.ArgumentParser()
parser.add_argument("root", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--engine", type=Path, required=True)
parser.add_argument("--only", default="")
options = parser.parse_args()
root = options.root.resolve()
output = options.output.resolve()
output.mkdir(parents=True, exist_ok=False)
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
results = []

def execute(name, arguments, report=None, expected_images=None):
    if options.only and name not in options.only.split(","):
        return True
    command = [str(options.engine), "--path", str(root), "--log-file", str(output / (name + ".log")), *arguments]
    started = time.perf_counter()
    timed_out = False
    with (output / (name + "_stdout.txt")).open("wb") as stdout, (output / (name + "_stderr.txt")).open("wb") as stderr:
        process = subprocess.Popen(command, cwd=root, stdout=stdout, stderr=stderr, startupinfo=startup)
        try:
            process.wait(timeout=180 if name == "import" else 60)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            timed_out = True
    stdout = (output / (name + "_stdout.txt")).read_text(encoding="utf-8", errors="replace")
    stderr = (output / (name + "_stderr.txt")).read_text(encoding="utf-8", errors="replace")
    combined = stdout + stderr
    errors = re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", combined)
    engine_errors = [line for line in combined.splitlines() if line.startswith("ERROR:")]
    record = {"name": name, "command": command, "exit": process.returncode, "seconds": round(time.perf_counter() - started, 2), "script_errors": len(errors), "engine_error_lines": engine_errors, "timed_out": timed_out}
    passed = process.returncode == 0 and not errors and not engine_errors and not timed_out
    if report is not None:
        record["report"] = str(report)
        content = report.read_text(encoding="utf-8") if report.is_file() else ""
        record["report_written"] = bool(content)
        passed = passed and "结果：全部通过" in content
        match = re.search(r"用例数：(\d+)（通过 (\d+)，失败 (\d+)）", content)
        if match:
            record["cases"] = int(match[1])
            record["passed_cases"] = int(match[2])
            passed = passed and int(match[3]) == 0
        match = re.search(r"断言数：(\d+)（失败 (\d+)）", content)
        if match:
            record["assertions"] = int(match[1])
            passed = passed and int(match[2]) == 0
        if expected_images is not None:
            record["images"] = sorted(p.name for p in report.parent.glob("*.png"))
            passed = passed and len(record["images"]) == expected_images
    record["passed"] = passed
    results.append(record)
    (output / "validation.json").write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({k: v for k, v in record.items() if k not in ("command", "report", "images")}, ensure_ascii=False), flush=True)
    if not passed:
        print(combined[-5000:], flush=True)
    return passed

settings = root / ".local/UIInteraction/settings.json"
settings_before = settings.read_bytes() if settings.exists() else None
(output / "settings_before.json").write_bytes(settings_before or b"")
try:
    if not execute("import", ["--headless", "--editor", "--import"]):
        raise SystemExit(1)
    for name in ("f4b", "aoe_response", "global_chain"):
        report = output / (name + ".md")
        execute(name, ["--headless", "--script", f"res://tools/headless/run_{name}_tests.gd", "--", str(report)], report)
    for name in ("ui_interaction", "chain_harvest", "chain_target", "target_pick", "fire_collateral", "judgment", "nullify_chain", "nullify_flicker", "nullify_smooth", "hero_sidebar", "nullify_fold", "nullify_drag", "global_chain"):
        folder = output / name
        folder.mkdir()
        script = "run_ui_interaction_tests.gd" if name == "ui_interaction" else f"run_{name}_ui_tests.gd"
        args = ["--rendering-method", "gl_compatibility", "--script", "res://tools/headless/" + script, "--", str(folder)]
        if name in ("nullify_flicker", "nullify_smooth"):
            args.append("capture")
        execute(name + "_ui", args, folder / "results.md", 20 if name == "nullify_flicker" else 8 if name == "nullify_smooth" else None)
    folder = output / "window_scaling"
    folder.mkdir()
    execute("window_scaling", ["--rendering-method", "gl_compatibility", "--script", "res://tools/headless/run_window_scaling_ui_tests.gd", "--", str(folder)], folder / "results.md", 28)
    execute("default_scene", ["--rendering-method", "gl_compatibility", "--quit-after", "10"])
finally:
    if settings_before is not None:
        settings.parent.mkdir(parents=True, exist_ok=True)
        settings.write_bytes(settings_before)
    elif settings.exists():
        settings.unlink()

summary = {"passed": all(r["passed"] for r in results), "runs": len(results), "cases": sum(r.get("cases", 0) for r in results), "assertions": sum(r.get("assertions", 0) for r in results), "images": sum(len(r.get("images", [])) for r in results), "failures": [r["name"] for r in results if not r["passed"]]}
(output / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
print(json.dumps(summary), flush=True)
sys.exit(0 if summary["passed"] else 1)
