"""
Quiet runner for Godot test processes:
- Serial execution (single process)
- Idle priority (IDLE_PRIORITY_CLASS)
- Restricted to single logical CPU (Affinity mask 1)
- Explicit --path to workspace root
- Full logging to specified log file
"""
import ctypes
import os
from pathlib import Path
import subprocess
import sys

PROJECT_ROOT = Path("C:/Users/junxu/.codex/worktrees/2b68/sgs_Project").resolve()
GODOT_EXE = Path("D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64_console.exe").resolve()

def run_quiet(log_path: Path, godot_args: list[str]) -> int:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(GODOT_EXE),
        "--path", str(PROJECT_ROOT),
        "--headless"
    ] + godot_args

    print(f"[quiet_run] Launching with IDLE priority & CPU affinity 1:")
    print(f"  Command: {' '.join(cmd)}")
    print(f"  Log: {log_path}")

    with open(log_path, "w", encoding="utf-8") as log_file:
        p = subprocess.Popen(
            cmd,
            stdout=log_file,
            stderr=subprocess.STDOUT,
            creationflags=subprocess.IDLE_PRIORITY_CLASS,
            cwd=str(PROJECT_ROOT)
        )
        # Set process affinity to CPU 0 (mask = 1)
        try:
            ctypes.windll.kernel32.SetProcessAffinityMask(int(p._handle), 1)
        except Exception as e:
            print(f"[quiet_run] Warning: Could not set affinity mask: {e}")

        rc = p.wait()

    print(f"[quiet_run] Process finished with exit code {rc}")
    return rc

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python quiet_run.py <log_file> <godot_args...>")
        sys.exit(1)
    log_file = Path(sys.argv[1]).resolve()
    args = sys.argv[2:]
    sys.exit(run_quiet(log_file, args))
