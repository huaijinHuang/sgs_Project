## 「选择目标一张牌」的公共支持（过河拆桥 / 顺手牵羊）。
##
## 依据：A v1.8 3.3（过河拆桥「弃置其一张牌。手牌随机，装备区与判定区可见」；
##       顺手牵羊「获得其一张牌」）、2.13 第 23 问（四个角色区域皆空才不是合法目标）、
##       B v1.2 第 5 章（对手手牌的随机拆取使用「随机手牌」这一合法动作，由规则统一随机源选牌，
##       不得把秘密实体牌面的候选列表交给真人或 AI）、14.1（逐目标作用域）。
##
## 本类不是效果处理器本身，只被 effect_guohechaiqiao / effect_shunshouqianyang 组合使用：
## 组合而非继承，避免 GDScript 内部类跨文件继承的限制，也避免效果脚本各自实现一份候选逻辑。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")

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
func visible_candidates(target_seat_id: int) -> Array:
	if host == null or host.is_closed():
		return []
	var player: RefCounted = host.store.player(target_seat_id)
	if player == null:
		return []
	var result: Array = []
	for zone_id in [player.equipment_zone_id, player.treasure_zone_id, player.judgment_zone_id]:
		for card_id in host.zones.cards_in(zone_id):
			if card_id == host.wushuai.COURT and zone_id == player.treasure_zone_id: continue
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
	if host == null or host.is_closed():
		return false
	var visible := visible_candidates(target_seat_id)
	discarding = reason == "effect_dismantle_pick"
	if discarding and not host.jiantian.forced(host, card_id): visible = host.jiantian.discard_candidates(host, visible)
	var hand: Array = host.zones.cards_in(host.store.player(target_seat_id).hand_zone_id)
	if discarding and not host.jiantian.forced(host, card_id): hand = host.jiantian.discard_candidates(host, hand)
	var has_hand: bool = not hand.is_empty()
	if visible.is_empty() and not has_hand:
		return false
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
	new_frame.local["context"] = {
		"reason": reason,
		"target_seat_id": target_seat_id,
		"actor_seat_id": actor_seat_id,
		"card_id": card_id,
		"visible_candidates": visible,
		"hand_count": host.hand_count(target_seat_id),
		"projection_note": "手牌候选以 random_hand 合法动作表达，不暴露实体牌面（B v1.2 第 5 章）",
	}
	host.push_frame(new_frame)
	frame = new_frame
	waiting = true
	return true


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
	if frame == null:
		picked_card_ids = []
		return picked_card_ids
	var forced_discard: bool = discarding and host.jiantian.forced(host, int(frame.local.get("context", {}).get("card_id", -1)))
	var decision: Dictionary = frame.decision()
	frame = null
	waiting = false
	var option := str(decision.get("option", ""))
	if option == "random_hand":
		var hand: Array = host.zones.cards_in(
			host.store.player(target_seat_id).hand_zone_id
		)
		if discarding and not forced_discard: hand = host.jiantian.discard_candidates(host, hand)
		if hand.is_empty():
			picked_card_ids = []
			return picked_card_ids
		picked_card_ids = [host.pick_random_card(hand)]
		return picked_card_ids
	if option.begins_with("card:"):
		var chosen_value := int(option.substr(5))
		var instance: RefCounted = host.store.card(chosen_value)
		if instance == null:
			picked_card_ids = []
			return picked_card_ids
		if instance.current_zone_id != host.store.player(target_seat_id).hand_zone_id \
				and instance.current_zone_id != host.store.player(target_seat_id).equipment_zone_id \
				and instance.current_zone_id != host.store.player(target_seat_id).treasure_zone_id \
				and instance.current_zone_id != host.store.player(target_seat_id).judgment_zone_id:
			# 过期选择：牌已不在该角色的四个角色区域（无效答复不得产生副作用）。
			picked_card_ids = []
			return picked_card_ids
		picked_card_ids = [chosen_value]
		return picked_card_ids
	picked_card_ids = []
	return picked_card_ids
