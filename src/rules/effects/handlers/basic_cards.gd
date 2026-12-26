## 卡牌效果处理器（基本牌 6 种）—— A v1.8 3.2 全部基本牌。
##
## 依据：A v1.8 3.2（杀/火杀/雷杀、闪、桃、酒）、2.6（使用与打出的严格区分）、
##       2.8（伤害与体力：普通/火/雷；伤害结算流程）、2.9（濒死：本人可用桃或酒自救）、
##       3.6（宝物牌与装备牌类型区域双重隔离）、
##       B v1.2 14.2（酒的自救、模式与次数：增伤每回合 1 次；自救不限次数且不占增伤额度）、
##       P-007 v1.1 变更 1、CONF-F3-002。
##
## 本文件按卡牌类别集中实现多个 effect_id，每个类一个处理器类；
## 注册表按 definition.effect_id 查表绑定，效果代码内不按牌名做目标合法性判定（A 3.9 第 2 条）。
extends RefCounted

const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## 杀类（普通/火/雷）的伤害属性由牌定义的 damage_attribute 决定（A 3.2：火杀与雷杀复用杀的逻辑，
## 只改属性）。本处理器只声明「需要目标打出闪」，伤害与属性传导由 SlashFrame 统一处理。
class SlashEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_sha"

	func response_requirement() -> StringName:
		return &"shan"


class FireSlashEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_huosha"

	func response_requirement() -> StringName:
		return &"shan"


class ThunderSlashEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_leisha"

	func response_requirement() -> StringName:
		return &"shan"


## 闪：只能被动打出，不产生主动使用动作与目标响应（A 2.6 / 2.13 第 2 问）。
class DodgeEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_shan"


## 桃：回复 1 点体力（A 3.2：出牌阶段对已受伤角色使用；或在濒死结算中对其使用）。
## target_rule 的 requires=wounded 已保证出牌阶段目标合法；濒死救援走 DyingFrame 的救援通道。
class PeachEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_tao"

	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var target_seat_id := int(p_context.get("target_seat_id", -1))
		var source_seat_id := int(p_context.get("source_seat_id", -1))
		var target: RefCounted = host.store.player(target_seat_id)
		if target == null or not target.alive:
			return {"ok": true, "error": ""}
		var before: int = target.health
		# 龙人寂灭：桃的效果被防止，不回复体力（酒的自救不受影响，见 WineEffect）。
		var restored: int = 0 if target.hero_runtime.get("longren_jimie", false) else host.heal(target_seat_id, 1)
		host.log_event(EventJournalScript.EVENT_HEALTH_RECOVERED, {
			"seat_id": target_seat_id,
			"before": before,
			"after": target.health,
			"amount": restored,
			"source_seat_id": source_seat_id,
			"card_id": int(p_context.get("card_id", -1)),
			"cause": "card_tao",
		})
		return {"ok": true, "error": ""}


## 酒：两种模式由规则上下文限定，二者不得串用（A v1.8 3.2 / B 14.2）。
## 出牌阶段（self_rescue 以外的使用）为 damage_boost：只设置下一张杀的伤害标记，不回复体力，
##   每回合每角色最多 1 次（由 ActionValidator 与内核的 jiu 额度共同校验）。
## 濒死自救为 self_rescue：只回复 1 点体力，不设置或改写增伤标记，不限次数、不占增伤额度。
class WineEffect:
	extends "res://src/rules/effects/effect_handler.gd"

	func effect_id() -> StringName:
		return &"effect_jiu"

	func resolve(p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		var mode := str(p_context.get("jiu_mode", "damage_boost"))
		var source_seat_id := int(p_context.get("source_seat_id", -1))
		var target_seat_id := int(p_context.get("target_seat_id", source_seat_id))
		var player: RefCounted = host.store.player(target_seat_id)
		if player == null or not player.alive:
			return {"ok": false, "error": "酒的结算目标不存在或已阵亡"}
		if mode == "self_rescue":
			# 仅本人濒死救援可用（B 14.2：只有当前本人濒死救援请求可用 self_rescue）。
			if target_seat_id != source_seat_id:
				return {"ok": false, "error": "酒的自救模式只能用于本人（A 2.13 第 10 问）"}
			var before: int = player.health
			# 龙人寂灭只防止「桃」的效果，酒的自救仍然回复体力。
			var restored: int = host.heal(target_seat_id, 1)
			host.log_event(EventJournalScript.EVENT_HEALTH_RECOVERED, {
				"seat_id": target_seat_id,
				"before": before,
				"after": player.health,
				"amount": restored,
				"source_seat_id": source_seat_id,
				"card_id": int(p_context.get("card_id", -1)),
				"cause": "wine_self_rescue",
				"jiu_mode": "self_rescue",
			})
			return {"ok": true, "error": ""}
		# damage_boost 模式：不回复体力，只设置增伤标记；额度已由校验与内核计数负责。
		host.note_jiu_boost(source_seat_id)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id,
			"action": "wine_damage_boost",
			"jiu_mode": "damage_boost",
			"card_id": int(p_context.get("card_id", -1)),
			"boost_used_this_turn": host.jiu_boost_used(source_seat_id),
		})
		return {"ok": true, "error": ""}
