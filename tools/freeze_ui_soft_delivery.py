"""Freeze the three soft recommendation repairs without replacing prior review evidence."""
import hashlib
import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
root = Path(__file__).resolve().parents[1]
area = root / "docs/UI与交互"
baseline_path = area / "05_验证证据/soft_fix_baseline_20261004.json"
verification = area / "05_验证证据/soft_fix_baseline_verification.json"
target = area / "03_GPT实施/UI-01_软性建议修复工程与交付指纹_2026-10-04.json"
if target.exists() or verification.exists():
    raise SystemExit("Do not overwrite frozen repair evidence")
baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
expected = {"src/presentation/ui/game_ui.gd", "src/version_declaration.gd", "tools/run_ui_capture.py",
            "tools/headless/render_ui_layout_fix.gd", "docs/项目入口与版本索引.md", "docs/UI与交互/界面与交互工作区索引.md", "docs/UI与交互/试玩说明.md"}
changed, missing = [], []
for entry in baseline["entries"]:
    path = root / entry["path"]
    if not path.is_file(): missing.append(entry["path"])
    elif path.stat().st_size != entry["bytes"] or hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"]:
        changed.append(entry["path"])
unexpected = sorted(set(changed) - expected)
if missing or unexpected:
    raise SystemExit("Unexpected baseline differences: " + str({"missing": missing, "unexpected": unexpected}))
def entries(paths):
    return [{"path": p.relative_to(root).as_posix(), "bytes": p.stat().st_size,
             "sha256": hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(set(paths))]
review_files = [p for p in (area / "04_Gemini审查").rglob("*") if p.is_file()]
verification.write_text(json.dumps({"date": "2026-10-04", "executor": "GPT/Codex", "baseline_files": len(baseline["entries"]),
    "baseline_sha256": hashlib.sha256(baseline_path.read_bytes()).hexdigest(), "changed": changed, "missing": missing,
    "unexpected": unexpected, "independent_review_files": entries(review_files)}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
sources = [p for folder in ["src", "scenes", "data", "tests", "tools"] for p in (root / folder).rglob("*")
           if p.is_file() and p.suffix.lower() in {".gd", ".tscn", ".json", ".py", ".ps1", ".cmd"}]
sources += [root / "project.godot", root / "开始试玩.cmd", root / "docs/试玩说明.md", root / "docs/项目入口与版本索引.md"]
references = [p for p in (root / "ui参考图").rglob("*") if p.is_file() and p.suffix.lower() in {".jpg", ".png"}]
deliverables = [p for p in area.rglob("*") if p.is_file() and p != target]
value = {"batch": "UI-01-SOFT-FIX", "date": "2026-10-04", "executor": "GPT/Codex",
         "versions": {"rules": "A v1.10", "requirements": "A-UI v1.0", "architecture": "B-UI v1.0", "layout": "C-UI v1.2", "assets": "D-UI v1.0"},
         "status": "SELF_CHECKED_PENDING_GEMINI_REVIEW_AND_USER_ACCEPTANCE",
         "sources": entries(sources), "references": entries(references), "deliverables": entries(deliverables)}
target.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"sources": len(value["sources"]), "references": len(value["references"]), "deliverables": len(value["deliverables"]), "changed": changed}, ensure_ascii=False))
