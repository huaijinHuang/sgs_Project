## 出牌阶段帧（PlayFrame）—— 出牌阶段的交互循环。
##
## 依据：A v1.6 2.5 第 4 条（出牌阶段：可以使用基本牌、使用锦囊牌、使用装备牌、发动主动技；
##       出牌阶段的动作可以任意顺序、任意次数进行，直到玩家宣布结束阶段）、
##       2.6（使用牌的标准流程）、2.13 第 3 问（杀每回合默认 1 张）、
##       B v1.0 第 6 章（需要玩家选择时保存 ChoiceRequest 并返回 NEED_INPUT）。
##
## 步骤：
##   step 0：出牌阶段开始
##   step 1：生成合法动作候选并发布 CHOOSE_ACTION 请求
##   step 2：消费答复（使用某张牌 → 压入牌使用帧；或结束出牌阶段）
##   完成后回到回合帧的下一阶段
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const RecastFrameScript = preload("res://src/rules/settlement/recast_frame.gd")
const VisionFrameScript = preload("res://src/rules/settlement/vision_frame.gd")

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.PHASE
var parent_frame_id: int = -1
var step_cursor: int = 0
var source_seat_id: int = -1
var target_seat_ids: Array = []
var target_cursor: int = 0
var processing_card_ids: Array = []
var local: Dictionary = {}
var processed_tokens: Dictionary = {}
var done: bool = false
var result_code: StringName = &""
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


func initialize(p_host: RefCounted) -> void:
	host = p_host


func kind_token() -> String:
	return F2Enums.frame_kind_token(F2Enums.FrameKind.PHASE)


## 持久化用的稳定帧类型字符串（F4-A）：出牌阶段帧与通用阶段帧都以 PHASE 记录日志，
## 但重建时必须区分，因此快照保存 PLAY，避免把出牌阶段帧恢复成通用阶段帧。
func frame_type() -> String:
	return "PLAY"


func step_name() -> String:
	match step_cursor:
		0:
			return "PLAY_START"
		1:
			return "PLAY_ASK_ACTION"
		2:
			return "PLAY_RESOLVE_ACTION"
		3:
			return "PLAY_END"
		_:
			return "PLAY_DONE"


## 出牌阶段所属席位。
func play_seat_id() -> int:
	return int(local.get("seat_id", host.state.turn.turn_seat_id))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		0:
			host.log_event(EventJournalScript.EVENT_PHASE_STARTED, {
				"seat_id": play_seat_id(),
				"phase_index": int(local.get("phase_index", F2Enums.Phase.PLAY)),
				"phase": F2Enums.Phase.PLAY,
			})
			step_cursor = 1
			host.qinbaisheng.play_start(host, play_seat_id())
			return StepResultScript.make_ok()
		1:
			return _step_ask_action()
		2:
			# 由 _apply_decision 决定后续游标：使用牌回到「重新询问」，结束出牌阶段进入收尾。
			return _apply_decision()
		3:
			if not local.get("honglian_islands_done", false):
				local["honglian_islands_done"] = true
				if host.fairy.has_skill(host, play_seat_id(), "shilian") and int(host.state.story_runtime.get("round", 0)) < 10:
					host.honglian.push(host, "islands", play_seat_id())
					return StepResultScript.make_ok()
			if not local.get("weilaishen_checked", false) and host.fengjiuge.future_cost(host, play_seat_id()).size() >= 9:
				local["weilaishen_checked"] = true
				host.fengjiuge.push(host, "weilaishen", play_seat_id())
				return StepResultScript.make_ok()
			var player: RefCounted = host.store.player(play_seat_id())
			if player != null and player.hero_runtime.has("hunya_remaining"): player.hero_runtime.hunya_remaining = 0
			host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
				"seat_id": play_seat_id(),
				"phase_index": int(local.get("phase_index", F2Enums.Phase.PLAY)),
				"phase": F2Enums.Phase.PLAY,
			})
			done = true
			result_code = &"play_finished"
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 生成并发布 CHOOSE_ACTION 请求（候选每次重新生成，因为使用杀会改变次数限制）。
func _step_ask_action() -> RefCounted:
	var seat_id := play_seat_id()
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not player.alive:
		step_cursor = 3
		return StepResultScript.make_ok()
	var actions: Array = host.action_validator().play_phase_actions(seat_id)
	actions.append_array(host.fairy.play_actions(host, seat_id))
	actions.append_array(host.longgong.play_actions(host, seat_id))
	actions.append_array(host.qinbaisheng.play_actions(host, seat_id))
	actions.append_array(host.wuyong.play_actions(host, seat_id))
	actions.append_array(host.qihai.play_actions(host, seat_id))
	actions.append_array(host.honglian.play_actions(host, seat_id))
	actions.append_array(host.landlord.play_actions(host, seat_id))
	actions.append_array(host.fengjiuge.play_actions(host, seat_id))
	var request: RefCounted = host.stack.top()
	var choice: RefCounted = host.make_choice_for_frame(request)
	choice.kind = F2Enums.ChoiceKind.CHOOSE_ACTION
	choice.seat_id = seat_id
	choice.actions = actions
	choice.card_candidates = _card_candidates_of(actions)
	choice.target_candidates = _target_candidates_of(actions)
	choice.min_targets = 0
	# 目标上限按候选动作里最大的目标数给出（A 3.3：铁索连环可选择一至两名角色）。
	choice.max_targets = maxi(1, _max_targets_of(actions))
	choice.can_pass = true
	choice.context = {
		"phase": "PLAY",
		"slash_used_this_turn": host.slash_used_this_turn(),
		"slash_limit": host.action_validator().slash_limit_per_turn(seat_id),
	}
	host.publish_request(self, choice)
	local["reask_required"] = false
	local["actions_snapshot"] = actions
	step_cursor = 2
	return StepResultScript.make_input(choice)


## 消费 CHOOSE_ACTION 答复；返回本步骤结果，并由本方法设置后续游标。
func _apply_decision() -> RefCounted:
	# 询问可能已被插入结算越过（见 on_request_overtaken）：重新发布候选，游标保持在「消费答复」。
	if needs_reask():
		return _step_ask_action()
	var decision: Dictionary = local.get("decision", {})
	var action_name := str(decision.get("action_kind", ""))
	if action_name == "" and bool(decision.get("pass", false)):
		action_name = "pass"
	if action_name == "pass":
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": play_seat_id(),
			"action": "end_play_phase",
		})
		step_cursor = 3
		return StepResultScript.make_ok()
	if action_name.begins_with("xianling_"):
		host.fairy.push(host, "xianling", play_seat_id(), [play_seat_id()], {"cost": int(action_name.trim_prefix("xianling_"))})
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "quanjian":
		host.qinbaisheng.push(host, "quanjian", play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name in ["huiwu", "zhouli", "guangyin"]:
		host.honglian.push(host, action_name, play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name in ["qihai", "huang", "jueji"]:
		host.qihai.push(host, action_name, play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name in ["tiewan", "songyoufeng", "wuxianfeng"]:
		host.wuyong.push(host, action_name, play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "longzu":
		host.longgong.push(host, "longzu", play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "mingge":
		host.fengjiuge.push(host, "mingge", play_seat_id())
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "qiangyi":
		host.landlord.push(host, play_seat_id(), "qiangyi")
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "use_vision_slash":
		# 已随目标提交的材料可直接进入杀的结算。
		var vision_targets: Array = decision.get("targets", [])
		var vision_frame: RefCounted = VisionFrameScript.new()
		vision_frame.source_seat_id = play_seat_id()
		vision_frame.target_seat_ids = Array(vision_targets)
		vision_frame.local["targets"] = Array(vision_targets)
		if decision.get("option") == F2Enums.VISION_SLASH_CONFIRM_CARDS:
			vision_frame.local["decision"] = {"card_ids": Array(decision["card_ids"])}
		host.push_frame(vision_frame)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": vision_frame.frame_id,
			"frame_kind": vision_frame.kind_token(),
			"targets": Array(vision_targets),
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = 1
		return StepResultScript.make_ok()
	if action_name == "recast":
		# 重铸（A 2.11 / 3.3）：弃置此牌并摸一张牌，不产生任何效果结算，也没有无懈窗口。
		var recast_card_id := int(decision.get("card_id", -1))
		var recast_frame: RefCounted = RecastFrameScript.new()
		recast_frame.source_seat_id = play_seat_id()
		recast_frame.local["card_id"] = recast_card_id
		host.push_frame(recast_frame)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": recast_frame.frame_id,
			"frame_kind": recast_frame.kind_token(),
			"card_id": recast_card_id,
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = 1
		return StepResultScript.make_ok()
	var card_id := int(decision.get("card_id", -1))
	var targets: Array = decision.get("targets", [])
	# 借刀杀人（A 3.3 / B 14.5）：辅助杀目标参数随动作声明。候选动作快照保存在
	# local["actions_snapshot"]（每次重新发布询问时刷新），据此取回该动作的辅助参数。
	var forced_slash_target := -1
	for action in local.get("actions_snapshot", []):
		if str(action.get("name", "")) != "use_card":
			continue
		if int(action.get("card_id", -1)) != card_id:
			continue
		if str(Array(action.get("targets", []))) != str(targets):
			continue
		if decision.has("forced_slash_target_seat_id") and int(action.get("forced_slash_target_seat_id", -1)) != int(decision["forced_slash_target_seat_id"]):
			continue
		forced_slash_target = int(action.get("forced_slash_target_seat_id", -1))
		break
	var extra := {}
	if forced_slash_target >= 0:
		extra["forced_slash_target_seat_id"] = forced_slash_target
	var card_frame: RefCounted = host.new_card_use_frame(play_seat_id(), targets, card_id, extra)
	host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"frame_id": card_frame.frame_id,
		"frame_kind": card_frame.kind_token(),
		"card_id": card_id,
		"targets": Array(targets),
		"depth_after": host.stack.resolution_depth(),
	})
	# 使用牌后回到「重新生成候选」：候选每次重新生成（使用杀会改变次数限制）。
	step_cursor = 1
	return StepResultScript.make_ok()


## 接收答复（由内核调用）。
func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


## 出牌询问被结算越过（例如回合内插入的濒死结算）：标记需要重新发布候选，
## 由「消费答复」步骤在不改变游标的前提下重新询问（保持父帧步骤与游标不变，B 第 6 章第 3 条）。
func on_request_overtaken() -> void:
	local.erase("decision")
	local["reask_required"] = true


## 是否应重新发布当前询问（越过标记未消费）。
func needs_reask() -> bool:
	return bool(local.get("reask_required", false))


func _card_candidates_of(actions: Array) -> Array:
	var result: Array = []
	for action in actions:
		if str(action.get("name", "")) in ["use_card", "recast"]:
			var card_id := int(action.get("card_id", -1))
			if card_id >= 0 and not result.has(card_id):
				result.append(card_id)
	result.sort()
	return result


func _target_candidates_of(actions: Array) -> Array:
	var result: Array = []
	for action in actions:
		if str(action.get("name", "")) not in ["use_card", "use_vision_slash"]:
			continue
		var targets: Variant = action.get("targets", [])
		if targets is Array:
			for target in targets:
				if not result.has(int(target)):
					result.append(int(target))
	result.sort()
	return result


## 候选动作里最大的目标数（用于 CHOOSE_ACTION 请求的 max_targets）。
## 消费数据化 target_rule 的 count_max（A 3.3：铁索连环可选择一至两名角色）；
## 为 0 时退化为 1（装备牌 / self 目标仍算一个目标）。
func _max_targets_of(actions: Array) -> int:
	var maximum := 1
	var validator: RefCounted = host.action_validator()
	for action in actions:
		if str(action.get("name", "")) != "use_card":
			continue
		var card_id := int(action.get("card_id", -1))
		maximum = maxi(maximum, validator.max_targets_for_card(play_seat_id(), card_id))
	return maximum


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"seat_id": play_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"slash_used_this_turn": host.slash_used_this_turn(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
