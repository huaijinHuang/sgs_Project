# 第一位原创武将规则验证

- 依据：芳菲仙子 初版
- 执行命令：`run_fairy_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：20（通过 20，失败 0）
- 断言数：314（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| first_original_hero | world chapter taxonomy and invalid references | 5 | 通过 |
| first_original_hero | initial resources and first round boundaries | 14 | 通过 |
| first_original_hero | fanghua suits [0, 0, 0, 0, 0] | 14 | 通过 |
| first_original_hero | fanghua suits [0, 1, 0, 1, 0] | 20 | 通过 |
| first_original_hero | fanghua suits [0, 1, 2, 0, 1] | 14 | 通过 |
| first_original_hero | fanghua suits [0, 1, 2, 3, 0] | 14 | 通过 |
| first_original_hero | slipper draws once per later round until supply exhausted | 49 | 通过 |
| first_original_hero | xianling virtual card cost 1 | 11 | 通过 |
| first_original_hero | xianling virtual card cost 2 | 42 | 通过 |
| first_original_hero | xianling virtual card cost 3 | 42 | 通过 |
| first_original_hero | qi all zones and negative states with no nullify | 22 | 通过 |
| first_original_hero | white jade slipper payment and exhausted discard | 4 | 通过 |
| first_original_hero | protection before real slash response and expiry | 9 | 通过 |
| first_original_hero | first-round own fanghua remains active and own virtual card is prevented | 8 | 通过 |
| first_original_hero | deferred bonus is once only; forged energy snapshot rejected | 3 | 通过 |
| first_original_hero | white jade slipper actual judgment insertion offers optional discard recovery | 5 | 通过 |
| first_original_hero | virtual trick is counterable and resumes identically from pending save | 23 | 通过 |
| first_original_hero | legacy vanilla snapshots remain compatible | 2 | 通过 |
| first_original_hero | actual full match with original hero 5 seats | 6 | 通过 |
| first_original_hero | actual full match with original hero 8 seats | 6 | 通过 |
