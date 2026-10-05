# 可玩原型架构增量 B v1.3.9

2026-10-03 America/New_York；需求方明确选择可玩原型；AUTH-B-STAGE-001保持。以已自验的规则内核、F4-B控制器／投影、difficulty-visible:2为基础接入单机真人1号与其余AI。正式原创武将技能仍未定义，本批明确采用无技能测试角色，不借原型擅自创造正式规则。

原型分两层：PrototypeSession（RefCounted）仅包装会话创建、公开观察、PlayerController／SelectionModel、外层控制器切换和本地快照；PrototypeTable（Control）只依据包装层数据绘制[已定C/D原型规范](三国杀游戏创新与复刻_可玩原型界面规范_C-PROTOTYPE_v1.0.md)，不能直接写规则字段或查询秘密手牌／身份。真人输入与AI共用Runner正式输入校验；每帧至多一tick，真人待答暂停自动循环。

工程默认主场景新增scenes/prototype_table.tscn；新增“开始试玩.cmd”启动GUI，引擎便携路径保持。已存在所有--script无界面入口保持。原型本地存档在.local/PlayablePrototype，测试／截图在独立.local/PrototypeQA，旧回归文件不改。读档失败保留活会话；关闭／新局释放旧内核。

规则身份、牌表与正式技能边界保持；AI声明仍B v1.3.8／AI G v1.35，新增独立PROTOTYPE声明B v1.3.9／C-PROTOTYPE v1.0。PERF-F5-001 OPEN／DEFERRED，当前52局89秒、208局359秒可支持小批迭代；STAT-F6-001仍OPEN。性能优化仅在批量工作实际拖慢迭代或玩家可感知延迟时重新剖析，不能为了原型跳过输入／不变量校验。

验证须覆盖五人／八人真人待答、真实合法输入／非法草稿保持、身份与手牌隔离、控制器托管接管、真实存档续跑、错误存档不替换当前会话以及关闭释放。使用实际Godot渲染截图检查5／8人围桌和手牌／候选是否重叠。原型自验不代替Gemini独立审查或需求方最终体验验收。
