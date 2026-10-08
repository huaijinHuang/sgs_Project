"""Capture the project's own UI-01 viewport, hidden window, with immutable evidence names."""
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from godot_runtime import resolve_godot

sys.stdout.reconfigure(encoding="utf-8")
root = Path(__file__).resolve().parents[1]
output = (root / sys.argv[1]).resolve()
name = sys.argv[2]
output.mkdir(parents=True, exist_ok=True)
paths = {kind: output / f"{name}_{kind}" for kind in ("stdout.txt", "stderr.txt", "execution.json")}
images = output / name
if any(path.exists() for path in [*paths.values(), images]):
    raise SystemExit("Choose a new evidence name")
layout_fix = sys.argv[3:] == ["layout_fix"]
soft_fix = sys.argv[3:] == ["soft_fix"]
target_fix = sys.argv[3:] == ["target_fix"]
background = sys.argv[3:] == ["background"]
script = "run_background_tests.gd" if background else "render_target_choices.gd" if target_fix else "render_ui_soft_fix.gd" if soft_fix else "render_ui_layout_fix.gd" if layout_fix else "render_ui_interaction.gd"
command = [str(resolve_godot()),
           "--path", str(root), "--rendering-method", "gl_compatibility",
           "--script", "res://tools/headless/" + script, "--",
           "res://" + images.relative_to(root).as_posix(), *( ["--capture"] if background else ["capture"] if target_fix else [] if layout_fix or soft_fix else sys.argv[3:])]
startup = subprocess.STARTUPINFO()
startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
started = time.perf_counter()
with paths["stdout.txt"].open("wb") as stdout, paths["stderr.txt"].open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, startupinfo=startup, stdout=stdout, stderr=stderr)
    try:
        process.wait(timeout=120)
        timed_out = False
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        timed_out = True
out = paths["stdout.txt"].read_text(encoding="utf-8", errors="replace")
err = paths["stderr.txt"].read_text(encoding="utf-8", errors="replace")
result = {"command": command, "elapsed_seconds": time.perf_counter() - started,
          "exit": process.returncode, "script_errors": len(re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", out + err)),
          "timed_out": timed_out, "images": sorted(p.name for p in images.glob("*.png") if p.is_file()),
          "engine_error_lines": [line for line in err.splitlines() if line.startswith("ERROR:")]}
paths["execution.json"].write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result), flush=True)
print(out[-2500:] + err[-2500:], flush=True)
expected_images = 12 if background else 2 if target_fix else 28 if soft_fix else 14 if layout_fix else 1 if sys.argv[3:] == ["hero_detail"] else 20
missing_background_images = background and any(
    not (images / f"{prefix}{seats}_{suffix}.png").is_file()
    for seats in (5, 8)
    for prefix, suffix in (("settings", "default"), ("settings", "custom"), ("settings", "small"),
                           ("table", "custom"), ("table", "custom_small"), ("table", "portrait_small"))
)
sys.exit(1 if process.returncode or result["script_errors"] or timed_out or missing_background_images or len(result["images"]) < expected_images else 0)
