import json
import re
import subprocess
import sys
import time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
root = Path(__file__).resolve().parents[3]
output = Path(__file__).resolve().parent

godot_exe = Path(r"D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe")
if not godot_exe.exists():
    raise SystemExit(f"Godot executable not found at {godot_exe}")

command = [
    str(godot_exe),
    "--path", str(root),
    "--rendering-method", "gl_compatibility",
    "--log-file", str(output / "engine_godot.log"),
    "--script", "res://UI与交互/04_Gemini审查/independent_review_20261011/run_independent_review.gd",
    "--", "res://UI与交互/04_Gemini审查/independent_review_20261011"
]

stdout_path = output / "engine_stdout.log"
stderr_path = output / "engine_stderr.log"

print(f"Starting execution: {' '.join(command)}")
start_time = time.perf_counter()

startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0

with stdout_path.open("wb") as stdout, stderr_path.open("wb") as stderr:
    proc = subprocess.Popen(command, cwd=root, startupinfo=startup, stdout=stdout, stderr=stderr)
    try:
        proc.wait(timeout=180)
        timed_out = False
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
        timed_out = True

elapsed = time.perf_counter() - start_time
out_text = stdout_path.read_text(encoding="utf-8", errors="replace")
err_text = stderr_path.read_text(encoding="utf-8", errors="replace")

script_errors = len(re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", out_text + err_text))
engine_errors = [line for line in err_text.splitlines() if line.startswith("ERROR:")]

meta = {
    "command": command,
    "elapsed_seconds": round(elapsed, 2),
    "exit_code": proc.returncode,
    "timed_out": timed_out,
    "script_errors": script_errors,
    "engine_error_count": len(engine_errors),
    "engine_errors": engine_errors,
    "images_generated": sorted([p.name for p in output.glob("*.png")])
}

(output / "execution_summary.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"Finished in {elapsed:.2f}s, exit code: {proc.returncode}, script errors: {script_errors}")
print(f"Generated {len(meta['images_generated'])} images.")
print("STDOUT TAIL:")
print(out_text[-2000:])
if err_text:
    print("STDERR TAIL:")
    print(err_text[-1500:])

if proc.returncode != 0 or script_errors > 0 or timed_out:
    sys.exit(1)
