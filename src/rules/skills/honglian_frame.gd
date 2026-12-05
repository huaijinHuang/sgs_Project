extends RefCounted
const Enums = preload("res://src/data/f2_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Result = preload("res://src/rules/settlement/step_result.gd")
const Judgment = preload("res://src/rules/settlement/judgment_frame.gd")
var frame_id: int = -1
var kind: int = Enums.FrameKind.EFFECT_CHOICE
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
var _host_ref: WeakRef
var host: RefCounted:
	get: return _host_ref.get_ref() if _host_ref != null else null
	set(value): _host_ref = weakref(value) if value != null else null

func initialize(value: RefCounted) -> void:
	host = value

func kind_token() -> String:
	return "HONGLIAN"

func step_name() -> String:
	return "HONGLIAN_%s_%d" % [local.get("operation", ""), step_cursor]

func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed(): return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	local["decision"] = decision.duplicate(true)
	return Result.make_ok()

func on_request_overtaken() -> void:
	local.erase("decision")

func cursor_state() -> Dictionary:
	return {"frame_id": frame_id, "kind": kind_token(), "step_cursor": step_cursor, "local": local.duplicate(true), "done": done}

func state_problem() -> String:
	var limits := {"mingjia": 0, "mingjie": 1, "chunqiu": 0, "shilian": 2, "islands": 0, "huiwu": 1, "zhouli": 2, "guangyin": 4}
	var operation := str(local.get("operation", ""))
	if not limits.has(operation) or step_cursor < 0 or step_cursor > int(limits[operation]): return "红莲技能帧步骤无效"
	var player: RefCounted = host.store.player(source_seat_id)
	var skill := "shilian" if operation == "islands" else operation
	if player == null or not player.hero_runtime.get("skills", []).has(skill): return "红莲技能帧来源无效"
	for seat in target_seat_ids:
		if not seat is int or host.store.player(int(seat)) == null: return "红莲技能帧目标无效"
	if operation == "shilian" and step_cursor > 0 and (not local.get("hearts") is int or int(local.hearts) not in range(4)): return "石莲红色牌计数无效"
	if operation == "guangyin" and step_cursor >= 3:
		if target_seat_ids.size() != 1 or not local.get("temporary") is bool or not local.get("saved_turn") is Dictionary or not local.get("saved_guangyin_used") is Array: return "光阴额外回合上下文缺失"
		for key in ["turn_seat_id", "turn_number", "phase", "phase_index", "slash_used_this_turn"]:
			if not local.saved_turn.get(key) is int: return "光阴回合恢复记录无效"
		if int(local.saved_turn.turn_seat_id) != source_seat_id or not local.get("saved_guangyin_turn") is int: return "光阴返回角色无效"
	return ""

func _finish() -> RefCounted:
	done = true
	result_code = &"honglian_finished"
	return Result.make_ok()

func _answer() -> Dictionary:
	var answer: Dictionary = local.get("decision", {})
	local.erase("decision")
	return answer

func _ask(reason: String, options: Array = [], targets: Array = [], cards: Array = [], minimum: int = 1, maximum: int = 1, can_pass: bool = true, private_cards: bool = false) -> RefCounted:
	var request: RefCounted = host.make_choice_for_frame(self)
	request.seat_id = source_seat_id
	request.can_pass = can_pass
	request.context = {"reason": "honglian_" + reason}
	if not options.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_OPTION
		request.options = options
	elif not targets.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_TARGETS
		request.target_candidates = targets
		request.min_targets = 1
		request.max_targets = 1
	else:
		request.kind = Enums.ChoiceKind.CHOOSE_CARDS
		request.card_candidates = cards
		request.min_count = minimum
		request.max_count = maximum
		if private_cards:
			request.context["private_faces"] = []
			for id in cards:
				var card: RefCounted = host.store.card(int(id))
				request.context.private_faces.append({"card_id": id, "definition_id": String(card.definition_id), "suit": card.suit, "rank": card.rank})
	host.publish_request(self, request)
	return Result.make_input(request)

func step() -> RefCounted:
	if host == null or host.is_closed(): return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if host.is_finished_session() or host.is_lord_dead(): return _finish()
	var operation := str(local.get("operation", ""))
	var player: RefCounted = host.store.player(source_seat_id)
	if not player.alive and not (operation == "guangyin" and step_cursor >= 3): return _finish()
	match operation:
		"mingjia": return _mingjia()
		"mingjie":
			if step_cursor > 0: return _finish()
			step_cursor = 1
			var roll: int = host.rng.next_int_in_range(0, 99)
			var weights: Array = player.hero_runtime.mingjie_weights
			var amount := 1 if roll < int(weights[0]) else 2 if roll < int(weights[0]) + int(weights[1]) else 3
			host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_mingjie", "amount": amount, "weights": weights.duplicate()})
			host.start_damage(source_seat_id, source_seat_id, amount, Cards.DamageAttribute.THUNDER, &"honglian_mingjie", -1)
			return Result.make_ok()
		"chunqiu": return _chunqiu()
		"shilian": return _shilian()
		"islands": return _islands()
		"huiwu": return _huiwu()
		"zhouli": return _zhouli()
		"guangyin": return _guangyin()
	return Result.make_error(&"UNKNOWN_HONGLIAN_OPERATION", "未知红莲技能结算")

func _mingjia() -> RefCounted:
	var runtime: Dictionary = host.store.player(source_seat_id).hero_runtime
	if runtime.mingjia_done: return _finish()
	var targets: Array = host.state.alive_seat_id_list().filter(func(seat): return int(seat) != source_seat_id and host.honglian.same_camp(host, source_seat_id, int(seat)))
	if not targets.is_empty():
		if not local.has("decision"): return _ask("mingjia", [], targets, [], 1, 1, false)
		target_seat_ids = _answer().get("targets", []).duplicate()
	runtime.mingjia_done = true
	# The owner's permanent chain applies even when no other ally exists.
	for seat in [source_seat_id] + target_seat_ids:
		if not host.store.player(int(seat)).hero_runtime.has("bonus"): host.store.player(int(seat)).hero_runtime["bonus"] = []
		host.store.player(int(seat)).hero_runtime["mingjia_locked"] = true
		host.set_chained(int(seat), true)
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_mingjia", "targets": target_seat_ids.duplicate()})
	return _finish()

func _chunqiu() -> RefCounted:
	var player: RefCounted = host.store.player(source_seat_id)
	if player.health > 0 or int(player.hero_runtime.fortune) <= 0: return _finish()
	if not local.has("decision"): return _ask("chunqiu", ["气运-1，恢复并摸牌", "pass"])
	if _answer().get("option", "pass") == "pass": return _finish()
	host.fengjiuge.set_mark(host, source_seat_id, "fortune", int(player.hero_runtime.fortune) - 1)
	var restored := clampi(int(player.hero_runtime.before_dying_hp), 1, player.max_health)
	host.heal(source_seat_id, restored - player.health)
	host.boqing.draw(host, source_seat_id, int(player.hero_runtime.fortune), &"honglian_chunqiu")
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_chunqiu", "health": player.health, "fortune": player.hero_runtime.fortune})
	return _finish()

func _shilian() -> RefCounted:
	if step_cursor == 0:
		if not local.has("decision"): return _ask("shilian", ["开始石莲判定", "pass"])
		if _answer().get("option", "pass") == "pass": return _finish()
		local["hearts"] = 0
		step_cursor = 1
	if step_cursor == 1:
		var judgment := Judgment.new()
		judgment.target_seat_ids = [source_seat_id]
		judgment.local = {"judged_seat_id": source_seat_id, "reason": "honglian_shilian", "longgong_result_parent": frame_id, "honglian_gain": true}
		host.push_frame(judgment)
		step_cursor = 2
		return Result.make_ok()
	var judged: Dictionary = local.get("judgment_result", {})
	if judged.get("status", "") != "RESULT": return _finish()
	# Keep the persisted counter key; both red suits count toward the third red.
	if int(judged.get("suit", -1)) in [Cards.Suit.HEART, Cards.Suit.DIAMOND]: local.hearts += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_shilian_judged", "hearts": int(local.hearts), "card_id": int(judged.final_card_id)})
	if int(local.hearts) >= 3: return _finish()
	local.erase("judgment_result")
	step_cursor = 1
	return Result.make_ok()

func _islands() -> RefCounted:
	var cards: Array = host.honglian.red_hand(host, source_seat_id)
	if cards.is_empty(): return _finish()
	if not local.has("decision"): return _ask("islands", [], [], cards, 1, cards.size())
	var ids: Array = _answer().get("card_ids", [])
	if not ids.is_empty():
		var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(Zones.hand(source_seat_id), host.honglian.island_zone(source_seat_id), ids, &"honglian_islands", {"seat_id": source_seat_id}))
		if not move.ok: return Result.make_error(move.error_code, move.message)
	return _finish()

func _huiwu() -> RefCounted:
	var player: RefCounted = host.store.player(source_seat_id)
	var record: Dictionary = player.hero_runtime.huiwu_record
	if step_cursor == 0:
		var options: Array = ["记录当前状态", "pass"]
		if not record.is_empty(): options.insert(1, "恢复上次记录")
		if not local.has("decision"): return _ask("huiwu", options)
		var selected := str(_answer().get("option", "pass"))
		if selected == "pass": return _finish()
		if selected == "记录当前状态":
			player.hero_runtime.huiwu_record = {"hand": host.hand_count(source_seat_id), "health": player.health}
			host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_huiwu_record", "hand_count": host.hand_count(source_seat_id), "health": player.health})
			return _finish()
		step_cursor = 1
	var excess: int = host.hand_count(source_seat_id) - int(record.hand)
	if excess > 0:
		var candidates: Array = host.jiantian.discard_candidates(host, host.zones.cards_in(Zones.hand(source_seat_id)))
		excess = mini(excess, candidates.size())
		if excess > 0:
			if not local.has("decision"): return _ask("huiwu_discard", [], [], candidates, excess, excess, false)
			host.zones.move_cards(host.make_move_request(Zones.hand(source_seat_id), Zones.DISCARD_PILE, _answer().get("card_ids", []), &"honglian_huiwu", {"seat_id": source_seat_id}))
	elif excess < 0: host.boqing.draw(host, source_seat_id, -excess, &"honglian_huiwu")
	player.health = mini(player.max_health, int(record.health))
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_huiwu_restored", "hand_count": host.hand_count(source_seat_id), "health": player.health})
	return _finish()

func _zhouli() -> RefCounted:
	if step_cursor == 0:
		var ids: Array = host.zones.cards_in(host.honglian.island_zone(source_seat_id))
		if ids.is_empty(): return _finish()
		if not local.has("decision"): return _ask("zhouli_islands", [], [], ids, 1, ids.size(), true, true)
		var chosen: Array = _answer().get("card_ids", [])
		if chosen.is_empty(): return _finish()
		var moved: RefCounted = host.zones.move_cards(host.make_move_request(host.honglian.island_zone(source_seat_id), Zones.DISCARD_PILE, chosen, &"honglian_zhouli", {"seat_id": source_seat_id}))
		if not moved.ok: return Result.make_error(moved.error_code, moved.message)
		host.boqing.draw(host, source_seat_id, 2 * moved.moved_card_ids.size(), &"honglian_zhouli")
		step_cursor = 1
	if step_cursor == 1:
		if not local.has("decision"): return _ask("zhouli_target", [], host.state.alive_seat_id_list())
		target_seat_ids = _answer().get("targets", []).duplicate()
		if target_seat_ids.is_empty(): return _finish()
		step_cursor = 2
	var definitions: Array = []
	for definition in host.catalog.definitions.values(): definitions.append(String(definition.definition_id))
	definitions.sort()
	if not local.has("decision"): return _ask("zhouli_name", definitions, [], [], 1, 1, false)
	var name := str(_answer().get("option", ""))
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "target_seat_id": int(target_seat_ids[0]), "action": "honglian_zhouli", "definition_id": name})
	for seat in host.state.alive_seat_id_list():
		if not host.honglian.same_camp(host, int(target_seat_ids[0]), seat) or host.fairy.prevent(host, seat, source_seat_id, "skill", "zhouli"): continue
		var player: RefCounted = host.store.player(seat)
		var ids: Array = host.jiantian.discard_candidates(host, host.zones.cards_in(Zones.hand(seat))).filter(func(id): return host.instance_definition_id(int(id)) == StringName(name))
		if not player.hero_runtime.has("zhouli_pending"): player.hero_runtime["zhouli_pending"] = []
		if not player.hero_runtime.has("bonus"): player.hero_runtime["bonus"] = []
		if not player.hero_runtime.zhouli_pending.has(name): player.hero_runtime.zhouli_pending.append(name)
		if not ids.is_empty(): host.zones.move_cards(host.make_move_request(Zones.hand(seat), Zones.DISCARD_PILE, ids, &"honglian_zhouli_clear", {"seat_id": seat}))
	return _finish()

func _guangyin() -> RefCounted:
	var runtime: Dictionary = host.store.player(source_seat_id).hero_runtime
	if step_cursor == 0:
		if int(runtime.guangyin_turn) != host.state.turn.turn_number:
			runtime.guangyin_turn = host.state.turn.turn_number
			runtime.guangyin_used = []
		var options: Array = ["pass"]
		if not runtime.guangyin_used.has("earlier") and not host.honglian.light_targets(host, source_seat_id, true).is_empty(): options.push_front("前有古人")
		if not runtime.guangyin_used.has("later") and not host.honglian.light_targets(host, source_seat_id, false).is_empty(): options.push_front("后有来者")
		if not local.has("decision"): return _ask("guangyin", options)
		var option := str(_answer().get("option", "pass"))
		if option == "pass": return _finish()
		local["temporary"] = option == "前有古人"
		step_cursor = 1
	if step_cursor == 1:
		if not local.has("decision"): return _ask("guangyin_target", [], host.honglian.light_targets(host, source_seat_id, bool(local.temporary)))
		target_seat_ids = _answer().get("targets", []).duplicate()
		if target_seat_ids.is_empty(): return _finish()
		runtime.guangyin_used.append("earlier" if local.temporary else "later")
		var target: RefCounted = host.store.player(int(target_seat_ids[0]))
		if local.temporary:
			target.alive = true
			target.dying = false
			target.health = target.max_health
			target.set_flag(Enums.StateFlag.DEAD, false)
			target.set_flag(Enums.StateFlag.DYING, false)
			if target.hero_runtime.get("mingjia_locked", false): host.set_chained(target.seat_id, true)
		local["saved_turn"] = host.state.turn.to_dict()
		if host.state.story_runtime.has("mingge_gain_turn"):
			local["saved_mingge_gain"] = [host.state.story_runtime.mingge_gain_turn, host.state.story_runtime.mingge_hand_gained]
		# Save every turn-scoped Guangyin counter across nested extra turns.
		local["saved_guangyin_turn"] = runtime.guangyin_turn
		local["saved_guangyin_used"] = runtime.guangyin_used.duplicate()
		step_cursor = 3
		var turn: RefCounted = host.start_turn(target.seat_id)
		turn.local["honglian_extra"] = true
		host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "honglian_guangyin", "target_seat_id": target.seat_id, "temporary": bool(local.temporary)})
		return Result.make_ok()
	if step_cursor == 3:
		var target: RefCounted = host.store.player(int(target_seat_ids[0]))
		step_cursor = 4
		if local.temporary and target.alive:
			host.start_death(target.seat_id, -1, &"honglian_guangyin")
			return Result.make_ok()
		if local.temporary: host.evaluate_victory(target.seat_id)
	host.state.story_runtime["honglian_turn_serial"] = maxi(int(host.state.turn.turn_number), int(host.state.story_runtime.get("honglian_turn_serial", 0)))
	for key in local.saved_turn: host.state.turn.set(key, int(local.saved_turn[key]))
	if local.has("saved_mingge_gain"):
		host.state.story_runtime["mingge_gain_turn"] = local.saved_mingge_gain[0]
		host.state.story_runtime["mingge_hand_gained"] = local.saved_mingge_gain[1]
	runtime.guangyin_turn = int(local.saved_guangyin_turn)
	runtime.guangyin_used = local.saved_guangyin_used.duplicate()
	return _finish()
