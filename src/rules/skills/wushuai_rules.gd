extends RefCounted

const Frame = preload("res://src/rules/skills/wushuai_frame.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const COURT := 10011
const PALACE := 10012
const WINE_EXTRA := "yaowei_wine_extra"
const THRESHOLDS := {25: "yizhi", 40: "yaowei", 55: "zedao", 70: "anxu", 85: "longxing", 99: "jimo"}
const LABELS := {"yizhi": "异志", "yaowei": "耀威", "zedao": "择道", "anxu": "暗蓄", "longxing": "龙兴", "jimo": "赍殁", "rumeng": "如梦"}

var legacy_yizhi := false
var legacy_anxu := false
var legacy_yaowei_wine := false
var legacy_rumeng_treasures := false
var legacy_movable_palace := false


func is_fixed_treasure(card_id: int) -> bool:
	return card_id == COURT or (card_id == PALACE and not legacy_movable_palace)


static func push(host: RefCounted, operation: String, seat: int, context: Dictionary = {}) -> void:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = context.duplicate(true)
	frame.local["operation"] = operation
	host.push_frame(frame)


static func gain(host: RefCounted, seat: int, amount: int) -> void:
	if not host.fairy.has_skill(host, seat, "longming") or host.is_finished_session():
		return
	var player: RefCounted = host.store.player(seat)
	var before := int(player.hero_runtime.daoxin)
	var total := mini(99, before + amount)
	if total <= before: return
	player.hero_runtime.daoxin = total
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "longming", "amount": total - before, "total": total})
	for threshold in THRESHOLDS:
		if before < threshold and threshold <= total:
			grant(host, player, THRESHOLDS[threshold])


static func grant(host: RefCounted, player: RefCounted, skill: String) -> void:
	var r: Dictionary = player.hero_runtime
	if not r.has("skills"): r.merge({"skills": [], "bonus": []})
	if r.skills.has(skill): return
	r.skills.append(skill)
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": player.seat_id, "action": "wu_grant", "skill": LABELS[skill]})
	match skill:
		"yaowei":
			if r.get("rumeng_skill") != skill or host.wushuai.legacy_rumeng_treasures:
				_move(host, COURT, player.treasure_zone_id, &"yaowei")
		"zedao":
			player.faction_id = &"longren"
			if r.has("faction_ids"): r.faction_ids = ["longren"]
			if equipped(host, player.seat_id, COURT):
				_move(host, COURT, Zones.out_of_game(host.fairy.REMOVED), &"zedao")
				_move(host, PALACE, player.treasure_zone_id, &"zedao")
		"longxing":
			become_ambitious(player)
			for id in host.zones.cards_in(player.hand_zone_id):
				update_face(host.store.card(id), player)


static func become_ambitious(player: RefCounted) -> void:
	player.identity_id = &"ambitious"
	player.camp_id = StringName("camp_ambitious_%d" % player.seat_id)
	player.identity_reveal = Enums.IdentityReveal.PUBLIC


static func _move(host: RefCounted, id: int, zone: StringName, reason: StringName) -> void:
	var card: RefCounted = host.store.card(id)
	if card != null and card.current_zone_id != zone:
		host.zones.move_cards(host.make_move_request(card.current_zone_id, zone, [id], reason))


static func equipped(host: RefCounted, seat: int, id: int) -> bool:
	var card: RefCounted = host.store.card(id)
	return card != null and seat > 0 and card.current_zone_id == Zones.treasure(seat)


static func round_end(host: RefCounted, number: int) -> void:
	for seat in host.state.alive_seat_id_list():
		if not host.fairy.has_skill(host, seat, "longming"): continue
		var r: Dictionary = host.store.player(seat).hero_runtime
		if number > int(r.get("longming_round", 0)):
			r["longming_round"] = number
			gain(host, seat, 5)


static func after_damage(host: RefCounted, damage: RefCounted) -> void:
	if int(damage.local.get("applied_amount", 0)) <= 0: return
	var source: int = damage.source_seat_id
	var target: int = damage.target_seat_id()
	var victim: RefCounted = host.store.player(target)
	var palace := source != target and equipped(host, source, PALACE)
	gain(host, source, 5)
	gain(host, target, 5)
	if palace:
		host.fengjiuge.set_mark(host, target, "nu", int(victim.hero_runtime.get("nu", 0)) + 1)
		host.log_event(&"PHASE_ACTION", {"action": "wu_nu", "seat_id": target, "total": victim.hero_runtime.nu})
	if source != target and host.fairy.has_skill(host, source, "yaowei") \
			and int(damage.local.get("wine_boost", 0)) > 0 and int(damage.local.applied_amount) > 1 \
			and (host.hand_count(target) > 0 or not host.zones.cards_in(victim.equipment_zone_id).is_empty()):
		push(host, "yaowei", source, {"target": target})
	if host.fairy.has_skill(host, target, "yizhi"):
		push(host, "yizhi", target)


static func loot(host: RefCounted, seat: int, target: int) -> void:
	var victim: RefCounted = host.store.player(target)
	if host.fairy.prevent(host, target, seat, "skill", "yaowei"): return
	var obtained := 0
	for zone in [victim.hand_zone_id, victim.equipment_zone_id]:
		var ids: Array = host.zones.cards_in(zone)
		if ids.is_empty(): continue
		var result: RefCounted = host.zones.move_cards(host.make_move_request(zone, Zones.hand(seat), ids, &"yaowei_loot", {"seat_id": seat}))
		obtained += result.moved_card_ids.size()
	if obtained > 0: gain(host, seat, 10)


static func missed(host: RefCounted, seat: int, source: int) -> void:
	if seat != source and host.fairy.has_skill(host, seat, "anxu"):
		push(host, "anxu", seat)


static func candidates(host: RefCounted, operation: String) -> Array:
	var ids: Array = host.zones.cards_in(Zones.MAIN_DECK)
	if operation == "yizhi":
		if not host.wushuai.legacy_yizhi:
			ids.append_array(host.zones.cards_in(Zones.DISCARD_PILE))
		return ids.filter(func(id): return host.store.card(id).suit == Cards.Suit.CLUB)
	if not host.wushuai.legacy_anxu:
		ids.append_array(host.zones.cards_in(Zones.DISCARD_PILE))
	return ids.filter(func(id): return host.catalog.card_class_of(host.instance_definition_id(id)) == Cards.CardClass.TRICK)


# A converted face is scoped to the holder and the current use. The printed card never changes.
static func update_face(card: RefCounted, holder: RefCounted) -> void:
	card.view_as = &""
	if holder == null: return
	var r: Dictionary = holder.hero_runtime
	if r.get("yizhi_ids", []).has(card.instance_id):
		card.view_as = &"jiu"
	elif r.get("skills", []).has("longxing"):
		if card.suit == Cards.Suit.HEART: card.view_as = &"huogong"
		if card.suit == Cards.Suit.DIAMOND: card.view_as = &"huosha"


static func after_move(host: RefCounted, source: RefCounted, target: RefCounted, ids: Array, reason: StringName) -> void:
	if source.kind == Cards.ZoneKind.HAND:
		var r: Dictionary = host.store.player(source.owner_seat_id).hero_runtime
		for id in ids: r.get("yizhi_ids", []).erase(id)
	var holder: RefCounted = host.store.player(target.owner_seat_id) if target.kind == Cards.ZoneKind.HAND else null
	if reason == &"yizhi" and holder != null:
		if not holder.hero_runtime.has("yizhi_ids"): holder.hero_runtime["yizhi_ids"] = []
		holder.hero_runtime.yizhi_ids.append_array(ids)
	for id in ids:
		var card: RefCounted = host.store.card(id)
		if target.kind == Cards.ZoneKind.PROCESSING and source.kind == Cards.ZoneKind.HAND:
			continue
		update_face(card, holder)


static func color(host: RefCounted, id: int) -> String:
	var card: RefCounted = host.store.card(id)
	if card == null or not card.has_suit(): return ""
	return "red" if card.suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND] else "black"


static func free_slash(host: RefCounted, seat: int, id: int) -> bool:
	if not host.fairy.has_skill(host, seat, "longxing"): return false
	var previous := str(host.store.player(seat).hero_runtime.get("last_slash_color", ""))
	var current := color(host, id)
	return previous != "" and current != "" and previous != current


static func note_slash(host: RefCounted, seat: int, id: int) -> void:
	if not free_slash(host, seat, id): host.note_slash_used(seat)
	if host.fairy.has_skill(host, seat, "longming") or host.fairy.has_skill(host, seat, "longxing"):
		host.store.player(seat).hero_runtime["last_slash_color"] = color(host, id)


static func mark(host: RefCounted, seat: int, id: int) -> void:
	var story: Dictionary = host.state.story_runtime
	if not story.has("longting_marks"): story["longting_marks"] = []
	story.longting_marks.append({"turn": host.state.turn.turn_number, "seat": seat, "id": id})
	host.log_event(&"PHASE_ACTION", {"action": "wu_mark", "seat_id": seat})


static func has_mark(host: RefCounted, seat: int, id: int) -> bool:
	for entry in host.state.story_runtime.get("longting_marks", []):
		if entry.turn == host.state.turn.turn_number and entry.seat == seat and entry.id == id:
			return true
	return false


static func marked(host: RefCounted, seat: int, id: int) -> bool:
	if not has_mark(host, seat, id): return false
	host.log_event(&"PHASE_ACTION", {"action": "wu_invalid", "seat_id": seat, "card_id": id})
	return true


static func end_turn(host: RefCounted) -> void:
	var seat: int = host.state.turn.turn_seat_id
	if not host.wushuai.legacy_yaowei_wine and host.fairy.has_skill(host, seat, "yaowei"):
		var player: RefCounted = host.store.player(seat)
		player.hero_runtime.erase(WINE_EXTRA)
		player.set_flag(Enums.StateFlag.JIU_BOOST_READY, false)
	var story: Dictionary = host.state.story_runtime
	if not story.has("longting_marks"): return
	story.longting_marks = story.longting_marks.filter(func(m): return m.turn != host.state.turn.turn_number)
	if story.longting_marks.is_empty(): story.erase("longting_marks")


static func on_targets(host: RefCounted, frame: RefCounted, targets: Array, slash: bool) -> void:
	var source: int = frame.source_seat_id
	if slash and equipped(host, source, COURT):
		var reversed := targets.duplicate()
		reversed.reverse()
		for seat in reversed:
			if host.hand_count(seat) > 0:
				push(host, "longting", source, {"target": seat})
	if int(host.store.player(source).hero_runtime.get("nu", 0)) > 0:
		for seat in targets:
			if seat != source and equipped(host, seat, PALACE):
				push(host, "palace", seat, {"target": source, "use_frame": frame.frame_id})


static func on_death(host: RefCounted, dead: int) -> void:
	var player: RefCounted = host.store.player(dead)
	var skills: Array = player.hero_runtime.get("skills", [])
	if not skills.has("rumeng"): return
	var seats: Array = host.state.alive_seat_id_list().filter(func(seat): return host.store.player(seat).faction_id != &"tianting")
	if seats.is_empty(): return
	var heir: RefCounted = host.store.player(host.pick_random_card(seats))
	_move(host, PALACE, heir.treasure_zone_id, &"rumeng")
	become_ambitious(heir)
	var pool := skills.filter(func(id): return LABELS.has(id) and not heir.hero_runtime.get("skills", []).has(id))
	if pool.is_empty(): return
	var skill: String = pool[host.rng.next_int_in_range(0, pool.size() - 1)]
	heir.hero_runtime["rumeng_from"] = dead
	heir.hero_runtime["rumeng_skill"] = skill
	host.log_event(&"PHASE_ACTION", {"action": "wu_rumeng", "seat_id": dead, "target_seat_id": heir.seat_id, "skill": LABELS[skill]})
	grant(host, heir, skill)


static func has_ambitious(host: RefCounted) -> bool:
	for player in host.state.players.values():
		if player.alive and player.identity_id == &"ambitious": return true
	return false


static func victory(host: RefCounted, raw: Dictionary) -> Dictionary:
	if not has_ambitious(host): return raw
	var living: Array = host.state.alive_seat_id_list()
	if living.size() != 1: return {}
	var winner: RefCounted = host.store.player(living[0])
	if winner.hero_runtime.get("jimo_active", false): return {}
	return {"finished": true, "winning_camp": winner.camp_id, "surviving_members": living,
		"revealed_identities": raw.revealed_identities, "reason_code": 5, "reason_text": "野心家独自存活，获胜。"}


static func state_problem(host: RefCounted, player: RefCounted) -> String:
	var r: Dictionary = player.hero_runtime
	if r.has(WINE_EXTRA) and (not r[WINE_EXTRA] is int or r[WINE_EXTRA] < 1
			or not player.has_flag(Enums.StateFlag.JIU_BOOST_READY)):
		return "耀威酒增伤记录无效"
	if not r.get("nu", 0) is int or r.get("nu", 0) < 0: return "奴标记无效"
	if not r.get("skills", []) is Array: return "技能集合无效"
	if player.hero_id == &"wushuai":
		if not r.get("daoxin") is int or r.daoxin < 10 or r.daoxin > 99: return "道心值无效"
		if player.faction_id != (&"longren" if r.daoxin >= 55 else &"tianting"): return "吴帅势力无效"
		if player.alive and r.daoxin >= 40 and r.daoxin < 55 and not equipped(host, player.seat_id, COURT): return "龙庭缺失"
	elif r.has("daoxin"): return "非吴帅角色含道心"
	if r.has("rumeng_skill"):
		if not r.get("rumeng_from") is int: return "如梦来源缺失"
		var donor: RefCounted = host.store.player(r.rumeng_from)
		if donor == null or (donor.alive and not host.honglian.defer_victory(host)) or not donor.hero_runtime.get("skills", []).has("rumeng") \
				or not LABELS.has(r.rumeng_skill) or not donor.hero_runtime.skills.has(r.rumeng_skill):
			return "如梦传承无效"
	if r.get("jimo_active", false) and not r.get("skills", []).has("jimo"): return "赍殁状态无效"
	if r.has("rumeng_skill") or int(r.get("daoxin", 0)) >= 85:
		if player.identity_id != &"ambitious" or player.camp_id != StringName("camp_ambitious_%d" % player.seat_id):
			return "野心家阵营无效"
	elif player.identity_id == &"ambitious": return "野心家身份无效"
	if r.get("last_slash_color", "") not in ["", "red", "black"]: return "上一张杀的颜色无效"
	if not r.get("yizhi_ids", []) is Array: return "异志记录无效"
	for id in r.get("yizhi_ids", []):
		if not id is int or not r.get("skills", []).has("yizhi") or r.yizhi_ids.count(id) != 1 \
				or not host.zones.cards_in(player.hand_zone_id).has(id) or host.store.card(id).suit != Cards.Suit.CLUB:
			return "异志酒无效"
	return ""


static func expected_skills(player: RefCounted, skills: Array) -> Array:
	var r: Dictionary = player.hero_runtime
	if player.hero_id == &"wushuai":
		for threshold in THRESHOLDS:
			if r.daoxin >= threshold: skills.append(THRESHOLDS[threshold])
	if r.has("rumeng_skill"): skills.append(r.rumeng_skill)
	if r.get("jimo_used", false) and skills.has("jimo") and not skills.has("rumeng"):
		skills.append("rumeng")
	return skills
