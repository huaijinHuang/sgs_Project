"""Generate SHA-256 manifests for baseline and final handoff."""
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

def hash_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while chunk := f.read(65536):
            h.update(chunk)
    return h.hexdigest()

def collect_files(root: Path) -> dict:
    result = {}
    scan_dirs = ["src", "tests", "tools", "data"]
    for d in scan_dirs:
        dir_path = root / d
        if not dir_path.exists():
            continue
        for p in dir_path.rglob("*"):
            if p.is_file():
                rel = p.relative_to(root).as_posix()
                # Skip ephemeral cache/log folders
                if ".local" in rel or "__pycache__" in rel:
                    continue
                result[rel] = {
                    "sha256": hash_file(p),
                    "size": p.stat().st_size
                }
    # Also include root project.godot
    pg = root / "project.godot"
    if pg.exists():
        result["project.godot"] = {
            "sha256": hash_file(pg),
            "size": pg.stat().st_size
        }
    return result

def main():
    root = Path(__file__).resolve().parent.parent
    mode = sys.argv[1] if len(sys.argv) > 1 else "baseline"
    out_dir = root / "archive/独立审计与策略返修" / "F6_Bot策略优化交付_20261018"
    out_dir.mkdir(parents=True, exist_ok=True)
    
    files = collect_files(root)
    
    manifest = {
        "manifest_type": mode,
        "timestamp_utc": "2026-10-18T10:45:00Z",
        "environment": {
            "worktree_root": str(root),
            "branch": "codex/project-development4",
            "git_head": "46af8197ee967371a81ce74f1ae4c0a40dfe453c",
            "main_repo": "D:/sgs_Project",
            "godot_executable": "D:\\sgs_Project\\.tools\\godot\\Godot_v4.7.2-stable_win64_console.exe",
            "godot_version": "4.7.2.stable",
            "python_version": sys.version
        },
        "file_count": len(files),
        "files": files
    }
    
    target_path = out_dir / f"{mode}_manifest.json"
    with open(target_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    print(f"Manifest written to {target_path} with {len(files)} files.")

if __name__ == "__main__":
    main()
