# F6 runner vs R7 runner equivalence check (same dev smoke seeds)

Environment / run metadata:
- `controller`: src/ai/controllers/difficulty_ai_controller.gd
- `controller_policy_version`: 7 (frozen)
- `controller_sha256`: 2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0
- `f6_runner`: res://tools/headless/run_f6_bot_experiment.gd (accepted, unmodified)
- `f6_runner_sha256`: 84742df9b27f33485649e9790f1cbb1d385d7e54d0cdb6ab6172b3304585de1f
- `f6_fixture`: res://tests/fixtures/f6_experiment_fixture.gd (accepted, unmodified)
- `f6_fixture_sha256`: c274cff437069a05b733030799cbdcab1248eaf381053bc937145f966e5b18c9
- `r7_runner`: res://tools/headless/run_r7_bot_experiment.gd
- `r7_runner_sha256`: edc3bd2c62d702ddc245de1ab372506980cd4e3357862e42a511f2a03638a74d
- `r7_fixture`: res://tests/fixtures/r7_experiment_fixture.gd
- `r7_fixture_sha256`: 1ba28a5578196a6c0c71df99c8bd2f3214a93f7dce57ddbd420ef84971ee11ab
- `engine`: D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64.exe
- `r7_plan`: C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\equivalence_r7_plan.json
- `r7_plan_sha256`: 9515a1bd147ec1d78b85fb0c56709dc1458d79532fe4a749af556387fc852610
- `f6_plan`: C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\equivalence_f6_plan_1seed.json
- `f6_plan_sha256`: 1b5e3b597f3254fd3e4c5f340e5e220feb37d411585e8ba849549e6f6814f2ed
- `seeds`: `{"5": [741001], "8": [742001]}`
- `sharding`: every (seats,seed) group in one process; validation stage balanced cross rule (891/891/864/864)
- `r7_run`: `{"shards": 2, "elapsed_seconds": 86.422, "return_codes": [0, 0], "total_games": 78, "shard_pids": {"0": 38980, "1": 7244}, "shard_affinity_masks": {"0": 1, "1": 2}, "priority_classes": {"0": 16384, "1": 16384}}`
- `f6_run`: `{"shards": 2, "elapsed_seconds": 91.641, "return_codes": [0, 0], "shard_pids": {"0": 46900, "1": 54640}, "shard_affinity_masks": {"0": 4, "1": 8}, "priority_classes": {"0": 16384, "1": 16384}}`

F6 run shards: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\f6_out\results_shard_0.json, C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\f6_out\results_shard_1.json`

R7 run shards: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\r7_out\results_shard_0.json, C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\equivalence\r7_out\results_shard_1.json`

Compared fields: `focal_identity`, `focal_camp`, `focal_win`, `winning_camp`, `ticks`, `turns`

## Required arm correspondences

| F6 comparison | F6 policy | R7 arm | expected rows | compared rows | mismatches |
| --- | --- | --- | --- | --- | --- |
| comp_a_baseline | new_hard | c_v7hard | 13 | 13 | **0** |
| comp_a_baseline | baseline_hard | c_v2hard | 13 | 13 | **0** |
| comp_c_tiers | new_normal | c_v7normal | 13 | 13 | **0** |
| comp_c_tiers | new_easy | c_v7easy | 13 | 13 | **0** |
| comp_b_uniform | uniform | c_uniform | 13 | 13 | **0** |

## Extra correspondence (uniform opponent pool, same mapping rationale)

| F6 comparison | F6 policy | R7 arm | expected rows | compared rows | mismatches |
| --- | --- | --- | --- | --- | --- |
| comp_b_uniform | new_hard | c_v7vsuni | 13 | 13 | **0** |

## Mismatch details

None: every corresponding (seats, seed, focal_seat, arm) row agrees on all compared fields.

## Verdict

**PASS**: 65/65 required correspondence rows compared; 0 field mismatches. The R7 fixture builds the identical board/game as the accepted F6 fixture (focal identity, camp, win, winning camp, ticks and turns all equal).

Extra correspondence (c_v7vsuni) mismatches: 0 over 13 rows (informational only).

