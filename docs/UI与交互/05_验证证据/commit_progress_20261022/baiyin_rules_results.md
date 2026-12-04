# 白银狮子离场回血回归

- 依据：芳菲拆桥、顺手、换装与无效移动边界
- 执行命令：`run_baiyin_leave_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：15（通过 15，失败 0）
- 断言数：184（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| baiyin_equipment_leave | trick 8 source 1 target 2 round 1 full false nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 8 source 1 target 2 round 2 full false nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 8 source 2 target 3 round 2 full false nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 9 source 1 target 2 round 1 full false nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 9 source 2 target 1 round 2 full false nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 8 source 1 target 2 round 2 full true nullify false | 18 | 通过 |
| baiyin_equipment_leave | trick 8 source 2 target 1 round 1 full false nullify false | 9 | 通过 |
| baiyin_equipment_leave | trick 8 source 1 target 2 round 2 full false nullify true | 20 | 通过 |
| baiyin_equipment_leave | played armor replaces lion exactly once for owner 1 | 8 | 通过 |
| baiyin_equipment_leave | played armor replaces lion exactly once for owner 2 | 8 | 通过 |
| baiyin_equipment_leave | zone move boundary discard | 6 | 通过 |
| baiyin_equipment_leave | zone move boundary transfer | 7 | 通过 |
| baiyin_equipment_leave | zone move boundary hand | 6 | 通过 |
| baiyin_equipment_leave | zone move boundary failed | 6 | 通过 |
| baiyin_equipment_leave | zone move boundary dead | 6 | 通过 |
