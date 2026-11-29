extends RefCounted

const Modes = preload("res://src/data/mode_repository.gd")
const Frame = preload("res://src/rules/skills/landlord_frame.gd")


static func owns_skills(host: RefCounted, seat: int) -> bool:
	if not Modes.is_landlord_mode(host.state.mode_id):
		return false
	var player: RefCounted = host.store.player(seat)
	return player != null and player.alive and player.identity_id == Modes.IDENTITY_LANDLORD


static func after_farmer_death(host: RefCounted, dead_seat: int) -> void:
	if not Modes.is_landlord_mode(host.state.mode_id) or host.is_lord_dead():
		return
	var victim: RefCounted = host.store.player(dead_seat)
	if victim.camp_id != Modes.CAMP_FARMER:
		return
	for seat: int in host.state.alive_seat_id_list():
		if host.store.player(seat).camp_id == Modes.CAMP_FARMER:
			push(host, seat, "farmer_death_reward")
			return


static func prepare_bahu(host: RefCounted, seat: int) -> void:
	if owns_skills(host, seat):
		# 事件原因沿用原标识，供已有存档和回放读取。
		host.zones.draw_cards(seat, 1, &"landlord_feiyang")


static func bahu_slash_bonus(host: RefCounted, seat: int) -> int:
	return 1 if owns_skills(host, seat) else 0


static func offer_feiyang(host: RefCounted, seat: int) -> void:
	if not owns_skills(host, seat):
		return
	var player: RefCounted = host.store.player(seat)
	if not host.zones.cards_in(player.judgment_zone_id).is_empty() and feiyang_cost_cards(host, player).size() >= 2:
		# 结算帧的操作标识会写入存档。
		push(host, seat, "bahu")


static func feiyang_cost_cards(host: RefCounted, player: RefCounted) -> Array:
	return host.jiantian.discard_candidates(host, host.zones.cards_in(player.hand_zone_id))


static func qiangyi_targets(host: RefCounted, seat: int) -> Array:
	if not owns_skills(host, seat):
		return []
	var used: Array = host.state.story_runtime.get("landlord_qiangyi_used", [])
	return host.state.alive_seat_id_list().filter(func(other: int) -> bool:
		return other != seat and not used.has(other) and host.hand_count(other) > 0)


static func play_actions(host: RefCounted, seat: int) -> Array:
	if qiangyi_targets(host, seat).is_empty():
		return []
	return [{"name": "qiangyi", "skill_id": "qiangyi", "skill_label": "强易 · 锁定", "card_id": -1, "targets": []}]


static func action_problem(host: RefCounted, seat: int, decision: Dictionary) -> String:
	if qiangyi_targets(host, seat).is_empty():
		return "强易没有可选角色"
	if int(decision.get("card_id", -1)) != -1 or not decision.get("card_ids", []).is_empty() or not decision.get("targets", []).is_empty():
		return "请在强易询问中选择目标"
	return ""


static func mark_qiangyi_used(host: RefCounted, target: int) -> void:
	var used: Array = host.state.story_runtime.get("landlord_qiangyi_used", [])
	used.append(target)
	host.state.story_runtime["landlord_qiangyi_used"] = used


static func push(host: RefCounted, seat: int, operation: String) -> void:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local["operation"] = operation
	host.push_frame(frame)
