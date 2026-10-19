"""Attribute every non-completed game to the controller that actually stalled.

Reads each failed_*.json (compact record), decodes the sections, and reports per seat:
policy_version, difficulty, decision count. The stalled controller is the seat with the
overwhelming majority of decisions; its policy_version identifies the owner.
"""
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(r"C:\Users\junxu\.codex\worktrees\2b68\sgs_Project")


def dec(node):
    if not isinstance(node, list) or len(node) != 2:
        return node
    t, v = node
    if t == "str":
        return v
    if t == "int":
        return int(v)
    if t == "float":
        return float(v)
    if t == "bool":
        return bool(v)
    if t == "null":
        return None
    if t == "array":
        return [dec(x) for x in v]
    if t == "dict":
        return {dec(k): dec(val) for k, val in v}
    return v


def main() -> int:
    run = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".local/DeepSeekR7_20261019/validation_run_v8"
    out_path = Path(sys.argv[2]) if len(sys.argv) > 2 else run / "failure_attribution.json"
    rows = []
    for f in sorted(run.glob("failed_*.json")):
        raw = json.loads(f.read_text(encoding="utf-8"))
        secs = dec(raw["data"])
        ctrls = secs["controllers"]
        inputs = secs["inputs"]
        per_seat = Counter(it.get("raw", {}).get("seat_id") for it in inputs)
        stalled_seat, decisions = per_seat.most_common(1)[0]
        c = ctrls.get(stalled_seat, {})
        tail = Counter((it.get("raw", {}).get("seat_id"),
                        it.get("normalized", {}).get("kind"),
                        it.get("normalized", {}).get("action_kind")) for it in inputs[-6:])
        rows.append({
            "record": f.name,
            "record_bytes": f.stat().st_size,
            "total_inputs": len(inputs),
            "stalled_seat": stalled_seat,
            "stalled_policy_version": str(c.get("policy_version", "")),
            "stalled_difficulty": str(c.get("difficulty", "")),
            "stalled_decisions": decisions,
            "all_seats": {str(seat): {"policy_version": str(x.get("policy_version", "")),
                                      "difficulty": str(x.get("difficulty", "")),
                                      "decisions": int(x.get("decisions", 0))}
                          for seat, x in sorted(ctrls.items())},
            "tail_requests": [list(x) for x in tail.most_common(4)],
        })
        print(f"{f.name}: stalled seat {stalled_seat} policy_version={c.get('policy_version')} "
              f"decisions={decisions}/{len(inputs)}")
    summary = Counter(r["stalled_policy_version"] for r in rows)
    payload = {"schema": "ds-r8-failure-attribution-1", "run_dir": str(run),
               "failed_games": len(rows), "stalled_policy_version_counts": dict(summary),
               "rows": rows}
    out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    print("stalled policy versions:", dict(summary))
    print("wrote", out_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
