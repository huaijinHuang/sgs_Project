#!/usr/bin/env python3
"""Project fingerprint for the DeepSeek R7 bot strategy round.

Hashes every tracked/untracked project file that can affect engine behaviour,
excluding volatile directories (.godot, .local, __pycache__, .git).
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXCLUDE_DIRS = {".godot", ".local", "__pycache__", ".git"}
EXCLUDE_SUFFIXES = {".pyc", ".log", ".tmp"}


def collect() -> dict:
    rows = {}
    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        rel = path.relative_to(ROOT)
        if any(part in EXCLUDE_DIRS for part in rel.parts):
            continue
        if path.suffix in EXCLUDE_SUFFIXES:
            continue
        if rel.name in {".local_audio_import.log"}:
            continue
        try:
            data = path.read_bytes()
        except OSError:
            continue
        rows[rel.as_posix()] = hashlib.sha256(data).hexdigest()
    return rows


def main() -> int:
    label = sys.argv[1] if len(sys.argv) > 1 else "unnamed"
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    rows = collect()
    digest = hashlib.sha256(
        "\n".join(f"{k}:{rows[k]}" for k in sorted(rows)).encode("utf-8")
    ).hexdigest()
    payload = {"label": label, "file_count": len(rows), "tree_sha256": digest, "files": rows}
    text = json.dumps(payload, indent=2, ensure_ascii=False)
    if out is not None:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8")
        print(f"{label}: {len(rows)} files tree_sha256={digest} -> {out}")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
