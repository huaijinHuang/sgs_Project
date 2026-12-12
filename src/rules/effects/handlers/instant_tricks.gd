## 卡牌效果处理器（普通锦囊 13 种）—— A v1.8 3.3 全部普通锦囊。
##
## 依据：A v1.8 3.3（无懈可击 / 过河拆桥 / 铁索连环 / 顺手牵羊 / 无中生有 / 决斗 /
##       南蛮入侵 / 火攻 / 借刀杀人 / 五谷丰登 / 万箭齐发 / 桃园结义）、
##       2.6（逐目标：先无懈后目标响应再牌效）、2.11（横置与铁索传导）、2.13 第 23～25 问、
##       B v1.2 14.1（逐目标无懈与效果作用域）、14.5（借刀杀人单一命令）、P-007 v1.1 变更 4／5。
##
## 逐目标窗口、无懈嵌套与「先无懈后目标响应」由 TrickFrame + NullifyFrame 负责；
## 本文件的处理器只实现「当前目标未被有效抵消时」的牌效，以及该牌要求的目标响应。
## 目标合法性一律由数据化 target_rule 校验（A 3.9 第 2 条），本文件不做目标合法性判定。
##
## 说明：注册表按 definition.effect_id 查表绑定（B 第 3 章 EffectRegistry），
## 本文件顶部无内部类，每个处理器一个顶层类，便于注册表按名字实例化。

extends RefCounted

const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")
const PickOneSupportScript = preload("res://src/rules/effects/pick_one_support.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")


## 无懈可击：其效果在 NullifyFrame 的作用域语义里完成（抵消当前活动锦囊效果的一次目标效果）。
## 本处理器只声明「不要求角色目标响应」；实际抵消由作用域结果表达（B 14.1）。
class NullifyEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_wuxiekeji"


## 过河拆桥：对一名有牌的其他角色使用，弃置其一张牌（A 3.3：手牌随机，装备区与判定区可见）。
class DismantleEffect extends EffectHandlerScript:
	var _support: RefCounted = null

	func effect_id() -> StringName:
		return &"effect_guohechaiqiao"

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		if _support == null:
			_support = PickOneSupportScript.new()
			_support.initialize(host)
			if not _support.ask(source_seat_id(), target_seat_id(), card_id(), "effect_dismantle_pick"):
				result = {"ok": true, "discarded_card_ids": [], "reason": "target_has_no_card"}
				done = true
				return StepStatus.DONE
		if _support.still_waiting():
			waiting = true
			return StepStatus.WAIT
		var picked: Array = _support.consume(target_seat_id())
		if picked.is_empty():
			result = {"ok": false, "error": "过河拆桥未取得可弃置的牌"}
			done = true
			return StepStatus.DONE
		var discard: RefCounted = host.send_to_discard(picked, &"trick_dismantle", {
			"seat_id": source_seat_id(),
			"target_seat_id": target_seat_id(),
			"card_id": card_id(),
		})
		# 过河拆桥弃置的业务事件（A 3.3）：目标与本次被弃置的实体牌一并登记，
		# 供日志消费方按「一次拆桥弃置」读取（与顺手牵羊、火攻等牌效事件同粒度）。
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id(),
			"action": "trick_dismantle",
			"card_id": card_id(),
			"target_seat_id": target_seat_id(),
			"discarded_card_ids": Array(discard.moved_card_ids),
			"count": discard.moved_card_ids.size(),
		})
		result = {"ok": discard.ok, "discarded_card_ids": Array(discard.moved_card_ids)}
		done = true
		return StepStatus.DONE


## 顺手牵羊：对距离 1 以内一名有牌的其他角色使用，获得其一张牌（A 3.3）。
class SnatchEffect extends EffectHandlerScript:
	var _support: RefCounted = null

	func effect_id() -> StringName:
		return &"effect_shunshouqianyang"

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		if _support == null:
			_support = PickOneSupportScript.new()
			_support.initialize(host)
			if not _support.ask(source_seat_id(), target_seat_id(), card_id(), "effect_snatch_pick"):
				result = {"ok": true, "gained_card_ids": [], "reason": "target_has_no_card"}
				done = true
				return StepStatus.DONE
		if _support.still_waiting():
			waiting = true
			return StepStatus.WAIT
		var picked: Array = _support.consume(target_seat_id())
		if picked.is_empty():
			result = {"ok": false, "error": "顺手牵羊未取得可获得的牌"}
			done = true
			return StepStatus.DONE
		var source_zone: StringName = host.store.card(picked[0]).current_zone_id
		var gainer: RefCounted = host.store.player(source_seat_id())
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			source_zone, gainer.hand_zone_id, picked, &"trick_snatch",
			{"seat_id": source_seat_id(), "target_seat_id": target_seat_id()}
		))
		if not move.ok:
			result = {"ok": false, "error": move.message}
			done = true
			return StepStatus.DONE
		result = {"ok": true, "gained_card_ids": Array(move.moved_card_ids)}
		done = true
		return StepStatus.DONE


## 无中生有：摸 2 张牌（A 3.3）。
class DrawTwoEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_wuzhongshengyou"

	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var seat_id := int(p_context.get("source_seat_id", -1))
		var draw: RefCounted = host.zones.draw_cards(seat_id, 2, &"trick_draw_two")
		host.log_event(EventJournalScript.EVENT_CARDS_DRAWN, {
			"seat_id": seat_id,
			"requested": 2,
			"count": draw.drawn_card_ids.size(),
			"card_ids": Array(draw.drawn_card_ids),
			"reshuffle_count": draw.reshuffle_count,
			"empty_draw_count": draw.empty_draw_count,
			"reason": "trick_wuzhongshengyou",
			"draw_summary": true,
			"card_id": int(p_context.get("card_id", -1)),
		})
		return {"ok": true, "drawn_card_ids": Array(draw.drawn_card_ids)}


## 铁索连环：选择一至两名角色，横置或重置之（A 3.3 / 2.11）。
## 逐目标结算：每个目标各自的无懈窗口与状态改变，一张无懈只抵消当前目标的横置／重置（B 14.1）。
## 重铸（弃置此牌并摸一张牌）是使用前的替代动作，由出牌阶段的重铸通道执行，不走本处理器。
class ChainEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_tiesuolianhuan"

	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var target_seat_id := int(p_context.get("target_seat_id", -1))
		var target: RefCounted = host.store.player(target_seat_id)
		if target == null or not target.alive:
			return {"ok": true, "error": ""}
		var chained: bool = target.has_flag(F2Enums.StateFlag.CHAINED)
		host.set_chained(target_seat_id, not chained)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id,
			"action": "chain_toggle",
			"chained_before": chained,
			"chained_after": target.has_flag(F2Enums.StateFlag.CHAINED),
			"source_seat_id": int(p_context.get("source_seat_id", -1)),
			"card_id": int(p_context.get("card_id", -1)),
		})
		return {"ok": true, "chained": not chained}


## 桃园结义：所有角色各回复 1 点体力（满体力者无效果）。逐目标结算，无懈只抵消当前目标（A 3.3 / B 14.1）。
class PeachGardenEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_taoyuanjieyi"

	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var target_seat_id := int(p_context.get("target_seat_id", -1))
		var target: RefCounted = host.store.player(target_seat_id)
		if target == null or not target.alive:
			return {"ok": true, "error": ""}
		var before: int = target.health
		var restored: int = host.heal(target_seat_id, 1)
		host.log_event(EventJournalScript.EVENT_HEALTH_RECOVERED, {
			"seat_id": target_seat_id,
			"before": before,
			"after": target.health,
			"amount": restored,
			"source_seat_id": int(p_context.get("source_seat_id", -1)),
			"card_id": int(p_context.get("card_id", -1)),
			"cause": "card_taoyuanjieyi",
		})
		return {"ok": true, "amount": restored}


## 南蛮入侵：对所有其他角色使用；每名目标需打出一张杀，否则受到 1 点伤害（A 3.3）。
class SouthernInvasionEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_nanmanruqin"

	func response_requirement() -> StringName:
		return &"sha"

	func on_response_declined() -> void:
		host.start_damage(
			source_seat_id(), target_seat_id(), 1,
			CardEnums.DamageAttribute.NORMAL, &"nanmanruqin", card_id()
		)
		result = {"ok": true, "responded": false}
		done = true

	func on_response_made(_card_ids: Array) -> void:
		result = {"ok": true, "responded": true}
		done = true


## 万箭齐发：对所有其他角色使用；每名目标需打出一张闪，否则受到 1 点伤害（A 3.3）。
class ArrowRainEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_wanjianqifa"

	func response_requirement() -> StringName:
		return &"shan"

	func on_response_declined() -> void:
		host.start_damage(
			source_seat_id(), target_seat_id(), 1,
			CardEnums.DamageAttribute.NORMAL, &"wanjianqifa", card_id()
		)
		result = {"ok": true, "responded": false}
		done = true

	func on_response_made(_card_ids: Array) -> void:
		result = {"ok": true, "responded": true}
		done = true


## 五谷丰登：亮出主牌堆顶若干张牌（数量等于存活角色数），从使用者开始依次选择并获得一张；
## 剩余牌进入弃牌堆（A 3.3）。
##
## F4-A（A v1.9 3.3 / B v1.3.2 15.5 GAP-F3-011）：
##   - 亮出进入会话内**专属池**（pool_id + 实体 transient_pool_id），移牌与登记成员／标签
##     同一次提交完成；不再用「扫描处理区」推断池成员；
##   - 取得牌由**当前目标本人**通过标准 CHOOSE_CARDS 请求选择（允许非最小 ID），
##     由 TrickFrame 的池选牌步骤驱动；本处理器不再自动取第一张，也不再替目标选择。
class HarvestEffect extends EffectHandlerScript:
	func effect_id() -> StringName:
		return &"effect_wugufengdeng"

	## 全局准备：亮出与存活角色数相同的牌进入处理区并建立专属池（只做一次）。
	func prepare_global(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var source_seat_id := int(p_context.get("source_seat_id", -1))
		var alive_count: int = host.state.alive_seat_id_list().size()
		var outcome: Dictionary = host.reveal_into_pool(
			int(p_context.get("frame_id", -1)),
			int(p_context.get("card_id", -1)),
			source_seat_id,
			alive_count,
			int(p_context.get("scope_id", -1)),
			&"harvest_reveal"
		)
		if not bool(outcome.get("ok", false)):
			return {"ok": false, "error": str(outcome.get("error", "五谷丰登亮出失败"))}
		var revealed: Array = Array(outcome.get("revealed_card_ids", []))
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id,
			"action": "harvest_reveal",
			"pool_id": int(outcome.get("pool_id", 0)),
			"revealed_card_ids": revealed,
			"requested": alive_count,
			"card_id": int(p_context.get("card_id", -1)),
			"empty": revealed.is_empty(),
			"note": "亮出与池成员／标签在同一次区域提交内完成（B 15.5）",
		})
		return {
			"ok": true,
			"pool_id": int(outcome.get("pool_id", 0)),
			"revealed_card_ids": revealed,
			# A 3.3：由使用者先选，再沿真实回合的逆时针存活环逐人选择。
			# 候选席位的升序集合不能作为五谷的牌效结算顺序。
			"target_seat_ids": host.alive_ring_counter_clockwise(source_seat_id),
		}

	## F4-A：取牌一律由当前目标经标准请求提交，处理器不得代选。
	## 本方法只在池选牌步骤不可达时被调用，明确返回「未取牌」而不是自动分配。
	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		return {
			"ok": true,
			"gained_card_id": -1,
			"reason": "pool_selection_required",
			"note": "五谷丰登取牌必须由当前目标经标准 CHOOSE_CARDS 选择（B 15.5）",
			"pool_id": int(p_context.get("pool_id", 0)),
		}


## 决斗：由目标开始，双方轮流打出杀。对手有【无双】时，须连续打出两张杀。
## 首先未完成响应者受到对方造成的 1 点伤害（A 3.3）。
class DuelEffect extends EffectHandlerScript:
	var _frame: RefCounted = null
	var _responder_seat_id: int = -1

	func effect_id() -> StringName:
		return &"effect_juedou"

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		if context.get("mingbai", false) or context.get("unrespondable", false):
			host.start_damage(source_seat_id(), target_seat_id(), 1, CardEnums.DamageAttribute.NORMAL, &"juedou", card_id())
			done = true
			result = {"ok": true, "loser_seat_id": target_seat_id()}
			return StepStatus.DONE
		if _frame == null:
			_responder_seat_id = target_seat_id()
			return _ask_slash()
		if host.top_frame_is(_frame) and not _frame.done:
			waiting = true
			return StepStatus.WAIT
		var decision: Dictionary = _frame.decision()
		_frame = null
		var played: Array = decision.get("card_ids", [])
		if played.is_empty():
			# 未完成响应的角色受到对方造成的 1 点伤害（A 3.3）。
			host.start_damage(
				_opponent_seat_id(), _responder_seat_id, 1, CardEnums.DamageAttribute.NORMAL,
				&"juedou", card_id()
			)
			# 后入栈的暗蓄在伤害前结算。
			host.wushuai.missed(host, _responder_seat_id, source_seat_id())
			result = {"ok": true, "loser_seat_id": _responder_seat_id}
			done = true
			return StepStatus.DONE
		var move: RefCounted = host.play_card(int(played[0]), _responder_seat_id, &"card_play", {"need": "sha", "against_card_id": card_id()})
		if not move.ok:
			result = {"ok": false, "error": move.message}
			done = true
			return StepStatus.DONE
		host.send_to_discard([int(played[0])], &"card_played_finished", {
			"seat_id": _responder_seat_id,
		})
		host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
			"seat_id": _responder_seat_id,
			"card_id": int(played[0]),
			"need": "sha",
			"against_card_id": card_id(),
			"source_seat_id": source_seat_id(),
			"context": "juedou",
		})
		if host.wushuai.marked(host, _responder_seat_id, int(played[0])):
			host.start_damage(_opponent_seat_id(), _responder_seat_id, 1, CardEnums.DamageAttribute.NORMAL, &"juedou", card_id())
			result = {"ok": true, "loser_seat_id": _responder_seat_id}
			done = true
			return StepStatus.DONE
		var required := required_responses()
		if required > 1:
			context["wushuang_paid"] = int(context.get("wushuang_paid", 0)) + 1
			if int(context.wushuang_paid) < required:
				return _ask_slash()
		context.erase("wushuang_paid")
		_responder_seat_id = _opponent_seat_id()
		return _ask_slash()

	func _opponent_seat_id() -> int:
		return source_seat_id() if _responder_seat_id == target_seat_id() else target_seat_id()

	func required_responses() -> int:
		return 2 if host.fairy.has_skill(host, _opponent_seat_id(), "wushuang") else 1

	func _ask_slash() -> int:
		var responder: RefCounted = host.store.player(_responder_seat_id)
		if responder == null or not responder.alive:
			result = {"ok": true, "skipped": true, "reason": "responder_not_alive"}
			done = true
			return StepStatus.DONE
		var candidates: Array = host.action_validator().response_card_candidates(
			_responder_seat_id, &"sha"
		)
		var frame: RefCounted = EffectChoiceFrameScript.new()
		frame.source_seat_id = _responder_seat_id
		frame.local["choice_kind"] = F2Enums.ChoiceKind.CHOOSE_CARDS
		frame.local["seat_id"] = _responder_seat_id
		frame.local["card_candidates"] = candidates
		frame.local["min_count"] = 1
		frame.local["max_count"] = 1
		frame.local["can_pass"] = true
		frame.local["context"] = {
			"reason": "duel_response",
			"required_responses": required_responses(),
			"completed_responses": int(context.get("wushuang_paid", 0)),
			"need": "sha",
			"source_seat_id": source_seat_id(),
			"target_seat_id": target_seat_id(),
			"card_id": card_id(),
			"responder_seat_id": _responder_seat_id,
		}
		host.push_frame(frame)
		_frame = frame
		waiting = true
		return StepStatus.WAIT


## 火攻：对一名有手牌的角色使用；其展示一张手牌，你可弃置一张与之同花色的手牌，
## 若如此做对其造成 1 点火焰伤害（A 3.3）。
class FireAttackEffect extends EffectHandlerScript:
	const PHASE_SHOW := 0
	const PHASE_DISCARD := 1

	var _frame: RefCounted = null
	var _shown_card_id: int = -1
	var _phase: int = PHASE_SHOW

	func effect_id() -> StringName:
		return &"effect_huogong"

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		# 命败穿透响应与伤害防止；展示及同花色弃牌仍是火攻造成伤害的前提。
		if _frame == null:
			return _ask_show()
		if host.top_frame_is(_frame) and not _frame.done:
			waiting = true
			return StepStatus.WAIT
		var decision: Dictionary = _frame.decision()
		_frame = null
		if _phase == PHASE_SHOW:
			return _apply_show(decision)
		return _apply_discard(decision)

	## 第一步：目标展示一张手牌（由目标本人从自己的手牌中选择，保持隐藏信息边界）。
	func _ask_show() -> int:
		var target: RefCounted = host.store.player(target_seat_id())
		if target == null:
			result = {"ok": false, "error": "火攻目标不存在"}
			done = true
			return StepStatus.DONE
		var candidates: Array = host.zones.cards_in(target.hand_zone_id)
		# F5: the source card (or a nullify response) may have emptied the target's hand.
		# With no card to show, this effect has no result; do not ask an impossible choice.
		if candidates.is_empty():
			result = {"ok": true, "reason": "target_has_no_hand"}
			done = true
			return StepStatus.DONE
		var frame: RefCounted = EffectChoiceFrameScript.new()
		frame.source_seat_id = target_seat_id()
		frame.local["choice_kind"] = F2Enums.ChoiceKind.CHOOSE_CARDS
		frame.local["seat_id"] = target_seat_id()
		frame.local["card_candidates"] = candidates
		frame.local["min_count"] = 1
		frame.local["max_count"] = 1
		frame.local["can_pass"] = false
		frame.local["context"] = {
			"reason": "huogong_show",
			"source_seat_id": source_seat_id(),
			"target_seat_id": target_seat_id(),
			"card_id": card_id(),
		}
		host.push_frame(frame)
		_frame = frame
		waiting = true
		return StepStatus.WAIT

	func _apply_show(decision: Dictionary) -> int:
		var shown_ids: Array = decision.get("card_ids", [])
		if shown_ids.is_empty():
			result = {"ok": false, "error": "火攻：目标未展示手牌"}
			done = true
			return StepStatus.DONE
		_shown_card_id = int(shown_ids[0])
		var shown: RefCounted = host.store.card(_shown_card_id)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id(),
			"action": "huogong_reveal",
			"card_id": _shown_card_id,
			"definition_id": String(shown.definition_id) if shown != null else "",
			"suit": int(shown.suit) if shown != null else CardEnums.SUIT_NONE,
			"rank": int(shown.rank) if shown != null else CardEnums.RANK_NONE,
			"source_seat_id": source_seat_id(),
			"trick_card_id": card_id(),
		})
		_phase = PHASE_DISCARD
		return _ask_discard()

	## 第二步：使用者可弃置一张与展示牌同花色的手牌；不弃置则无伤害。
	func _ask_discard() -> int:
		var shown: RefCounted = host.store.card(_shown_card_id)
		var candidates: Array = []
		if shown != null and shown.has_suit():
			var actor: RefCounted = host.store.player(source_seat_id())
			if actor != null:
				for card_id_value in host.zones.cards_in(actor.hand_zone_id):
					var instance: RefCounted = host.store.card(card_id_value)
					if instance != null and instance.has_suit() and instance.suit == shown.suit:
						candidates.append(int(card_id_value))
		var frame: RefCounted = EffectChoiceFrameScript.new()
		frame.source_seat_id = source_seat_id()
		frame.local["choice_kind"] = F2Enums.ChoiceKind.CHOOSE_CARDS
		frame.local["seat_id"] = source_seat_id()
		frame.local["card_candidates"] = candidates
		frame.local["min_count"] = 0
		frame.local["max_count"] = 1
		frame.local["can_pass"] = true
		frame.local["context"] = {
			"reason": "huogong_discard",
			"shown_card_id": _shown_card_id,
			"same_suit_candidates": candidates,
			"target_seat_id": target_seat_id(),
			"card_id": card_id(),
		}
		host.push_frame(frame)
		_frame = frame
		waiting = true
		return StepStatus.WAIT

	func _apply_discard(decision: Dictionary) -> int:
		var discard_ids: Array = decision.get("card_ids", [])
		if discard_ids.is_empty():
			result = {"ok": true, "damaged": false, "reason": "declined_same_suit_discard"}
			done = true
			return StepStatus.DONE
		var discard_id := int(discard_ids[0])
		var actor: RefCounted = host.store.player(source_seat_id())
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			actor.hand_zone_id, host.zone_processing(), [discard_id], &"huogong_discard",
			{"seat_id": source_seat_id()}
		))
		if not move.ok:
			result = {"ok": false, "error": move.message}
			done = true
			return StepStatus.DONE
		host.send_to_discard([discard_id], &"huogong_discard_finished", {
			"seat_id": source_seat_id(),
		})
		host.start_damage(
			source_seat_id(), target_seat_id(), 1, CardEnums.DamageAttribute.FIRE,
			&"huogong", card_id()
		)
		result = {"ok": true, "damaged": true, "discarded_card_id": discard_id}
		done = true
		return StepStatus.DONE


## 借刀杀人：对一名装备武器的其他角色使用；令其对攻击范围内另一名角色使用一张杀，
## 若不使用则其武器交给你（A 3.3）。
## B 14.5：一次命令、一个作用域；被无懈抵消后「既不出杀也不交武器」；
## 辅助杀目标由通用校验器验证（本处理器只消费已校验的 forced_slash_target_seat_id）。
class BorrowedSwordEffect extends EffectHandlerScript:
	var _frame: RefCounted = null

	func effect_id() -> StringName:
		return &"effect_jiedaosharen"

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		if int(context.get("jiedaosharen_phase", 0)) == 1:
			# 旧存档可能在直接压入的杀结算帧中保存，这种情况下仍由借刀效果收尾。
			var used := int(result.get("slash_card_id", -1))
			if used >= 0 and host.store.card(used).current_zone_id == host.zone_processing():
				var cleanup: RefCounted = host.send_to_discard([used], &"jiedaosharen_slash_finished", {"seat_id": target_seat_id()})
				if not cleanup.ok:
					error_code = cleanup.error_code
					error_message = cleanup.message
					return StepStatus.ERROR
			done = true
			return StepStatus.DONE
		if _frame == null:
			return _ask_use_slash()
		if host.top_frame_is(_frame) and not _frame.done:
			waiting = true
			return StepStatus.WAIT
		var decision: Dictionary = _frame.decision()
		_frame = null
		var played: Array = decision.get("card_ids", [])
		if played.is_empty():
			host.wushuai.missed(host, target_seat_id(), source_seat_id())
			return _transfer_weapon()
		return _use_slash(int(played[0]))

	## 询问被借刀者是否对已声明的合法杀目标使用一张杀。
	func _ask_use_slash() -> int:
		var candidates: Array = host.action_validator().response_card_candidates(
			target_seat_id(), &"sha"
		)
		var frame: RefCounted = EffectChoiceFrameScript.new()
		frame.source_seat_id = target_seat_id()
		frame.local["choice_kind"] = F2Enums.ChoiceKind.CHOOSE_CARDS
		frame.local["seat_id"] = target_seat_id()
		frame.local["card_candidates"] = candidates
		frame.local["min_count"] = 1
		frame.local["max_count"] = 1
		frame.local["can_pass"] = true
		frame.local["context"] = {
			"reason": "jiedaosharen_command",
			"need": "sha",
			"forced_slash_target_seat_id": int(
				context.get("forced_slash_target_seat_id", -1)
			),
			"borrower_seat_id": source_seat_id(),
			"card_id": card_id(),
		}
		host.push_frame(frame)
		_frame = frame
		waiting = true
		return StepStatus.WAIT

	## 被要求出杀：由被借刀者走完整的用牌流程（B 14.5）。
	func _use_slash(slash_card_id: int) -> int:
		var forced_target := int(context.get("forced_slash_target_seat_id", -1))
		if forced_target < 0:
			result = {"ok": false, "error": "借刀杀人：缺少辅助杀目标参数"}
			done = true
			return StepStatus.DONE
		var provider: int = host.wuyong.provider(host, target_seat_id(), slash_card_id)
		host.new_card_use_frame(target_seat_id(), [forced_target], slash_card_id, {
			"borrowed_slash": true,
			"card_provider_seat_id": provider,
		})
		result = {"ok": true, "used_slash": true, "slash_card_id": slash_card_id}
		context["jiedaosharen_phase"] = 1
		waiting = true
		return StepStatus.WAIT

	## 未使用杀：其武器交给借刀使用者（A 3.3 / 2.13 第 25 问）。
	func _transfer_weapon() -> int:
		var weapon_id: int = host.rules_query().weapon_card_id(target_seat_id())
		if weapon_id < 0:
			result = {"ok": true, "used_slash": false, "weapon_transferred": false}
			done = true
			return StepStatus.DONE
		var borrower: RefCounted = host.store.player(source_seat_id())
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			host.store.player(target_seat_id()).equipment_zone_id, borrower.hand_zone_id,
			[weapon_id], &"jiedaosharen_weapon",
			{"seat_id": source_seat_id()}
		))
		if not move.ok:
			result = {"ok": false, "error": move.message}
			done = true
			return StepStatus.DONE
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id(),
			"action": "jiedaosharen_weapon_transferred",
			"weapon_card_id": weapon_id,
			"borrower_seat_id": source_seat_id(),
			"card_id": card_id(),
		})
		result = {"ok": true, "used_slash": false, "weapon_transferred": true}
		done = true
		return StepStatus.DONE
