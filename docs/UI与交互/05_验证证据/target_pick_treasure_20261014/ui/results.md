# 拆取宝物控件回归

- 依据：合成鼠标点击真实控件；公开宝物显示、弃置保护、顺手获得、滚动及存读档
- 执行命令：`run_target_pick_treasure_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：6（通过 6，失败 0）
- 断言数：156（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| target_pick_treasure_actual_mouse | 1440x900 trick=8 treasure=10007 protected=true | 29 | 通过 |
| target_pick_treasure_actual_mouse | 1440x900 trick=8 treasure=10006 protected=false | 24 | 通过 |
| target_pick_treasure_actual_mouse | 1440x900 trick=9 treasure=10007 protected=false | 25 | 通过 |
| target_pick_treasure_actual_mouse | 1100x800 trick=8 treasure=10007 protected=true | 29 | 通过 |
| target_pick_treasure_actual_mouse | 1100x800 trick=8 treasure=10006 protected=false | 24 | 通过 |
| target_pick_treasure_actual_mouse | 1100x800 trick=9 treasure=10007 protected=false | 25 | 通过 |
