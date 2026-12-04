# 尊雅自身牌效回归

- 依据：实际发动尊雅后使用实体牌、他人群体牌保护与三档 AI 自用仙灵
- 执行命令：`run_zunya_self_effect_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：7（通过 7，失败 0）
- 断言数：216（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| zunya_self_card_effects | protected target receives card 47 from seat 1 | 16 | 通过 |
| zunya_self_card_effects | protected target receives card 60 from seat 1 | 21 | 通过 |
| zunya_self_card_effects | protected target receives card 41 from seat 1 | 41 | 通过 |
| zunya_self_card_effects | protected target receives card 48 from seat 1 | 46 | 通过 |
| zunya_self_card_effects | protected target receives card 41 from seat 2 | 37 | 通过 |
| zunya_self_card_effects | protected target receives card 48 from seat 2 | 41 | 通过 |
| zunya_self_card_effects | AI uses self draw during active zunya | 14 | 通过 |
