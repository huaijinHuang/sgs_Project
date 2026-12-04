#!/usr/bin/env python3
"""Generate SHA-256 manifests for F6 rework handoff."""
import datetime
import hashlib
import json
import os
import sys
from pathlib import Path

def hash_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while chunk := f.read(65536):
            h.update(chunk)
    return h.hexdigest()

def main():
    root = Path(__file__).resolve().parent.parent
    delivery_dir = root / "archive/独立审计与策略返修" / "F6_Bot策略返修交付_20261018"
    
    files_map = {}
    sha_lines = []
    
    for p in sorted(delivery_dir.rglob("*")):
        if p.is_file() and p.name not in ["manifest.json", "sha256sums.txt"]:
            rel = p.relative_to(delivery_dir).as_posix()
            sha = hash_file(p)
            size = p.stat().st_size
            files_map[rel] = {
                "sha256": sha,
                "size_bytes": size
            }
            sha_lines.append(f"{sha}  {rel}")
            
    manifest = {
        "schema": "f6-bot-rework-manifest-1",
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "delivery_status": "Gemini 返修自检完成，待 Codex 独立审查复跑。",
        "policy_versions": {
            "new_strategy": "3",
            "baseline_strategy": "2"
        },
        "environment": {
            "worktree_root": str(root),
            "branch": "codex/project-development4",
            "git_head": "46af8197ee967371a81ce74f1ae4c0a40dfe453c",
            "godot_executable": "D:\\sgs_Project\\.tools\\godot\\Godot_v4.7.2-stable_win64_console.exe",
            "godot_version": "4.7.2.stable",
            "python_version": sys.version
        },
        "total_files": len(files_map),
        "files": files_map
    }
    
    (delivery_dir / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    (delivery_dir / "sha256sums.txt").write_text("\n".join(sha_lines) + "\n", encoding="utf-8")
    print(f"Generated manifest.json and sha256sums.txt for {len(files_map)} files in {delivery_dir}")

if __name__ == "__main__":
    main()
