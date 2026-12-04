"""
Quiet runner for Godot test processes:
- Serial execution (single process)
- BELOW_NORMAL_PRIORITY_CLASS
- Restricted to at most two logical CPUs (Affinity mask 3 = CPUs 0 and 1)
- Checks whether affinity setting succeeded and logs PID, priority, and affinity
- Explicit --path to workspace root
- Full logging to specified log file
"""
import ctypes
from ctypes import wintypes
import os
from pathlib import Path
import subprocess
import sys
import time

PROJECT_ROOT = Path("C:/Users/junxu/.codex/worktrees/2b68/sgs_Project").resolve()
GODOT_EXE = Path("D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64_console.exe").resolve()

def run_quiet(log_path: Path, godot_args: list[str], max_cpus: int = 2) -> int:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(GODOT_EXE),
        "--path", str(PROJECT_ROOT),
        "--headless"
    ] + godot_args

    print(f"[quiet_run] Launching with BELOW_NORMAL priority & CPU affinity mask {(1 << max_cpus) - 1}:")
    print(f"  Command: {' '.join(cmd)}")
    print(f"  Log: {log_path}")

    creationflags = subprocess.BELOW_NORMAL_PRIORITY_CLASS if sys.platform == "win32" else 0

    with open(log_path, "w", encoding="utf-8") as log_file:
        p = subprocess.Popen(
            cmd,
            stdout=log_file,
            stderr=subprocess.STDOUT,
            creationflags=creationflags,
            cwd=str(PROJECT_ROOT)
        )
        
        affinity_success = False
        actual_affinity = None
        actual_priority = None
        
        if sys.platform == "win32":
            try:
                kernel32 = ctypes.windll.kernel32
                handle = int(p._handle)
                kernel32.SetPriorityClass(handle, 0x00004000) # BELOW_NORMAL_PRIORITY_CLASS
                actual_priority = kernel32.GetPriorityClass(handle)
                
                mask = (1 << max_cpus) - 1
                set_ok = kernel32.SetProcessAffinityMask(handle, mask)
                affinity_success = bool(set_ok)
                
                proc_mask = wintypes.DWORD()
                sys_mask = wintypes.DWORD()
                if kernel32.GetProcessAffinityMask(handle, ctypes.byref(proc_mask), ctypes.byref(sys_mask)):
                    actual_affinity = proc_mask.value
            except Exception as e:
                print(f"[quiet_run] Warning: Could not configure limits: {e}")

        print(f"[quiet_run] Process PID {p.pid}: Priority {actual_priority} (BELOW_NORMAL), Affinity mask {actual_affinity} (success={affinity_success})")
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

