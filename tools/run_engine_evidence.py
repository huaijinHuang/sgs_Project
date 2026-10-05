"""Capture a headless Godot run without overwriting another run's evidence."""
import argparse
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from godot_runtime import resolve_godot

sys.stdout.reconfigure(encoding="utf-8")

parser = argparse.ArgumentParser()
parser.add_argument("output_dir", type=Path)
parser.add_argument("name")
parser.add_argument("script")
parser.add_argument("--profile", action="store_true")
parser.add_argument("args", nargs="*")
options = parser.parse_args()
root = Path(__file__).resolve().parents[1]
output = (root / options.output_dir).resolve()
output.mkdir(parents=True, exist_ok=True)
paths = {kind: output / f"{options.name}_{kind}" for kind in ("stdout.txt", "stderr.txt", "execution.json")}
if any(path.exists() for path in paths.values()):
    parser.error("Evidence already exists; choose a new run name")
command = [str(resolve_godot()), "--headless", "--path", str(root)]
if options.profile:
    command += ["--profiling"]
command += ["--script", options.script, "--", *options.args]
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
started = time.perf_counter()
with paths["stdout.txt"].open("wb") as stdout, paths["stderr.txt"].open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, stdout=stdout, stderr=stderr, startupinfo=startup)
    try:
        process.wait(timeout=1800)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        timed_out = True
    else:
        timed_out = False
out = paths["stdout.txt"].read_text(encoding="utf-8", errors="replace")
err = paths["stderr.txt"].read_text(encoding="utf-8", errors="replace")
errors = re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", out + err)
result = {"command": command, "elapsed_seconds": time.perf_counter() - started,
          "exit": process.returncode, "script_errors": len(errors), "timed_out": timed_out,
          "engine_error_lines": [line for line in err.splitlines() if line.startswith("ERROR:")]}
paths["execution.json"].write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result), flush=True)
print(out[-1800:], flush=True)
if err:
    print(err[-1000:], flush=True)
sys.exit(1 if process.returncode or errors or timed_out else 0)
