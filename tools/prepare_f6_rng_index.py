"""Preserve exact integer states from existing JSON before Godot's float parsing."""
import hashlib
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
output = root / 'rng_exact_index.json'
if output.exists():
    raise SystemExit('Refusing to overwrite RNG evidence')
result = {'schema': 'f6-exact-rng-index-1', 'stages': {}}
for stage in ['pilot', 'validation']:
    path = root / stage / 'results.json'
    raw = path.read_bytes()
    data = json.loads(raw)
    games = {}
    for row in data['games']:
        rng = row['final_rng']
        if 'state_decimal' in rng:
            value = rng['state_decimal']
            assert isinstance(value, str) and str(int(value)) == value, 'State must be a canonical decimal string'
            state = int(value)
        else:
            state = rng['state']
            assert type(state) is int, 'Legacy state must be an exact JSON integer'
        assert -(2**63) <= state < 2**63, 'State must fit the signed 64-bit RNG snapshot'
        key = f"{row['seats']}:{row['seed']}:{row['focal_seat']}:{row['focal_policy']}"
        assert key not in games, 'Duplicate game key in RNG evidence'
        games[key] = {'seed': rng['seed'], 'calls': rng['calls'], 'state_decimal': str(state)}
    result['stages'][stage] = {'source_sha256': hashlib.sha256(raw).hexdigest(), 'games': games}
output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('Exact RNG rows:', sum(len(s['games']) for s in result['stages'].values()))
