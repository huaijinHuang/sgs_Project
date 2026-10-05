"""Capture the project's own rendered viewport in a hidden Godot window."""
import json
import re
import subprocess
import sys
import time
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sys.stdout.reconfigure(encoding="utf-8")
name, seats = sys.argv[1:3]
output = root / ".local/PrototypeQA"
output.mkdir(parents=True, exist_ok=True)
paths = {kind: output / f"{name}_{kind}" for kind in ("stdout.txt", "stderr.txt", "execution.json")}
image = output / f"{name}.png"
if any(path.exists() for path in [*paths.values(), image]):
    raise SystemExit("Choose a new evidence name")
command = [str(root / ".tools/godot/Godot_v4.7.2-stable_win64_console.exe"),
           "--path", str(root), "--rendering-method", "gl_compatibility",
           "--script", "res://tools/headless/render_prototype.gd", "--", seats,
           "res://.local/PrototypeQA/" + image.name, *sys.argv[3:]]
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
started = time.perf_counter()
with paths["stdout.txt"].open("wb") as stdout, paths["stderr.txt"].open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, startupinfo=startup, stdout=stdout, stderr=stderr)
    try:
        process.wait(timeout=60)
        timed_out = False
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        timed_out = True
out = paths["stdout.txt"].read_text(encoding="utf-8", errors="replace")
err = paths["stderr.txt"].read_text(encoding="utf-8", errors="replace")
result = {"command": command, "elapsed_seconds": time.perf_counter() - started,
          "exit": process.returncode, "script_errors": len(re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", out + err)),
          "timed_out": timed_out, "image_exists": image.exists(),
          "engine_error_lines": [line for line in err.splitlines() if line.startswith("ERROR:")]}
paths["execution.json"].write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result), flush=True)
print(out[-2000:] + err[-2500:], flush=True)
sys.exit(1 if process.returncode or result["script_errors"] or timed_out or not image.exists() else 0)
