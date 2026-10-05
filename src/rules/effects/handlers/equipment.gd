## 卡牌效果处理器（装备牌 25 种）—— A v1.8 3.5 全部装备牌。
##
## 依据：A v1.8 3.5.1（武器 12）、3.5.2（防具 6）、3.5.3（坐骑 7）、
##       2.4 / 2.5（使用装备牌：装备到自己的装备区，同类型顶替旧装备，旧装备进入弃牌堆）、
##       3.1（属性伤害用伤害属性字段表达；火杀与雷杀复用杀的逻辑，只改属性）。
##
## 重要设计边界（A 3.5 / 3.6.2 TR-03「类型与区域双重隔离」）：
## 装备牌本身**没有「使用时」的牌效**——它的作用是装备后持续生效的固定效果与时机效果。
## 因此这里每件装备绑定的处理器只负责声明 effect_id 并说明其效果由何处承接：
##   - 固定数值（攻击范围、坐骑距离修正）由 CardDefinition.attack_range / EquipSlot 与
##     RuleQueryService 计算，不在此处硬编码；
##   - 时机效果（指定目标后、造成伤害时、被闪抵消后、离开装备区时）由 SlashFrame /
##     DamageFrame / 统一的装备时机查询按**定义 ID**分派（B 第 7 章时机表）；
##   - 锁定技（无次数限制、防具免疫）由 ActionValidator / SlashFrame 消费定义标签与定义 ID。
## 这样做的原因：若把装备效果写成「使用牌效」，就违反了 A 2.5「使用装备牌=置入装备区」
## 与 B 第 9 章「效果处理器只执行合法动作的效果」；也不允许按武将名/身份名分支。
extends RefCounted

const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")


## 装备牌处理器：同一类用于全部 25 张装备牌，绑定键由内容清单的 effect_id 给出。
class EquipmentEffect extends EffectHandlerScript:
	## 由注册表按 definition.effect_id 绑定（数据驱动；不在效果代码里按牌名分支）。
	var bound_effect_id: StringName = &""

	func effect_id() -> StringName:
		return bound_effect_id

	## 装备牌被「使用」时不产生独立牌效：其置入装备区由 CardUseFrame 按
	## definition.default_destination 统一处理（A 2.5）；离场顶替由 ZoneService 处理（A 2.4）。
	func resolve(_p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		return {"ok": true, "equipped": true}
