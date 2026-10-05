"""Use the same Windows Godot resolver as the batch and PowerShell entry points."""
import os
from pathlib import Path
import subprocess


def resolve_godot() -> Path:
    powershell = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    result = subprocess.run(
        [str(powershell), "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
         str(Path(__file__).with_name("resolve_godot.ps1"))],
        capture_output=True, startupinfo=startup, timeout=30,
    )
    # The shared resolver explicitly emits UTF-8, including paths with Chinese characters.
    encoding = "utf-8"
    if result.returncode:
        raise RuntimeError(result.stderr.decode(encoding, errors="replace").strip() or "Godot resolution failed")
    return Path(result.stdout.decode(encoding).strip())
