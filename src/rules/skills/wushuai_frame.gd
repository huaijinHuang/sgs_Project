extends "res://src/rules/settlement/resolution_frame.gd"

const ACTIONS := {"yizhi": "发动异志", "yaowei": "获得全部手牌和装备", "anxu": "发动暗蓄", "palace": "移除一个奴令此牌失效", "jimo": "发动赍殁"}


func _setup() -> void:
	kind = F2Enums.FrameKind.EFFECT_CHOICE


func kind_token() -> String:
	return "WUSHUAI"


func state_problem() -> String:
	var op := str(local.get("operation", ""))
	if not ACTIONS.has(op) and op != "longting": return "吴帅技能帧操作无效"
	if host.store.player(source_seat_id) == null or not local.get("decision", {}) is Dictionary: return "吴帅技能帧来源或选择无效"
	if op in ["longting", "palace", "yaowei"]:
		if not local.get("target") is int or host.store.player(local.target) == null: return "吴帅技能帧目标无效"
	if op == "palace" and (not local.get("use_frame") is int or host.stack.find(local.use_frame) == null): return "龙宫待取消的牌不存在"
	if op == "jimo" and not local.get("killer") is int: return "赍殁来源无效"
	if step_cursor == 0: return ""
	if step_cursor != 1 or op != "jimo" or not local.get("saved_turn") is Dictionary: return "赍殁回合记录缺失"
	for key in host.state.turn.to_dict():
		if not local.saved_turn.get(key) is int: return "赍殁回合记录无效"
	if not local.get("wine") is Dictionary or not local.get("wine_flags") is Array: return "赍殁酒记录缺失"
	for row in local.wine_flags:
		if not row is Array or row.size() not in [3, 4] or not row[0] is int or host.store.player(row[0]) == null or not row[1] is bool or not row[2] is bool: return "赍殁酒记录无效"
		if row.size() == 4 and (not row[2] or not row[3] is int or row[3] < 1): return "赍殁酒增伤记录无效"
	if local.has("mingge") and (not local.mingge is Array or local.mingge.size() != 2): return "赍殁命歌记录无效"
	return ""


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if step_cursor == 1: return _return_from_turn()
	var player: RefCounted = host.store.player(source_seat_id)
	if not player.alive or host.is_finished_session(): return _finish()
	var rules: RefCounted = host.wushuai
	var op := str(local.operation)
	if op == "jimo" and player.health > 0: return _finish()
	var target := int(local.get("target", -1))
	var options := []
	var ids := []
	if op == "longting":
		if not rules.legacy_rumeng_treasures and not rules.equipped(host, source_seat_id, rules.COURT):
			return _finish()
		ids = host.zones.cards_in(host.store.player(target).hand_zone_id)
		for index in ids.size(): options.append("手牌 %d" % (index + 1))
	else:
		if op in ["yizhi", "anxu"]:
			ids = rules.candidates(host, op)
			if ids.is_empty(): return _finish()
		options.append(ACTIONS[op])
	if options.is_empty(): return _finish()
	if not local.has("decision"):
		var request: RefCounted = host.make_choice_for_frame(self)
		request.kind = F2Enums.ChoiceKind.CHOOSE_OPTION
		request.seat_id = source_seat_id
		request.can_pass = true
		request.options = options + ["pass"]
		request.context = {"reason": "wu_" + op, "target_seat_id": target}
		host.publish_request(self, request)
		return StepResultScript.make_input(request)
	var choice := str(local.decision.get("option", "pass"))
	if not options.has(choice): return _finish()
	match op:
		"longting":
			rules.mark(host, target, ids[options.find(choice)])
		"palace":
			var use: RefCounted = host.stack.find(local.use_frame)
			var r: Dictionary = host.store.player(target).hero_runtime
			if use != null and int(r.get("nu", 0)) > 0:
				r.nu -= 1
				use.local["wu_invalid"] = true
				host.state.revision += 1
				host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "wu_palace", "target_seat_id": target})
		"yizhi", "anxu":
			var id: int = ids[0] if op == "anxu" and rules.legacy_anxu else host.pick_random_card(ids)
			var source: StringName = host.store.card(id).current_zone_id
			var move: RefCounted = host.zones.move_cards(host.make_move_request(source, player.hand_zone_id, [id], StringName(op), {"seat_id": source_seat_id}))
			if not move.ok: return StepResultScript.make_error(move.error_code, move.message)
		"yaowei":
			rules.loot(host, source_seat_id, target)
		"jimo":
			return _extra_turn(player)
	if rules.LABELS.has(op):
		host.log_event(&"PHASE_ACTION", {"action": "wu_used", "seat_id": source_seat_id, "skill": rules.LABELS[op]})
	return _finish()


func _extra_turn(player: RefCounted) -> RefCounted:
	host.wushuai.grant(host, player, "rumeng")
	player.hero_runtime["jimo_active"] = true
	player.hero_runtime["jimo_used"] = true
	local["saved_turn"] = host.state.turn.to_dict()
	local["wine"] = host.state.jiu_boost_used.duplicate()
	local["wine_flags"] = []
	for other in host.state.players.values():
		var flags := [other.seat_id, other.has_flag(F2Enums.StateFlag.JIU_BOOST_USED), other.has_flag(F2Enums.StateFlag.JIU_BOOST_READY)]
		if other.hero_runtime.has(host.wushuai.WINE_EXTRA):
			flags.append(other.hero_runtime[host.wushuai.WINE_EXTRA])
		local.wine_flags.append(flags)
	host.reset_jiu_boost_for_turn()
	var story: Dictionary = host.state.story_runtime
	if story.has("mingge_gain_turn"):
		local["mingge"] = [story.mingge_gain_turn, story.mingge_hand_gained]
	step_cursor = 1
	var turn: RefCounted = host.start_turn(source_seat_id)
	# Extra turns neither advance the round nor schedule an ordinary next turn.
	turn.local["honglian_extra"] = true
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "wu_jimo"})
	return StepResultScript.make_ok()


func _return_from_turn() -> RefCounted:
	var story: Dictionary = host.state.story_runtime
	story["honglian_turn_serial"] = maxi(host.state.turn.turn_number, int(story.get("honglian_turn_serial", 0)))
	for key in host.state.turn.to_dict(): host.state.turn.set(key, int(local.saved_turn[key]))
	host.state.jiu_boost_used = local.wine
	for flags in local.wine_flags:
		var other: RefCounted = host.store.player(flags[0])
		if other.alive:
			other.set_flag(F2Enums.StateFlag.JIU_BOOST_USED, flags[1])
			other.set_flag(F2Enums.StateFlag.JIU_BOOST_READY, flags[2])
			other.hero_runtime.erase(host.wushuai.WINE_EXTRA)
			if flags.size() == 4:
				other.hero_runtime[host.wushuai.WINE_EXTRA] = flags[3]
	if local.has("mingge"):
		story.mingge_gain_turn = local.mingge[0]
		story.mingge_hand_gained = local.mingge[1]
	var player: RefCounted = host.store.player(source_seat_id)
	player.hero_runtime.erase("jimo_active")
	if player.alive:
		host.start_death(source_seat_id, int(local.killer), &"jimo")
	return _finish()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	local.erase("decision")


func _finish() -> RefCounted:
	done = true
	return StepResultScript.make_ok()
