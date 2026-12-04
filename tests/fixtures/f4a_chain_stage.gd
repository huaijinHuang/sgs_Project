## 【历史资产标注（F4-A／P-009 收尾 N-3）】
## 本文件是**上一轮**（AUD-F4A-Q02／AUD-F4A-Q03 定向修复）的历史测试资产，其两个置景
## `stage_chain_children`／`stage_prevented_middle` 依赖「初始伤害帧一次性压入全体传导子帧、
## 再按 LIFO 反序结算」的旧实现语义。该语义已被 A v1.10 2.11 与 B v1.3.3 15.3 取代：
## 新规则以当前回合角色原席位为锚点逐席检查、一次只分派一个子伤害。
## 本文件**已被** `tests/fixtures/f4a_chain_scheduler_stage.gd`（阶段夹具／非正式牌集自然可达）
## **取代**，当前全仓**无任何引用**；保留仅为追溯上一轮证据，不得据此实现新逻辑或编写新断言。
## 特别说明：本文件注释中引用的 `SessionKernel.push_chain_damage_frames`（旧的一次性压栈入口）
## 已在本批（P-009）删除，现行为 `push_chain_damage_frame` 单帧分派入口；旧注释不得作为
## 实现依据或断言依据。新用例请一律使用 `f4a_chain_scheduler_stage.gd`。

## F4-A 定向修复（AUD-F4A-Q02／AUD-F4A-Q03）测试专用置景与依赖替身。
##
## 适用范围：只被 `tests/` 下的用例引用；**不进入 `src/` 规则代码**，
## 不新增牌效、不修改免疫规则、不在规则代码中添加测试开关、不跳过任何结算步骤。
##
## 提供的两个置景：
##   1) `stage_chain_children`：用一个**真实的初始伤害帧**把铁索传导推进到
##      「传导子帧刚由内核压入、尚未结算」的时刻，供用例断言 pending 记录、
##      压栈顺序与实际 LIFO 执行顺序（AUD-F4A-Q03）。
##   2) `stage_prevented_middle`：在 (1) 的基础上，**只**把指定子帧携带的 `cause`
##      替换为原伤害的 `cause`（`slash`）与一张黑色实体杀，使正式防具「仁王盾」
##      的真实完全防止分支在传导子伤害上被命中（AUD-F4A-Q02 中间完全防止契约验证）。
##
## 为什么需要依赖替身（与正式牌集端到端覆盖的区别）：
##   内核 `SessionKernel.push_chain_damage_frames` 把传导子伤害的 `cause` 固定为
##   `chain_conduction`（`session_kernel.gd:752`）。`DamageFrame` 的全部「完全防止」来源为：
##     (1) `target_dead`（目标已阵亡）与 (2) `chain_target_no_longer_chained`（目标已不横置）
##         —— 两者与 `cause` 无关，但都不是「伤害被防止」的语义（前者目标已死，
##         后者目标已不再横置），不能作为 T47「中间完全防止」的证据；
##     (3) 藤甲：`cause=nanmanruqin|wanjianqifa` 或 `cause=slash` 且普通属性
##         —— 这些伤害都不会产生火／雷传导；
##     (4) 仁王盾：`cause=slash` 且黑色实体杀；(5) 寒冰剑：`cause=slash` 且来源装备寒冰剑
##         —— (3)(4)(5) 都要求 `cause≠chain_conduction`；
##     (6) 白银狮子只把大于 1 的伤害减为 1，不是完全防止。
##   因此「目标仍横置 + 传导子伤害被完全防止」在正式牌集端到端**不可达**。
##   (2) 因此只替换该子帧的 `cause`／`card_id` 两个输入字段，其余流程
##   （真实 `DamageFrame` 步骤、真实帧栈、真实防具判定、真实事件日志、
##   真实固定基数与前缀子帧）完全未经替换。本置景验证的是**契约分支行为**，
##   不代表正式牌集可自然产生该组合；生产可达性缺口见
##   `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` GAP-F4A-002 与 GAP-F4A-007。
extends RefCounted


## 用真实初始伤害帧推进到「传导子帧已压入、尚未结算」的时刻。
##
## `p_cause` 为初始伤害帧的 cause（默认 `test_attribute`；不影响子帧的
## `chain_conduction` 语义，子帧 cause 由内核统一设置）。
## 返回：`origin_frame_id`、`child_frame_ids`、`push_order_targets`（自栈底到栈顶的
## 目标席位）、`child_count`。
static func stage_chain_children(
	session: RefCounted,
	source_seat_id: int,
	origin_seat_id: int,
	amount: int,
	attribute: int,
	card_id: int = -1,
	p_cause: StringName = &"test_attribute",
	step_limit: int = 80
) -> Dictionary:
	var origin: RefCounted = session.kernel.start_damage(
		source_seat_id, origin_seat_id, amount, attribute, p_cause, card_id
	)
	var origin_frame_id := int(origin.frame_id)
	var guard := 0
	while guard < step_limit:
		guard += 1
		if not child_frames_of(session, origin_frame_id).is_empty():
			break
		if session.pending_request() != null or session.kernel.finished:
			break
		session.kernel.step_once()
	var children: Array = child_frames_of(session, origin_frame_id)
	var push_targets: Array = []
	var child_ids: Array = []
	for frame in children:
		push_targets.append(int(frame.target_seat_id()))
		child_ids.append(int(frame.frame_id))
	return {
		"origin_frame_id": origin_frame_id,
		"child_frame_ids": child_ids,
		"push_order_targets": push_targets,
		"child_count": children.size(),
	}


## 在 `stage_chain_children` 的基础上，把「应被完全防止的那个子帧」的
## `cause`／`card_id` 替换为原伤害的 cause 与一张黑色实体杀（依赖替身）。
## 返回字典在 `stage_chain_children` 的基础上追加 `cause_substituted`。
static func stage_prevented_middle(
	session: RefCounted,
	source_seat_id: int,
	origin_seat_id: int,
	amount: int,
	attribute: int,
	black_card_id: int,
	prevented_seat_id: int,
	p_cause: StringName = &"test_attribute",
	step_limit: int = 80
) -> Dictionary:
	var staged: Dictionary = stage_chain_children(
		session, source_seat_id, origin_seat_id, amount, attribute, black_card_id,
		p_cause, step_limit
	)
	var substituted := false
	for frame in child_frames_of(session, int(staged["origin_frame_id"])):
		if int(frame.target_seat_id()) != prevented_seat_id:
			continue
		frame.local["cause"] = "slash"
		frame.local["card_id"] = black_card_id
		substituted = true
	staged["cause_substituted"] = substituted
	return staged


## 指定初始伤害帧压入的传导子帧（自栈底到栈顶，即压栈顺序）。
static func child_frames_of(session: RefCounted, origin_frame_id: int) -> Array:
	var result: Array = []
	for frame in session.state.frames:
		if int(frame.local.get("chain_origin_frame_id", -2)) == origin_frame_id:
			result.append(frame)
	return result
