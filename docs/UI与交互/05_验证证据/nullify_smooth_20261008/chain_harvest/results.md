# 铁索连环 / 五谷丰登交互回归

- 依据：UI card interactions
- 执行命令：`run_chain_harvest_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：6（通过 4，失败 2）
- 断言数：315（失败 4）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| chain_harvest_ui | 5 seats real iron-chain state lifecycle | 30 | 通过 |
| chain_harvest_ui | 5 seats real harvest selection, AI, save/load, cleanup | 67 | 通过 |
| chain_harvest_ui | 5 seats harvest keeps human nullify response reachable | 35 | **失败** |
| chain_harvest_ui | 8 seats real iron-chain state lifecycle | 39 | 通过 |
| chain_harvest_ui | 8 seats real harvest selection, AI, save/load, cleanup | 97 | 通过 |
| chain_harvest_ui | 8 seats harvest keeps human nullify response reachable | 47 | **失败** |

## 失败明细

- [chain_harvest_ui / 5 seats harvest keeps human nullify response reachable] nullify choices stay visible
- [chain_harvest_ui / 5 seats harvest keeps human nullify response reachable] nullify choices stay visible
- [chain_harvest_ui / 8 seats harvest keeps human nullify response reachable] nullify choices stay visible
- [chain_harvest_ui / 8 seats harvest keeps human nullify response reachable] nullify choices stay visible
