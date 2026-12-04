# 随机五选一选将验证

- 依据：五人/八人，32种种子，抽样不重复、不强塞正式武将、候选外不可选
- 执行命令：`run_selection_sampling_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：2（通过 2，失败 0）
- 断言数：936（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| random_five_candidates | sample five distinct heroes before showing selection; seats=5 | 468 | 通过 |
| random_five_candidates | sample five distinct heroes before showing selection; seats=8 | 468 | 通过 |
