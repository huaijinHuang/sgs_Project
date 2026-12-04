"""Run actual GPU/window scaling checks in a hidden Windows process."""
import json
import re
import subprocess
import sys
from pathlib import Path
from godot_runtime import resolve_godot

sys.stdout.reconfigure(encoding="utf-8")
root = Path(__file__).resolve().parents[1]
output = root / "docs/UI与交互/05_验证证据/window_scaling_20261008" / sys.argv[1]
output.mkdir(parents=True, exist_ok=False)
command = [str(resolve_godot()), "--path", str(root), "--rendering-method", "gl_compatibility",
           "--log-file", str(output / "godot.log"), "--script",
           "res://tools/headless/run_window_scaling_ui_tests.gd", "--",
           "res://" + output.relative_to(root).as_posix()]
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
with (output / "stdout.txt").open("wb") as stdout, (output / "stderr.txt").open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, startupinfo=startup, stdout=stdout, stderr=stderr)
    try:
        process.wait(timeout=120)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
out = (output / "stdout.txt").read_text(encoding="utf-8", errors="replace")
err = (output / "stderr.txt").read_text(encoding="utf-8", errors="replace")
result = {"command": command, "exit": process.returncode,
          "script_errors": len(re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", out + err)),
          "images": sorted(p.name for p in output.glob("*.png")),
          "engine_error_lines": [line for line in err.splitlines() if line.startswith("ERROR:")]}
(output / "execution.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result, ensure_ascii=False))
print(out[-4000:] + err[-2500:])
sys.exit(1 if process.returncode or result["script_errors"] or len(result["images"]) != 28 else 0)
