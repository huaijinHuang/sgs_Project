import json
from pathlib import Path

p = Path(".local/F6Experiment/validation/results.json")
data = json.loads(p.read_text(encoding="utf-8"))
data["elapsed_us"] = 512020000
p.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
print("Updated validation elapsed_us to 512020000 (512.02s)")
