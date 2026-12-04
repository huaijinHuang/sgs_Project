"""Freeze source, reference layouts and this batch's deliverables without reading private caches."""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
target = root / "docs/UI与交互/03_GPT实施/UI-01_工程与交付指纹_2026-10-04.json"
if target.exists():
    raise SystemExit("Manifest exists; do not overwrite a frozen delivery")

source = []
for folder in ["src", "scenes", "data", "tests", "tools"]:
    source.extend(p for p in (root / folder).rglob("*")
                  if p.is_file() and p.suffix.lower() in {".gd", ".tscn", ".json", ".py", ".ps1", ".cmd"})
source += [root / "project.godot", root / "开始试玩.cmd", root / "docs/试玩说明.md", root / "docs/项目入口与版本索引.md"]
references = [p for p in (root / "ui参考图").rglob("*") if p.is_file() and p.suffix.lower() in {".jpg", ".png"}]
deliverables = [p for p in (root / "docs/UI与交互").rglob("*") if p.is_file() and p != target]

def entries(paths):
    return [{"path": p.relative_to(root).as_posix(), "bytes": p.stat().st_size,
             "sha256": hashlib.sha256(p.read_bytes()).hexdigest()}
            for p in sorted(set(paths))]

value = {"batch": "UI-01", "date": "2026-10-04", "executor": "GPT/Codex",
         "versions": {"rules": "A v1.10", "ui": "A/B/C/D-UI v1.0"},
         "status": "SELF_CHECKED_PENDING_GEMINI_AND_USER_ACCEPTANCE",
         "sources": entries(source), "references": entries(references), "deliverables": entries(deliverables)}
target.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"sources": len(value["sources"]), "references": len(value["references"]),
                  "deliverables": len(value["deliverables"])}))
