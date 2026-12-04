# 主公一号位与座次顺序真实界面检查

- 依据：B-UI v1.1 / C-UI v1.3
- 执行命令：`render_seat_numbering.gd`
- 结果：全部通过
- 套件数：1
- 用例数：6（通过 6，失败 0）
- 断言数：165（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| seat_numbering_ui | 5_human_lord 开局、公开座次、目标引用与战况一致 | 32 | 通过 |
| seat_numbering_ui | 5_human_other 开局、公开座次、目标引用与战况一致 | 31 | 通过 |
| seat_numbering_ui | 5_human_other 最小窗口座次顺序 | 6 | 通过 |
| seat_numbering_ui | 8_human_lord 开局、公开座次、目标引用与战况一致 | 44 | 通过 |
| seat_numbering_ui | 8_human_other 开局、公开座次、目标引用与战况一致 | 43 | 通过 |
| seat_numbering_ui | 8_human_other 最小窗口座次顺序 | 9 | 通过 |
