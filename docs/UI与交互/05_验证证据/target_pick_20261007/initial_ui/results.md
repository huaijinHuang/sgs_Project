# 过河拆桥 / 顺手牵羊暗牌交互回归

- 依据：real UI signals and hidden hand projection
- 执行命令：`run_target_pick_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：10（通过 8，失败 2）
- 断言数：896（失败 2）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| target_pick_ui | 5 seats / 8 blind pick, secrecy, save/load and stale clicks | 80 | 通过 |
| target_pick_ui | 5 seats / 8 public equipment and judgment selection | 48 | 通过 |
| target_pick_ui | 5 seats / 9 blind pick, secrecy, save/load and stale clicks | 80 | 通过 |
| target_pick_ui | 5 seats / 9 public equipment and judgment selection | 48 | 通过 |
| target_pick_ui | 5 seats long hand scroll, next request, autoplay and lobby cleanup | 168 | **失败** |
| target_pick_ui | 8 seats / 8 blind pick, secrecy, save/load and stale clicks | 86 | 通过 |
| target_pick_ui | 8 seats / 8 public equipment and judgment selection | 60 | 通过 |
| target_pick_ui | 8 seats / 9 blind pick, secrecy, save/load and stale clicks | 86 | 通过 |
| target_pick_ui | 8 seats / 9 public equipment and judgment selection | 60 | 通过 |
| target_pick_ui | 8 seats long hand scroll, next request, autoplay and lobby cleanup | 180 | **失败** |

## 失败明细

- [target_pick_ui / 5 seats long hand scroll, next request, autoplay and lobby cleanup] last back visible after scroll
- [target_pick_ui / 8 seats long hand scroll, next request, autoplay and lobby cleanup] last back visible after scroll
