## 效果选择帧（EffectChoiceFrame）—— 由牌效发起的「选牌 / 选目标 / 选选项」交互。
##
## 依据：A v2.6 第 5 步（逐目标结算：当前目标的牌效及其插入结算先完整完成）、
##       A 3.3（过河拆桥「手牌随机，装备区与判定区可见」；顺手牵羊「获得其一张牌」；
##       火攻「其展示一张手牌，你可弃置一张与之同花色的手牌」）、
##       B v1.2 第 5 章（统一询问：请求种类、数量上下限、可否取消；对手手牌的随机拆取
##       使用「随机手牌」这一合法动作，由规则统一随机源选牌，不把秘密实体牌面交给玩家）。
##
## 本帧是通用交互帧：牌效处理器负责给出候选与判定，本帧只负责「发布请求 → 保存答复 → 返回结果」，
## 并由处理器在自己的 step() 里读取结果继续推进。
## 结果写入 local["decision"]，父帧通过 kernel.sub_frame_decision() 读取。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_ASK := 0
const STEP_RESOLVE := 1
const STEP_DONE := 2

var frame_id: int = -1
## F4-A / B v1.3.2 16.8 DEF-04：使用独立帧类型 EFFECT_CHOICE，
## 不再借用 FrameKind.PHASE（既有枚举序号不重排，本值是追加项）。
var kind: int = F2Enums.FrameKind.EFFECT_CHOICE
var parent_frame_id: int = -1
var step_cursor: int = 0
var source_seat_id: int = -1
var target_seat_ids: Array = []
var target_cursor: int = 0
var processing_card_ids: Array = []
var local: Dictionary = {}
var processed_tokens: Dictionary = {}
var done: bool = false
var result_code: StringName = &""
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


func initialize(p_host: RefCounted) -> void:
	host = p_host


## 帧类型 Token：F4-A 起为本帧的独立稳定类型（B v1.3.2 16.8 DEF-04），不再借用 PHASE。
func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


## 持久化用的稳定帧类型字符串（= kind_token()；显式提供以便快照 codec 统一读取）。
func frame_type() -> String:
	return kind_token()


## 持久化 schema 标识（未知 schema 一律拒绝加载）。
func frame_schema() -> String:
	return F2Enums.frame_schema_of(frame_type())


func step_name() -> String:
	match step_cursor:
		STEP_ASK:
			return "EFFECT_CHOICE_ASK"
		STEP_RESOLVE:
			return "EFFECT_CHOICE_RESOLVE"
		_:
			return "EFFECT_CHOICE_DONE"


## 本帧采集的答复（供父帧/处理器读取）。
func decision() -> Dictionary:
	return local.get("decision", {})


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			step_cursor = STEP_DONE
			done = true
			result_code = &"effect_choice_answered"
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 发布请求。local 必须已由调用方填好 kind / seat_id / 候选与数量。
func _step_ask() -> RefCounted:
	if bool(local.get("request_published", false)):
		step_cursor = STEP_RESOLVE
		return StepResultScript.make_ok()
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = int(local.get("choice_kind", F2Enums.ChoiceKind.CHOOSE_CARDS))
	request.seat_id = int(local.get("seat_id", source_seat_id))
	request.card_candidates = Array(local.get("card_candidates", []))
	request.target_candidates = Array(local.get("target_candidates", []))
	request.options = Array(local.get("options", []))
	request.min_count = int(local.get("min_count", 0))
	request.max_count = int(local.get("max_count", 0))
	request.min_targets = int(local.get("min_targets", 0))
	request.max_targets = int(local.get("max_targets", 0))
	request.can_pass = bool(local.get("can_pass", false))
	request.context = (local.get("context", {}) as Dictionary).duplicate(true)
	host.publish_request(self, request)
	local["request_published"] = true
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_input(request)


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	local["decision"] = decision_input.duplicate(true)
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	# 本帧的请求被规则越过（例如效果中途插入终局）：作废局部答复并重新发布。
	# 重新发布由 step() 的 _step_ask 分支负责：清掉已发布标记即可。
	local.erase("decision")
	local["request_published"] = false


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"frame_type": frame_type(),
		"frame_schema": frame_schema(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
