## 卡牌效果处理器基类（EffectHandler）—— F3 全量牌效的统一接口。
##
## 依据：B v1.2 第 3 章 EffectRegistry（按效果或技能定义 ID 绑定独立处理器；不靠武将名、
##       身份名写特殊分支）、第 9 章（效果处理器只执行合法动作的效果）、
##       A v1.8 3.9 第 1～2 条（优先复用既有结算机制；目标合法性必须数据化，不在效果脚本里校验）。
##
## 契约（TrickFrame / EffectFrame 消费）：
##   initialize(host, context)      绑定内核与本次效果的上下文
##   effect_id() -> StringName      绑定的 effect_id（数据驱动查表键）
##   interactive() -> bool          是否需要交互子帧（需要则压入 EffectFrame 逐步推进）
##   response_requirement() -> StringName
##                                  目标在牌效前需要打出的牌名（""/&"sha"/&"shan"）；
##                                  无懈窗口结束后的「目标响应」阶段（A 2.6 第 5 步）
##   response_label() -> String     该响应的可读名（日志用）
##   resolve(context) -> Dictionary 非交互效果的立即结算；返回 {"ok": bool, "error": String}
##   step() -> int                  交互效果的单步；返回 StepStatus
##   done / waiting / result        交互推进状态
##
## 纪律：处理器只做「执行效果」，不做目标合法性判定（一律由 TargetRuleEvaluator 消费
##       target_rule）；不按牌名分支，而是按 effect_id 绑定。
extends RefCounted

## 交互步骤的返回状态。
enum StepStatus {
	DONE,   ## 本效果已结束（done 必须为 true）
	WAIT,   ## 已发布待答请求或压入子帧，等待恢复
	ERROR,  ## 明确错误（登记 error_code / error_message）
}

## 已实现效果的统一标记（供 ActionValidator 判断「该牌能否产生使用动作」）。
const IMPLEMENTED := true

## 内核（SessionKernel）。
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null
## 本效果的上下文（source_seat_id / target_seat_id / card_id / frame_id / scope_id / attribute …）。
var context: Dictionary = {}
## 是否已结束。
var done: bool = false
## 是否正在等待（已发布请求或已压入子帧）。
var waiting: bool = false
## 交回父帧的局部结果。
var result: Dictionary = {}
## 明确错误。
var error_code: StringName = &""
var error_message: String = ""


## 绑定内核与上下文（由注册表在构造后调用）。
func initialize(p_host: RefCounted, p_context: Dictionary) -> void:
	host = p_host
	context = p_context.duplicate(true)
	done = false
	waiting = false
	result = {}
	error_code = &""
	error_message = ""


## 绑定的 effect_id；子类必须覆写。
func effect_id() -> StringName:
	return &""


## 是否需要交互子帧。默认不需要（resolve() 一次完成）。
func interactive() -> bool:
	return false


## 目标响应要求（A 2.6 第 5 步：当前目标未被有效抵消时，先询问其是否进行牌效要求的响应）。
## 返回 "" 表示该牌不要求目标响应。
func response_requirement() -> StringName:
	return &""


## 响应要求的可读名。
func response_label() -> String:
	var need := response_requirement()
	if need == &"":
		return ""
	return "打出「%s」" % String(need)


## 非交互效果的立即结算。子类覆写 interactive() 为 false 时使用。
func resolve(_p_context: Dictionary) -> Dictionary:
	if not require_live_host():
		return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
	return {"ok": true, "error": ""}


## 全局准备（在逐目标结算之前只执行一次）。
## 例：五谷丰登需要先亮出等于存活角色数的牌（A 3.3），这些牌是所有目标共享的资源，
## 因此必须在第一个目标的无懈窗口之前准备好（B 14.1：全局资源准备仍按牌定义执行）。
## 返回 {"ok": bool, "error": String, 其它字段}；默认无准备。
func prepare_global(_p_context: Dictionary) -> Dictionary:
	if not require_live_host():
		return {"ok": false, "code": "HOST_RELEASED", "error": error_message}
	return {"ok": true}


## 生命周期失效仅停止旧执行对象，不产生游戏事件。
func require_live_host() -> bool:
	if host != null and not host.is_closed():
		return true
	error_code = &"HOST_RELEASED"
	error_message = "牌效宿主已关闭或释放"
	return false


## 交互效果的单步推进。子类覆写 interactive() 为 true 时使用。
func step() -> int:
	if not require_live_host():
		return StepStatus.ERROR
	done = true
	return StepStatus.DONE


## 目标未完成响应时的处理。默认：牌效不发生（A 2.6：目标响应失败则该目标的牌效按其规则处理）。
func on_response_declined() -> void:
	done = true


## 目标完成响应时的处理（默认不做事，效果由 resolve/step 负责）。
func on_response_made(_card_ids: Array) -> void:
	pass


## 取本次效果的目标席位。
func target_seat_id() -> int:
	return int(context.get("target_seat_id", -1))


## 取本次效果的来源席位。
func source_seat_id() -> int:
	return int(context.get("source_seat_id", -1))


## 取本次效果的实体牌 ID（-1 表示非牌效果）。
func card_id() -> int:
	return int(context.get("card_id", -1))


## 取本次效果的作用域 ID；-1 表示无作用域。
func scope_id() -> int:
	return int(context.get("scope_id", -1))


## 取本次效果的伤害属性（CardEnums.DamageAttribute）。
func attribute() -> int:
	return int(context.get("attribute", 0))
