#!/usr/bin/env python3
"""Scan real Godot engine logs and shard logs for script/parse/compile/illegal/engine
errors, warnings, leaks and timeouts.

The sandbox used for this round cannot read the Windows root certificate store, so every
engine start emits exactly one

    ERROR: Failed to read the root certificate store.
       at: get_system_ca_certificates (platform/windows/os_windows.cpp:2582)

That signature is recorded as a separate, explicitly named environment artifact and is
excluded from the "unexpected engine error" bucket. Everything else is reported.

Usage: scan_logs.py <dir> [<dir> ...] --out <json>
"""
import argparse
import json
import re
from pathlib import Path

ENV_SIGNATURE = re.compile(r"Failed to read the root certificate store")
PATTERNS = {
    "script_error": re.compile(r"SCRIPT ERROR|Parse Error|Compile Error|CompileError"),
    "invalid_call": re.compile(r"Invalid call|Invalid get index|Invalid assignment|Invalid set index|Nonexistent function|Attempt to call"),
    "engine_error": re.compile(r"^ERROR:", re.MULTILINE),
    "warning": re.compile(r"^WARNING:", re.MULTILINE),
    "user_error": re.compile(r"USER ERROR|USER WARNING"),
    "leak": re.compile(r"leaked|Leaked instance|ObjectDB instances leaked|Orphan", re.IGNORECASE),
    "failure_marker": re.compile(r"FAILED GAME|TICK_LIMIT_EXCEEDED|STALLED"),
}
# Informational only: shard progress lines that report a nonzero failure counter.
INFORMATIONAL = {
    "shard_failure_counter": re.compile(r"failures=[1-9]"),
}


def scan_file(path: Path) -> dict:
    text = path.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    env_hits = [i + 1 for i, line in enumerate(lines) if ENV_SIGNATURE.search(line)]
    result = {"file": path.name, "bytes": len(text.encode("utf-8")),
              "environment_signature_lines": env_hits, "matches": {}}
    for name, pattern in PATTERNS.items():
        hits = []
        for i, line in enumerate(lines):
            if ENV_SIGNATURE.search(line):
                continue
            if name == "engine_error" and i > 0 and ENV_SIGNATURE.search(lines[i - 1]):
                continue
            if pattern.search(line):
                hits.append({"line": i + 1, "text": line.strip()[:300]})
        if hits:
            result["matches"][name] = hits
    info = {}
    for name, pattern in INFORMATIONAL.items():
        hits = []
        for i, line in enumerate(lines):
            if pattern.search(line):
                hits.append({"line": i + 1, "text": line.strip()[:300]})
        if hits:
            info[name] = hits
    if info:
        result["informational"] = info
    return result


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs", nargs="+", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    a = ap.parse_args()
    files = []
    for d in a.dirs:
        for pattern in ("engine_*.log", "shard_*.log", "stdout_*.log", "stdout.txt", "stderr.txt"):
            files.extend(sorted(d.glob(pattern)))
    seen, rows = set(), []
    for f in files:
        if f in seen or not f.is_file():
            continue
        seen.add(f)
        rows.append(scan_file(f))
    unexpected = {name: [(r["file"], m) for r in rows for m in r["matches"].get(name, [])]
                  for name in PATTERNS}
    env_total = sum(len(r["environment_signature_lines"]) for r in rows)
    payload = {"schema": "ds-r7-log-scan-1", "scanned_files": len(rows),
               "environment_signature_total": env_total,
               "environment_signature_note": "sandbox cannot read the Windows root certificate store; one hit per engine start",
               "unexpected": {k: v for k, v in unexpected.items() if v},
               "files": rows}
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"scanned {len(rows)} files; env-signature hits {env_total}")
    for name, hits in payload["unexpected"].items():
        print(f"  {name}: {len(hits)} hit(s)")
        for fname, hit in hits[:5]:
            print(f"    {fname}:{hit['line']}: {hit['text']}")
    return 0 if not payload["unexpected"] else 2


if __name__ == "__main__":
    raise SystemExit(main())

