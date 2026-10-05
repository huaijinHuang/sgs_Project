## 卡牌效果处理器（延时锦囊 3 种）—— A v1.8 3.4 全部延时锦囊。
##
## 依据：A v1.8 3.4（乐不思蜀 / 兵粮寸断 / 闪电）、2.5（判定阶段：按后进先出结算，
##       结算完成的延时锦囊进入弃牌堆；闪电未生效时移动到下家判定区）、
##       2.10（判定流程与常见判定规则）、2.12 T4（无懈可击抵消延时锦囊：在判定阶段
##       结算该锦囊时建立窗口）、3.6.6（最终判定牌为宝物时由判定对象选花色与点数）、
##       FAQ 6（闪电判定失败后移动到下家判定区，不进入弃牌堆）、
##       B v1.2 14.1（延时锦囊保存原始使用者席位作为无懈询问来源；闪电传入下一角色判定区
##       属于区域流转，不重新声明使用，也不改写原始使用者锚点）、
##       2.6（延时的窗口时机遵循 T4）。
##
## 判定本身由 JudgmentFrame 完成（自然翻出 → 判定牌生效前改判 → 宝物自由选择 → 判定牌生效后
## → 判定牌去向）。本文件的处理器只消费判定结果并施加牌效。
extends RefCounted

const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const JudgmentFrameScript = preload("res://src/rules/settlement/judgment_frame.gd")


## 延时锦囊效果的公共基类：压入判定帧、等其返回、读取判定结果。
class DelayedTrickEffect extends EffectHandlerScript:
	var _judgment_frame: RefCounted = null
	var _judgment_result: Dictionary = {}

	func interactive() -> bool:
		return true

	func step() -> int:
		if not require_live_host():
			return StepStatus.ERROR
		if _judgment_frame == null:
			return _ask_judgment()
		if host.top_frame_is(_judgment_frame) and not _judgment_frame.done:
			waiting = true
			return StepStatus.WAIT
		_judgment_result = _judgment_frame.judgment_result()
		_judgment_frame = null
		return _apply_judgment(_judgment_result)

	## 压入判定帧：判定对象为该延时锦囊所在角色（A 3.6.6：判定对象是承受该判定结果的角色）。
	func _ask_judgment() -> int:
		var frame: RefCounted = JudgmentFrameScript.new()
		frame.source_seat_id = source_seat_id()
		frame.target_seat_ids = [target_seat_id()]
		frame.local["judged_seat_id"] = target_seat_id()
		frame.local["reason"] = "delayed_trick"
		frame.local["card_id"] = card_id()
		frame.local["need_rank"] = needs_rank()
		host.push_frame(frame)
		_judgment_frame = frame
		waiting = true
		return StepStatus.WAIT

	## 该判定是否需要点数（闪电要求「黑桃 2 至 9」，需要点数；乐/兵粮只需要花色）。
	func needs_rank() -> bool:
		return false

	## 施加判定结果；子类覆写。
	func _apply_judgment(_result: Dictionary) -> int:
		done = true
		return StepStatus.DONE

	## 判定牌的去向：延时锦囊效果结算完成后进入弃牌堆（A 2.5），
	## 除非牌效另行规定（闪电未生效时移到下家判定区，A 3.4 / FAQ 6）。
	func _finish_delayed_card(reason: String) -> void:
		var instance: RefCounted = host.store.card(card_id())
		if instance == null:
			return
		if instance.current_zone_id == host.store.player(target_seat_id()).judgment_zone_id:
			host.send_to_discard([card_id()], StringName(reason), {
				"seat_id": target_seat_id(),
				"trick_card_id": card_id(),
			})


## 乐不思蜀：置于一名其他角色的判定区；判定结果不为红桃则跳过其出牌阶段（A 3.4）。
class IndulgenceEffect extends DelayedTrickEffect:
	func effect_id() -> StringName:
		return &"effect_lebusishu"

	func _apply_judgment(judgment: Dictionary) -> int:
		# F4-A（A v1.9 2.10 P-008 / GAP-F3-007）：无结果不等于失败，不跳过任何阶段；
		# 仅弃置发起判定的延时锦囊一张（A 2.5 / 2.10），不产生虚假判定牌移动。
		if str(judgment.get("status", "RESULT")) == "NO_RESULT":
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": target_seat_id(),
				"action": "indulgence_judgment_no_result",
				"status": "NO_RESULT",
				"reason": str(judgment.get("reason", "")),
				"passed": false,
				"skipped_phase": -1,
				"card_id": card_id(),
				"note": "判定无结果：不跳过出牌阶段，只弃置发起判定的延时锦囊（A v1.9 2.10）",
			})
			result = {"ok": true, "passed": false, "no_result": true}
			_finish_delayed_card("delayed_trick_no_result")
			done = true
			return StepStatus.DONE
		var suit := int(judgment.get("suit", CardEnums.SUIT_NONE))
		var passed: bool = suit == CardEnums.Suit.HEART
		if not passed:
			host.add_skipped_phase(target_seat_id(), F2Enums.Phase.PLAY)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id(),
			"action": "indulgence_judgment",
			"judged_suit": suit,
			"passed": passed,
			"skipped_phase": F2Enums.Phase.PLAY,
			"card_id": card_id(),
		})
		result = {"ok": true, "passed": passed}
		_finish_delayed_card("delayed_trick_resolved")
		done = true
		return StepStatus.DONE


## 兵粮寸断：置于距离 1 以内一名其他角色的判定区；判定结果不为梅花则跳过其摸牌阶段（A 3.4）。
class SupplyShortageEffect extends DelayedTrickEffect:
	func effect_id() -> StringName:
		return &"effect_bingliangcunduan"

	func _apply_judgment(judgment: Dictionary) -> int:
		# F4-A：无结果不跳过摸牌阶段，只弃置本延时锦囊（A v1.9 2.10）。
		if str(judgment.get("status", "RESULT")) == "NO_RESULT":
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": target_seat_id(),
				"action": "supply_shortage_judgment_no_result",
				"status": "NO_RESULT",
				"reason": str(judgment.get("reason", "")),
				"passed": false,
				"skipped_phase": -1,
				"card_id": card_id(),
				"note": "判定无结果：不跳过摸牌阶段，只弃置发起判定的延时锦囊（A v1.9 2.10）",
			})
			result = {"ok": true, "passed": false, "no_result": true}
			_finish_delayed_card("delayed_trick_no_result")
			done = true
			return StepStatus.DONE
		var suit := int(judgment.get("suit", CardEnums.SUIT_NONE))
		var passed: bool = suit == CardEnums.Suit.CLUB
		if not passed:
			host.add_skipped_phase(target_seat_id(), F2Enums.Phase.DRAW)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id(),
			"action": "supply_shortage_judgment",
			"judged_suit": suit,
			"passed": passed,
			"skipped_phase": F2Enums.Phase.DRAW,
			"card_id": card_id(),
		})
		result = {"ok": true, "passed": passed}
		_finish_delayed_card("delayed_trick_resolved")
		done = true
		return StepStatus.DONE


## 闪电：置于自己的判定区；判定结果为黑桃 2 至 9 则对其造成 3 点雷电伤害（伤害来源为「无」），
## 否则此牌移至下家判定区（A 3.4 / FAQ 6）。
## B 14.1：伤害来源为「无」与无懈询问锚点分别存储，不因无伤害来源丢失锚点。
class LightningEffect extends DelayedTrickEffect:
	func effect_id() -> StringName:
		return &"effect_shandian"

	## 闪电要求「黑桃 2 至 9」，因此需要点数；最终判定牌为宝物时由判定对象一并选定花色与点数。
	func needs_rank() -> bool:
		return true

	func _apply_judgment(judgment: Dictionary) -> int:
		# F4-A（A v1.9 3.4 / T43）：判定无结果时闪电不造成伤害、也**不传递**，
		# 只弃置本张闪电（发起判定的延时锦囊）一张。
		if str(judgment.get("status", "RESULT")) == "NO_RESULT":
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": target_seat_id(),
				"action": "shandian_judgment_no_result",
				"status": "NO_RESULT",
				"reason": str(judgment.get("reason", "")),
				"triggered": false,
				"transferred": false,
				"card_id": card_id(),
				"note": "判定无结果：闪电不造成伤害、不传下家，只弃置本张（A v1.9 2.10 / 3.4）",
			})
			result = {"ok": true, "triggered": false, "no_result": true, "transferred": false}
			_finish_delayed_card("delayed_trick_no_result")
			done = true
			return StepStatus.DONE
		var suit := int(judgment.get("suit", CardEnums.SUIT_NONE))
		var rank := int(judgment.get("rank", CardEnums.RANK_NONE))
		var triggered: bool = suit == CardEnums.Suit.SPADE and rank >= 2 and rank <= 9
		if triggered:
			# 伤害来源为「无」（A 2.8 / 3.4）：source_seat_id 用 -1 表示无来源。
			host.start_damage(
				-1, target_seat_id(), 3, CardEnums.DamageAttribute.THUNDER,
				&"shandian", card_id()
			)
			result = {"ok": true, "triggered": true}
			_finish_delayed_card("delayed_trick_resolved")
		else:
			# 未触发：移动到下家的判定区，而非弃置（A 3.4 / FAQ 6）。
			var next_seat: int = host.next_alive_seat(target_seat_id())
			if next_seat < 0:
				result = {"ok": false, "error": "闪电未触发但找不到下家存活角色"}
				done = true
				return StepStatus.ERROR
			var next_player: RefCounted = host.store.player(next_seat)
			var move: RefCounted = host.zones.move_cards(host.make_move_request(
				host.store.player(target_seat_id()).judgment_zone_id,
				next_player.judgment_zone_id, [card_id()], &"shandian_transfer",
				{"seat_id": target_seat_id(), "next_seat_id": next_seat}
			))
			if not move.ok:
				result = {"ok": false, "error": move.message}
				done = true
				return StepStatus.ERROR
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": target_seat_id(),
				"action": "shandian_transferred",
				"judged_suit": suit,
				"judged_rank": rank,
				"next_seat_id": next_seat,
				"card_id": card_id(),
			})
			result = {"ok": true, "triggered": false, "next_seat_id": next_seat}
		done = true
		return StepStatus.DONE
