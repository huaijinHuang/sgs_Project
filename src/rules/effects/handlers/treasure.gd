## 卡牌效果处理器（宝物牌）—— A v1.8 3.6 宝物牌。
##
## 依据：A v1.8 3.6.1（宝物牌是第四个大类，不属于基础牌堆，由技能引入场外牌堆）、
##       3.6.2 TR-01～TR-12（宝物区只能置入宝物牌、无上限、不顶替、类型区域双重隔离；
##       宝物牌无花色无点数）、3.6.4（与其他机制的交互）、3.6.5 TR-17（任意角色在自己的
##       出牌阶段都可使用手牌区的宝物牌，将其经处理区置入自己的宝物区；不要求其拥有引入
##       宝物的技能，不得套用装备槽位、顶替或装备专属触发规则）、
##       B v1.2 第 6 章（宝物使用：手牌 → 处理区 → 自己的宝物区；已有宝物保留，
##       不触发装备专属效果）、第 9 章（测试入口边界）。
##
## 与装备牌一样，宝物牌本身没有「使用时的牌效」：置入宝物区由 CardUseFrame 按
## definition.default_destination 统一处理。宝物牌的**效果脚本由引入它的技能定义**
## （A 3.6.3），因此正式宝物效果属需求方内容；本处理器只声明 effect_id 占位，
## 不冒充任何正式宝物效果，也不把测试宝物当成正式内容。
extends RefCounted

const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")


## 宝物牌处理器。
class TreasureEffect extends EffectHandlerScript:
	## 由注册表按 definition.effect_id 绑定（数据驱动；不在效果代码里按牌名分支）。
	var bound_effect_id: StringName = &""

	func effect_id() -> StringName:
		return bound_effect_id

	## 宝物被使用时不产生独立牌效：置入宝物区由 CardUseFrame 统一处理（B 第 6 章）。
	## 不触发装备区专属效果（TR-03 / TR-17）。
	func resolve(_p_context: Dictionary) -> Dictionary:
		if not require_live_host():
			return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
		return {"ok": true, "stored_in_treasure_zone": true}
