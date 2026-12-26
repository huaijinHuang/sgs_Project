## 「选择目标一张牌」的公共支持（过河拆桥 / 顺手牵羊 / 寒冰剑）。
##
## 依据：A v1.8 3.3（过河拆桥「弃置其一张牌。手牌随机，装备区与判定区可见」；
##       顺手牵羊「获得其一张牌」）、2.13 第 23 问（四个角色区域皆空才不是合法目标）、
##       B v1.2 第 5 章（对手手牌的随机拆取使用「随机手牌」这一合法动作，由规则统一随机源选牌，
##       不得把秘密实体牌面的候选列表交给真人或 AI）、14.1（逐目标作用域）。
##
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")
const HANBINGJIAN_PICK := "hanbingjian_pick"

## 内核。
var _host_ref: WeakRef = null
## 与组合它的handler相同，支持对象不拥有会话内核。
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null
## 已压入的选择帧。
var frame: RefCounted = null
## 是否正在等待子帧返回。
var waiting: bool = false
## 本次选择命中的牌（升序，最多一张）。
var picked_card_ids: Array = []
var discarding: bool = false


func initialize(p_host: RefCounted) -> void:
	host = p_host
	frame = null
	waiting = false
	picked_card_ids = []


## 目标四个角色区域中「可见区域」（装备区 / 宝物区 / 判定区）的实体牌（升序）。
## 手牌不进入候选项实体列表：手牌以 `random_hand` 合法动作表达（B 第 5 章）。
static func _visible_candidates(p_host: RefCounted, player: RefCounted) -> Array:
	var result: Array = []
	for zone_id in [player.equipment_zone_id, player.treasure_zone_id, player.judgment_zone_id]:
		for card_id in p_host.zones.cards_in(zone_id):
			if zone_id == player.treasure_zone_id and p_host.wushuai.is_fixed_treasure(card_id): continue
			result.append(int(card_id))
	result.sort()
	return result


## 压入选择帧。actor_seat_id 为做选择的人（即效果使用者）。
## 返回 true 表示已压入并需等待；false 表示没有可选牌（调用方按无牌处理）。
func ask(
	actor_seat_id: int,
	target_seat_id: int,
	card_id: int,
	reason: String
) -> bool:
	discarding = reason == "effect_dismantle_pick"
	frame = push_choice(host, actor_seat_id, target_seat_id, card_id, reason)
	waiting = frame != null
	return waiting


static func push_choice(
	p_host: RefCounted,
	actor_seat_id: int,
	target_seat_id: int,
	card_id: int,
	reason: String,
	excluded_card_id: int = -1
) -> RefCounted:
	if p_host == null or p_host.is_closed():
		return null
	var player: RefCounted = p_host.store.player(target_seat_id)
	if player == null:
		return null
	var visible := _visible_candidates(p_host, player)
	var hand: Array = p_host.zones.cards_in(player.hand_zone_id)
	visible.erase(excluded_card_id)
	hand.erase(excluded_card_id)
	if reason == HANBINGJIAN_PICK or (reason == "effect_dismantle_pick" and not p_host.jiantian.forced(p_host, card_id)):
		visible = p_host.jiantian.discard_candidates(p_host, visible)
		hand = p_host.jiantian.discard_candidates(p_host, hand)
	var has_hand: bool = not hand.is_empty()
	if visible.is_empty() and not has_hand:
		return null
	var options: Array = []
	for visible_id in visible:
		options.append("card:%d" % int(visible_id))
	if has_hand:
		options.append("random_hand")
	options.sort()
	var new_frame: RefCounted = EffectChoiceFrameScript.new()
	new_frame.source_seat_id = actor_seat_id
	new_frame.local["choice_kind"] = F2Enums.ChoiceKind.CHOOSE_OPTION
	new_frame.local["seat_id"] = actor_seat_id
	new_frame.local["options"] = options
	new_frame.local["can_pass"] = false
	if excluded_card_id >= 0:
		new_frame.local["excluded_card_id"] = excluded_card_id
	new_frame.local["context"] = {
		"reason": reason,
		"target_seat_id": target_seat_id,
		"actor_seat_id": actor_seat_id,
		"card_id": card_id,
		"visible_candidates": visible,
		"hand_count": p_host.hand_count(target_seat_id),
		"projection_note": "手牌候选以 random_hand 合法动作表达，不暴露实体牌面（B v1.2 第 5 章）",
	}
	p_host.push_frame(new_frame)
	return new_frame


## 子帧是否仍在等待（调用方据此返回 WAIT）。
func still_waiting() -> bool:
	if host == null or host.is_closed():
		return false
	if frame == null:
		return false
	if host.top_frame_is(frame) and not frame.done:
		waiting = true
		return true
	return false


## 消费子帧答复，解析出实际选中的实体牌（升序，最多一张）。必须在 still_waiting() 为 false 后调用。
func consume(target_seat_id: int) -> Array:
	if host == null or host.is_closed():
		return []
	picked_card_ids = resolve_choice(host, target_seat_id, frame, discarding)
	frame = null
	waiting = false
	return picked_card_ids


static func resolve_choice(
	p_host: RefCounted, target_seat_id: int, choice_frame: RefCounted, p_discarding: bool
) -> Array:
	if choice_frame == null:
		return []
	var player: RefCounted = p_host.store.player(target_seat_id)
	if player == null:
		return []
	var context: Dictionary = choice_frame.local.get("context", {})
	var filter_discard: bool = p_discarding and (context.get("reason", "") == HANBINGJIAN_PICK
		or not p_host.jiantian.forced(p_host, int(context.get("card_id", -1))))
	var decision: Dictionary = choice_frame.decision()
	var option := str(decision.get("option", ""))
	if not choice_frame.local.get("options", []).has(option):
		return []
	if option == "random_hand":
		var hand: Array = p_host.zones.cards_in(player.hand_zone_id)
		hand.erase(int(choice_frame.local.get("excluded_card_id", -1)))
		if filter_discard: hand = p_host.jiantian.discard_candidates(p_host, hand)
		if hand.is_empty():
			return []
		return [p_host.pick_random_card(hand)]
	if option.begins_with("card:"):
		var chosen_value := int(option.substr(5))
		if not _visible_candidates(p_host, player).has(chosen_value):
			return []
		if filter_discard and not p_host.jiantian.discardable(p_host, chosen_value):
			return []
		return [chosen_value]
	return []
