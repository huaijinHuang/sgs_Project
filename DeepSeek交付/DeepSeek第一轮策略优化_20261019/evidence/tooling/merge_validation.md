# R7 merger adversarial reverse-validation

Generated: `2026-10-19T06:59:52.571457+00:00`

Tool under test: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py` (sha256 `58af8e1221d4ffc40296f6519c2dff9ed032aeac370130cd93e8569934ea78eb`)

Base data: real successful 4-shard smoke run `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\smoke_run`

Base plan: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\smoke_plan.json` (sha256 `107e5b4663c90e6ca5ba35400b754c66ce788c6ba7989ff77b5e04605ec29c1d`), stage `dev`, 4 shards, 234 games, run start epoch `1792390804.063`

Method: every case is a byte copy of the smoke shard files; exactly one tamper is applied; the scheduler is invoked as `python run_r7_experiment.py <case_dir> dev <plan> --num-shards 4 --merge-only`. Each case also pre-seeds a stale `results.json` to prove the merger deletes it on rejection.

## Positive control

| case | tamper | exit code | results.json produced | merged games | failures | illegal | verdict |
| --- | --- | --- | --- | --- | --- | --- | --- |
| positive_control_untampered | none (byte copies of the real smoke run, mtimes normalized after run start) | 0 | True | 234 | 0 | 0 | **ACCEPTED** |

## Rejected cases

| # | case | tamper | exit code | results.json produced | tmp files | stale results.json removed | expected rejection keyword | rejection message | verdict |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | tamper_focal_win | shard 0 game[0].focal_win 0 -> 1 (camps unchanged) | 1 | False | none | True | `focal_win` | MERGE REJECTED: shard 0 game focal_win=1 inconsistent with focal_camp='camp_lord' winning_camp='camp_rebel' (expected 0) | **REJECTED** |
| 2 | tamper_delete_task | shard 1: removed 1 game (seats=8 seed=742002 focal=8 arm=c_v6easy) and self-consistently updated totals | 1 | False | none | True | `coverage` | MERGE REJECTED: incomplete plan coverage: expected 234 tasks, executed 233 (missing=1, unexpected=0); first missing=[(8, 742002, 8, 'c_v6easy', 'v6_easy', 'v2_normal')] | **REJECTED** |
| 3 | tamper_stale_mtime | shard 2: mtime forced to run_start-600s | 1 | False | none | True | `stale` | MERGE REJECTED: shard 2 is stale: mtime 1792390204.063 is older than run start 1792390804.063 (tolerance 5.0s); refusing to mix old results | **REJECTED** |
| 4 | tamper_plan_sha256 | shard 3: plan_sha256 107e5b46... -> 00000000... | 1 | False | none | True | `plan_sha256` | MERGE REJECTED: shard 3 plan_sha256 mismatch: expected 107e5b4663c90e6ca5ba35400b754c66ce788c6ba7989ff77b5e04605ec29c1d, got '0000000000000000000000000000000000000000000000000000000000000000' | **REJECTED** |
| 5 | tamper_embedded_plan | shard 0: embedded plan max_ticks_per_game -> 9999 (declared plan_sha256 unchanged) | 1 | False | none | True | `embedded plan` | MERGE REJECTED: shard 0 embedded plan does not match the trusted plan content | **REJECTED** |
| 6 | tamper_duplicate_task | shard 0: duplicated its last game row (same task key) | 1 | False | none | True | `duplicate task` | MERGE REJECTED: duplicate task (8, 742002, 8, 'c_v6normal', 'v6_normal', 'v2_normal') found (shard 0) | **REJECTED** |
| 7 | tamper_undeclared_task | shard 0 game[0]: arm_id/comparison -> c_bogus (not in declared arms) | 1 | False | none | True | `undeclared task` | MERGE REJECTED: shard 0 contains an undeclared task (5, 741001, 1, 'c_bogus', 'v2_hard', 'v2_normal') (not derivable from plan+stage) | **REJECTED** |
| 8 | tamper_comparison_mismatch | shard 0 game[0]: comparison no longer equals arm_id | 1 | False | none | True | `comparison` | MERGE REJECTED: shard 0 game comparison 'c_v2hard_renamed' does not equal arm_id 'c_v2hard' (arm_id/comparison consistency) | **REJECTED** |
| 9 | tamper_count_mismatch | shard 1: total_games declaration +1 | 1 | False | none | True | `total_games` | MERGE REJECTED: shard 1 total_games declaration mismatch: games=59, declared=60 | **REJECTED** |
| 10 | tamper_engine_mismatch | shard 2: engine string -> fake-engine-0.0 | 1 | False | none | True | `engine mismatch` | MERGE REJECTED: shard 2 engine mismatch: shard 0='4.7.2-stable (official)', shard 2='fake-engine-0.0' | **REJECTED** |
| 11 | tamper_missing_shard | shard 3: results_shard_3.json deleted | 1 | False | none | True | `missing shard` | MERGE REJECTED: missing shard file for shard 3: C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_missing_shard\results_shard_3.json | **REJECTED** |
| 12 | no_execution_json | execution.json deleted (no way to establish run start epoch) | 1 | False | none | True | `cannot establish run start` | MERGE REJECTED: cannot establish run start time (no execution.json started_epoch and no --not-before given) | **REJECTED** |

## Commands

```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\base dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\base\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_focal_win dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_focal_win\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_delete_task dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_delete_task\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_stale_mtime dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_stale_mtime\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_plan_sha256 dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_plan_sha256\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_embedded_plan dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_embedded_plan\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_duplicate_task dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_duplicate_task\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_undeclared_task dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_undeclared_task\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_comparison_mismatch dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_comparison_mismatch\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_count_mismatch dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_count_mismatch\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_engine_mismatch dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_engine_mismatch\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_missing_shard dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\tamper_missing_shard\plan.json --num-shards 4 --merge-only
```
```
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\deepseek\run_r7_experiment.py C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\no_execution_json dev C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\harness\merge_validation\cases\no_execution_json\plan.json --num-shards 4 --merge-only
```

## Verdict

PASS: the untampered smoke data merges with exit code 0 and 234 games, and all 12 tampered cases are rejected with a non-zero exit code, no `results.json`, no temporaries and the expected rejection message.

