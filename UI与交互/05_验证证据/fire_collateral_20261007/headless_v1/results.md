# 火攻与借刀杀人真实鼠标交互回归

- 依据：public reveal and ordered legal roles
- 执行命令：`run_fire_collateral_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：10（通过 8，失败 2）
- 断言数：976（失败 8）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| fire_collateral_mouse_interaction | 5 seats fire reveal, secrecy, resize, load, decline=false | 70 | 通过 |
| fire_collateral_mouse_interaction | 5 seats fire reveal, secrecy, resize, load, decline=true | 67 | 通过 |
| fire_collateral_mouse_interaction | 5 seats all ordered collateral pairs through actual mouse input | 292 | **失败** |
| fire_collateral_mouse_interaction | 5 seats collateral exact command, use_slash=false | 25 | 通过 |
| fire_collateral_mouse_interaction | 5 seats collateral exact command, use_slash=true | 28 | 通过 |
| fire_collateral_mouse_interaction | 8 seats fire reveal, secrecy, resize, load, decline=false | 73 | 通过 |
| fire_collateral_mouse_interaction | 8 seats fire reveal, secrecy, resize, load, decline=true | 70 | 通过 |
| fire_collateral_mouse_interaction | 8 seats all ordered collateral pairs through actual mouse input | 292 | **失败** |
| fire_collateral_mouse_interaction | 8 seats collateral exact command, use_slash=false | 28 | 通过 |
| fire_collateral_mouse_interaction | 8 seats collateral exact command, use_slash=true | 31 | 通过 |

## 失败明细

- [fire_collateral_mouse_interaction / 5 seats all ordered collateral pairs through actual mouse input] mouse control exists
- [fire_collateral_mouse_interaction / 5 seats all ordered collateral pairs through actual mouse input] switching card clears collateral role（期望 -1，实际 2）
- [fire_collateral_mouse_interaction / 5 seats all ordered collateral pairs through actual mouse input] mouse control exists
- [fire_collateral_mouse_interaction / 5 seats all ordered collateral pairs through actual mouse input] switching card clears collateral role（期望 -1，实际 2）
- [fire_collateral_mouse_interaction / 8 seats all ordered collateral pairs through actual mouse input] mouse control exists
- [fire_collateral_mouse_interaction / 8 seats all ordered collateral pairs through actual mouse input] switching card clears collateral role（期望 -1，实际 2）
- [fire_collateral_mouse_interaction / 8 seats all ordered collateral pairs through actual mouse input] mouse control exists
- [fire_collateral_mouse_interaction / 8 seats all ordered collateral pairs through actual mouse input] switching card clears collateral role（期望 -1，实际 2）
