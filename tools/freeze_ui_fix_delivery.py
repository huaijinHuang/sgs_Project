"""Freeze UI-01's focused repair; retain the original delivery and Gemini evidence."""
import hashlib
import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")

root = Path(__file__).resolve().parents[1]
evidence = root / "docs/UI与交互/05_验证证据"
target = root / "docs/UI与交互/03_GPT实施/UI-01_定向修复工程与交付指纹_2026-10-04.json"
verification = evidence / "fix_baseline_verification.json"
if target.exists() or verification.exists():
    raise SystemExit("Frozen repair already exists; do not overwrite")

original_path = root / "docs/UI与交互/03_GPT实施/UI-01_工程与交付指纹_2026-10-04.json"
original = json.loads(original_path.read_text(encoding="utf-8"))
expected_changes = {"src/presentation/ui/game_ui.gd", "src/version_declaration.gd",
                    "tools/run_ui_capture.py", "docs/项目入口与版本索引.md", "docs/UI与交互/界面与交互工作区索引.md", "docs/UI与交互/试玩说明.md"}
checks = {}
unexpected = []
for category in ("sources", "references", "deliverables"):
    changed, missing = [], []
    for entry in original[category]:
        path = root / entry["path"]
        if not path.is_file():
            missing.append(entry["path"])
        elif hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"] or path.stat().st_size != entry["bytes"]:
            changed.append(entry["path"])
    unexpected.extend(p for p in changed if p not in expected_changes)
    unexpected.extend(missing)
    checks[category] = {"checked": len(original[category]), "changed": changed, "missing": missing}

def entries(paths):
    return [{"path": p.relative_to(root).as_posix(), "bytes": p.stat().st_size,
             "sha256": hashlib.sha256(p.read_bytes()).hexdigest()}
            for p in sorted(set(paths))]

review = root / "docs/UI与交互/04_Gemini审查"
check = {"date": "2026-10-04", "original_manifest_sha256": hashlib.sha256(original_path.read_bytes()).hexdigest(),
         "checks": checks, "unexpected_changes": unexpected,
         "independent_review_files": entries(p for p in review.rglob("*") if p.is_file()),
         "limitation": "Checked after repair against frozen original; does not prove uninterrupted pre-repair workspace continuity."}
verification.write_text(json.dumps(check, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
if unexpected:
    raise SystemExit("Unexpected original delivery changes: " + str(unexpected))

source = []
for folder in ["src", "scenes", "data", "tests", "tools"]:
    source.extend(p for p in (root / folder).rglob("*") if p.is_file() and p.suffix.lower() in {".gd", ".tscn", ".json", ".py", ".ps1", ".cmd"})
source += [root / "project.godot", root / "开始试玩.cmd", root / "docs/试玩说明.md", root / "docs/项目入口与版本索引.md"]
references = [p for p in (root / "ui参考图").rglob("*") if p.is_file() and p.suffix.lower() in {".jpg", ".png"}]
deliverables = [p for p in (root / "docs/UI与交互").rglob("*") if p.is_file() and p != target]
value = {"batch": "UI-01-HF-FIX", "date": "2026-10-04", "executor": "GPT/Codex",
         "versions": {"rules": "A v1.10", "requirements": "A-UI v1.0", "architecture": "B-UI v1.0", "layout": "C-UI v1.1", "assets": "D-UI v1.0"},
         "status": "SELF_CHECKED_PENDING_GEMINI_TARGETED_REVIEW_AND_USER_ACCEPTANCE",
         "sources": entries(source), "references": entries(references), "deliverables": entries(deliverables)}
target.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"sources": len(value["sources"]), "references": len(value["references"]), "deliverables": len(value["deliverables"]), "checks": checks}, ensure_ascii=False))
