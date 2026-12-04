# R7 execution evidence independent verification

Run directory: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\DeepSeekR7_20261019\validation_run`

Plan: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tests\data\ds_r7_experiment_plan.json` (sha256 `d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e`), stage `validation`, 4 shards, expected 3510 tasks

## Checks

| # | check | result | detail |
| --- | --- | --- | --- |
| 1 | execution.schema | **PASS** | schema='ds-r7-experiment-execution-1' |
| 2 | execution.stage | **PASS** | execution.stage='validation' expected='validation' |
| 3 | execution.shards | **PASS** | execution.shards=4 expected=4 |
| 4 | execution.plan_sha256 | **PASS** | execution.plan_sha256='d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e' actual_plan_sha='d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e' |
| 5 | execution.started_epoch | **PASS** | started_epoch=1792394582.5846367 |
| 6 | execution.utc_window | **PASS** | started_utc='2026-10-19T07:23:02.584636+00:00' finished_utc='2026-10-19T08:16:42.469662+00:00' |
| 7 | execution.elapsed_positive | **PASS** | elapsed_seconds=3219.8910000000033 |
| 8 | execution.shard_timeout | **PASS** | shard_timeout_seconds=3600.0 |
| 9 | execution.shards_detail_count | **PASS** | shards_detail=4 expected=4 |
| 10 | execution.shards_detail_fields | **PASS** | per-shard pid/exit/timeout/priority/affinity/logs/utc all verified |
| 11 | execution.no_timeouts | **PASS** | timed_out_shards=[] |
| 12 | execution.return_codes_are_success_or_declared_failure | **PASS** | return_codes=[1, 1, 0, 0] (0 = clean shard, 1 = shard with failed/illegal games; anything else would mean a crash) |
| 13 | samples.file_exists | **PASS** | process_samples.json exists |
| 14 | samples.owned_all_present | **PASS** | owned found=[21844, 45968, 57920, 65768] expected=[21844, 45968, 57920, 65768] |
| 15 | samples.owned_count | **PASS** | owned_engine_process_count=4 expected=4 |
| 16 | samples.owned_priority_below_normal | **PASS** | owned_priority_all_below_normal=True |
| 17 | samples.owned_affinity_authorized | **PASS** | owned_affinity_all_authorized=True |
| 18 | samples.owned_affinity_per_shard | **PASS** | owned per-shard affinity masks: {0: 1, 1: 2, 2: 4, 3: 8} |
| 19 | shards.envelope_and_rows | **PASS** | all shard envelopes, required row fields and task declarations verified |
| 20 | shards.task_coverage | **PASS** | covered=3510 expected=3510 missing=0 unexpected=0 |
| 21 | tasks.per_arm_and_cell_coverage | **PASS** | cells=390 expected_cells_per_arm=390; per-arm counts={'c_uniform': 390, 'c_v2hard': 390, 'c_v6easy': 390, 'c_v6hard': 390, 'c_v6normal': 390, 'c_v7easy': 390, 'c_v7hard': 390, 'c_v7normal': 390, 'c_v7vsuni': 390} |
| 22 | rows.per_game_timeout_bound | **PASS** | max total_game_us=45.357s (per-game guard is 180s) |
| 23 | execution.return_codes_match_declared_failures | **PASS** | return_codes=[1, 1, 0, 0] expected_from_shards=[1, 1, 0, 0] |
| 24 | run.failed_game_snapshots | **PASS** | failed_*.json snapshots=4, recomputed failed games=4 (contract 2.4: failures preserved verbatim, never re-run or dropped) |
| 25 | merged.results_absent_ok | **PASS** | results.json absent (raw failures=4 illegal=0) |
| 26 | logs.engine_log_count | **PASS** | engine logs=4 expected=4 |
| 27 | logs.contract0_noise_present | **PASS** | certificate-store noise lines=8 across 8 logs |
| 28 | logs.no_script_parse_compile_invalid_warning_leak | **PASS** | fatal/warning/leak lines (excluding contract-0 noise)=0 |
| 29 | controller.frozen_sha256 | **PASS** | controller path=archive\阶段实施与测试证据\DeepSeek第一轮策略优化_20261019\baseline_materials\frozen_v7_difficulty_ai_controller.gd sha256=2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0 expected=2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0 |

## Summary data

```json
{
  "plan_sha256": "d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e",
  "expected_task_count": 3510,
  "execution_schema": "ds-r7-experiment-execution-1",
  "shard_pids": {
    "0": 65768,
    "1": 57920,
    "2": 45968,
    "3": 21844
  },
  "expected_masks": {
    "0": 1,
    "1": 2,
    "2": 4,
    "3": 8
  },
  "process_sample": {
    "engine_process_count": 4,
    "owned_engine_process_count": 4,
    "foreign_engine_process_count": 0,
    "foreign_engine_processes": []
  },
  "shard_failures": {
    "0": 1,
    "1": 3,
    "2": 0,
    "3": 0
  },
  "shard_illegal": {
    "0": 0,
    "1": 0,
    "2": 0,
    "3": 0
  },
  "failed_game_snapshots": [
    "failed_5_783120_4_c_v6hard_v6_hard.json",
    "failed_5_783120_4_c_v6normal_v6_normal.json",
    "failed_5_783120_4_c_v7normal_v7_normal.json",
    "failed_8_784101_2_c_v7easy_v7_easy.json"
  ],
  "max_total_game_us": 45357198,
  "cells": 390,
  "shard_game_counts": {
    "0": 891,
    "1": 891,
    "2": 864,
    "3": 864
  },
  "raw_total_games": 3510,
  "raw_failures": 4,
  "raw_illegal": 0,
  "log_scan": {
    "files": 8,
    "known_noise_lines": 8,
    "fatal_total": 0,
    "per_file": [
      {
        "file": "engine_0.log",
        "exists": true,
        "bytes": 1620,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "engine_1.log",
        "exists": true,
        "bytes": 1814,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "engine_2.log",
        "exists": true,
        "bytes": 1527,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "engine_3.log",
        "exists": true,
        "bytes": 1527,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "stdout_0.log",
        "exists": true,
        "bytes": 1643,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "stdout_1.log",
        "exists": true,
        "bytes": 1839,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "stdout_2.log",
        "exists": true,
        "bytes": 1549,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      },
      {
        "file": "stdout_3.log",
        "exists": true,
        "bytes": 1549,
        "known_noise": 1,
        "fatal": {
          "script_error": 0,
          "parse_error": 0,
          "compile_error": 0,
          "invalid_call": 0,
          "warning": 0,
          "leak": 0
        },
        "fatal_total": 0
      }
    ]
  },
  "controller_sha256": "2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0",
  "controller_path": "archive\阶段实施与测试证据\\DeepSeek第一轮策略优化_20261019\\baseline_materials\\frozen_v7_difficulty_ai_controller.gd"
}
```

## Verdict

**PASS**: all 29 independent checks passed.

