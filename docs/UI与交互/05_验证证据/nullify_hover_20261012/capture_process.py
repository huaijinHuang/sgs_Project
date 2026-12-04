import json
from pathlib import Path
import re
import subprocess
import sys
import time

root = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(root / "tools"))
from godot_runtime import resolve_godot

evidence = Path(__file__).resolve().parent
out = evidence / sys.argv[1]
out.mkdir(exist_ok=False)
command = [str(resolve_godot()), "--path", str(root), "--rendering-method", "gl_compatibility",
           "--log-file", str(out / "engine.log"), "--script",
           "res://" + (evidence / "capture_hover.gd").relative_to(root).as_posix(), "--",
           "res://" + out.relative_to(root).as_posix()]
start = time.perf_counter()
with (out / "stdout.log").open("wb") as stdout, (out / "stderr.log").open("wb") as stderr:
    process = subprocess.Popen(command, cwd=root, stdout=stdout, stderr=stderr,
                               creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        process.wait(timeout=45)
        timed_out = False
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        timed_out = True
logs = (out / "stdout.log").read_text(encoding="utf-8", errors="replace") + (out / "stderr.log").read_text(encoding="utf-8", errors="replace")
result = {"command": command, "exit": process.returncode, "elapsed_seconds": time.perf_counter() - start,
          "timed_out": timed_out, "script_errors": len(re.findall(r"SCRIPT ERROR|Parse Error|Compile Error", logs)),
          "engine_errors": [line for line in logs.splitlines() if line.startswith("ERROR:")],
          "images": sorted(p.name for p in out.glob("*.png"))}
(out / "execution.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(result, ensure_ascii=True), flush=True)
print(logs[-2200:], flush=True)
sys.exit(1 if result["exit"] or timed_out or result["script_errors"] else 0)
