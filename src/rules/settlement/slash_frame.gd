## 杀结算帧（SlashFrame）—— 目标响应「闪」或受到伤害，并承载武器／防具的杀相关效果。
##
## 依据：A v1.8 3.2（杀／火杀／雷杀：对攻击范围内一名角色使用；目标需打出一张闪，
##       否则受到 1 点普通／火焰／雷电伤害；伤害来源为使用者）、2.6（响应窗口与优先权）、
##       2.7（攻击范围）、2.8（伤害流程与伤害属性）、2.11（铁索传导）、
##       3.5.1（诸葛连弩／雌雄双股剑／青釭剑／寒冰剑／古锭刀／青龙偃月刀／丈八蛇矛／
##       贯石斧／方天画戟／朱雀羽扇／麒麟弓）、3.5.2（八卦阵／藤甲／仁王盾／白银狮子）、
##       2.4（使用装备牌置入装备区、同类型顶替）、B v1.2 第 7 章（TARGET_CONFIRMED /
##       BEFORE_CAUSE_DAMAGE / AFTER_SLASH_DODGED 时机表与 AFTER_LEAVING_EQUIPMENT）、
##       14.4（终局后停止后续牌效）。
##
## 每个目标依次结算：指定目标后（TARGET_CONFIRMED）→ 藤甲普通杀无效判定 → 询问闪 →
##   未打出闪：伤害（含酒增伤、古锭刀、朱雀羽扇属性转换、仁王盾免疫判定）
##   打出闪：杀被抵消（含八卦阵的「视为打出闪」判定）→ 青龙偃月刀可继续使用一张杀 /
##           贯石斧可弃两张牌令此杀依然造成伤害
##
## 本帧不实现的边界（登记为规格缺口而非默认行为）：
##   方天画戟「若此为你最后的手牌，可额外指定至多两个目标」——目标数在声明阶段已冻结，
##   额外指定属未定义的重新指定流程（见 F3 规格缺口清单 GAP-F3-008）。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const JudgmentFrameScript = preload("res://src/rules/settlement/judgment_frame.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")

const STEP_START := 0
const STEP_TARGET_CONFIRMED := 1
const STEP_ASK_DODGE := 2
const STEP_RESOLVE_RESPONSE := 3
const STEP_DODGE_JUDGMENT := 4
const STEP_DODGE_EFFECT := 5
const STEP_NEXT_TARGET := 6
const STEP_DONE := 7

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.SLASH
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

## 本帧当前正在等待答复的效果选择帧（雌雄双股剑／八卦阵／青龙偃月刀／贯石斧）。
## 效果选择帧把答复写进自己的 local["decision"]，且子帧结束时会先弹栈、之后父帧才被推进，
## 因此父帧必须持有子帧对象引用，不能靠 host.stack.find() 在弹栈后取回（会得到 null）。
var _await_choice_frame: RefCounted = null
## 八卦阵判定帧（判定结束后已弹栈；保留引用以便读取 judgment_result()）。
var _baguazhen_judgment_frame: RefCounted = null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))
	if processing_card_ids.is_empty() and int(local.get("card_id", -1)) >= 0:
		processing_card_ids = [int(local.get("card_id", -1))]


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_START:
			return "SLASH_START"
		STEP_TARGET_CONFIRMED:
			return "SLASH_TARGET_CONFIRMED"
		STEP_ASK_DODGE:
			return "SLASH_ASK_DODGE"
		STEP_RESOLVE_RESPONSE:
			return "SLASH_RESOLVE_DODGE"
		STEP_DODGE_JUDGMENT:
			return "SLASH_DODGE_JUDGMENT"
		STEP_DODGE_EFFECT:
			return "SLASH_DODGE_EFFECT"
		STEP_NEXT_TARGET:
			return "SLASH_NEXT_TARGET"
		_:
			return "SLASH_DONE"


func slash_card_id() -> int:
	return int(local.get("card_id", -1))


## 当前结算的目标席位；越界返回 -1。
func current_target_seat_id() -> int:
	if target_cursor < 0 or target_cursor >= target_seat_ids.size():
		return -1
	return int(target_seat_ids[target_cursor])


func current_target_player() -> RefCounted:
	return host.store.player(current_target_seat_id())


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# B 14.4 / A 2.3：终局后停止后续牌效——不再询问后续目标、不再造成伤害。
	if host.is_finished_session() or host.is_lord_dead():
		done = true
		result_code = &"slash_cancelled_after_finish"
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_START:
			return _step_start()
		STEP_TARGET_CONFIRMED:
			return _step_target_confirmed()
		STEP_ASK_DODGE:
			return _step_ask_dodge()
		STEP_RESOLVE_RESPONSE:
			return _step_resolve()
		STEP_DODGE_JUDGMENT:
			return _step_dodge_judgment()
		STEP_DODGE_EFFECT:
			return _step_dodge_effect()
		STEP_NEXT_TARGET:
			target_cursor += 1
			local.erase("wushuang_dodges")
			local.erase("dodge_asked")
			local.erase("baguazhen_asked")
			local.erase("ignore_armor")
			local.erase("confirmed_target_cursor")
			step_cursor = STEP_TARGET_CONFIRMED
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 起始：记录杀伤属性（普通 / 火 / 雷；A 3.2）。
func _step_start() -> RefCounted:
	var instance: RefCounted = host.store.card(slash_card_id())
	var definition: RefCounted = host.catalog.definition(instance.definition_id) if instance != null else null
	local["damage_attribute"] = CardEnums.DamageAttribute.NORMAL
	if definition != null:
		local["damage_attribute"] = int(definition.damage_attribute)
	# 朱雀羽扇：把一张普通杀当火焰杀使用（A 3.5.1）。属性由使用帧在声明阶段选择后传入。
	if local.has("damage_attribute_override"):
		local["damage_attribute"] = int(local["damage_attribute_override"])
	local["slash_definition_id"] = String(instance.definition_id) if instance != null else ""
	host.log_event(EventJournalScript.EVENT_SLASH_STARTED, {
		"card_id": slash_card_id(),
		"source_seat_id": source_seat_id,
		"targets": Array(target_seat_ids),
		"damage_attribute": int(local["damage_attribute"]),
	})
	step_cursor = STEP_TARGET_CONFIRMED
	if not local.get("played_slash", false):
		host.wushuai.on_targets(host, self, target_seat_ids, true)
	return StepResultScript.make_ok()


# ============================================================
# TARGET_CONFIRMED：使用杀指定目标后（A 3.5.1 雌雄双股剑 / 青釭剑；B 第 7 章时机）
# ============================================================

func _step_target_confirmed() -> RefCounted:
	if local.get("wu_invalid", false):
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var target := current_target_seat_id()
	if target < 0:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var target_player := current_target_player()
	if not local.get("mingbai", false) and host.fairy.prevent(host, target, source_seat_id, "card", "slash"):
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	if target_player == null or not target_player.alive:
		# 已阵亡角色不再参与任何结算（A 2.9）。
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	# 本目标的 TARGET_CONFIRMED 只处理一次：若已压入子帧（雌雄双股剑的选择），先等它完成。
	if int(local.get("confirmed_target_cursor", -1)) == target_cursor and not host.top_frame_is(self):
		return StepResultScript.make_ok()
	local["confirmed_target_cursor"] = target_cursor
	if local.get("qihai_ignore_armor", false) or host.longgong.has_skill(host, source_seat_id, "longya") or host.fairy.has_skill(host, source_seat_id, "jianmei"): local["ignore_armor"] = true
	var source: RefCounted = host.store.player(source_seat_id)
	if source != null and source.alive and not local.get("played_slash", false):
		var weapon: StringName = host.rules_query().weapon_definition_id(source_seat_id)
		match String(weapon):
			"cixiongshuanggujian":
				# 你使用杀指定一名异性角色为目标后，可令其选择：弃置一张手牌，或令你摸一张牌。
				# F4-A（A 3.5.1 / B 15.4 DEF-03）：先询问使用者是否发动，发动后再询问目标。
				if _request_dual_sword_source_confirm(target):
					return StepResultScript.make_ok()
			"qinggangjian":
				# 锁定技：你使用杀指定目标后，无视其防具。
				local["ignore_armor"] = true
				host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
					"seat_id": source_seat_id,
					"action": "qinggangjian_ignore_armor",
					"target_seat_id": target,
					"timing": "TARGET_CONFIRMED",
				})
			_:
				pass
	step_cursor = STEP_ASK_DODGE
	return StepResultScript.make_ok()


## 雌雄双股剑第一级：先向**使用者**发 CONFIRM_SKILL（可不发动；B v1.3.2 15.4 / A 3.5.1）。
## 不发动时不得向目标发任何询问；答复必须显式给出选项，不接受伪造 pass。
## 请求令牌与第二级（目标二选一）各自独立。
func _request_dual_sword_source_confirm(target_seat_id: int) -> bool:
	var source: RefCounted = host.store.player(source_seat_id)
	var target: RefCounted = host.store.player(target_seat_id)
	if source == null or target == null:
		return false
	if source.gender == 0 or target.gender == 0 or source.gender == target.gender:
		return false
	var context := {
		"reason": "cixiongshuangguijian_confirm",
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id,
		"card_id": slash_card_id(),
		"skill_id": "cixiongshuanggujian",
		"stage": "source_confirm",
	}
	var frame: RefCounted = host.kernel_new_choice_frame(
		source_seat_id,
		F2Enums.ChoiceKind.CONFIRM_SKILL,
		["activate_cixiong_shuang_gu_jian", "decline"],
		false,
		context
	)
	local["dual_sword_confirm_frame_id"] = int(frame.frame_id)
	_await_choice_frame = frame
	step_cursor = STEP_RESOLVE_RESPONSE
	local["awaiting"] = "cixiong_source_confirm"
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "cixiongshuangguijian_confirm_ask",
		"target_seat_id": target_seat_id,
		"card_id": slash_card_id(),
		"can_pass": false,
		"timing": "TARGET_CONFIRMED",
	})
	return true


## 消费使用者的发动／不发动选择：不发动则跳过目标询问，直接进入闪响应。
func _resolve_dual_sword_confirm() -> RefCounted:
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("decision")
	local.erase("awaiting")
	var option := str(decision.get("option", ""))
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "cixiongshuangguijian_confirm_answer",
		"target_seat_id": current_target_seat_id(),
		"option": option,
		"activated": option == "activate_cixiong_shuang_gu_jian",
		"card_id": slash_card_id(),
	})
	if option != "activate_cixiong_shuang_gu_jian":
		# 不发动：不向目标发任何询问（A 3.5.1「可不发动」）。
		step_cursor = STEP_ASK_DODGE
		return StepResultScript.make_ok()
	_request_dual_sword_choice(current_target_seat_id())
	return StepResultScript.make_ok()


## 雌雄双股剑第二级：目标二选一（弃一张手牌，或令使用者摸一张牌）。压入选择帧。
## 候选生成（A 3.5.1）：目标没有手牌时「弃置一张手牌」不可行，该选项不得进入候选，
## 否则空弃牌会免去「令使用者摸一张牌」的代价（AUD-F3-Q02）。
## B v1.3.2 15.4 DEF-03：`can_pass=false`，拒绝伪造 pass 与空选项；
## 「明确放弃弃牌」只能显式提交 let_source_draw_one，不生成 pass 或空提交。
## 请求上下文携带数据化附加条件 `option_requirements`，由内核在提交阶段用同一条件复核。
func _request_dual_sword_choice(target_seat_id: int) -> bool:
	var source: RefCounted = host.store.player(source_seat_id)
	var target: RefCounted = host.store.player(target_seat_id)
	if source == null or target == null:
		return false
	if source.gender == 0 or target.gender == 0 or source.gender == target.gender:
		return false
	var context := {
		"reason": "cixiongshuangguijian_choice",
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id,
		"card_id": slash_card_id(),
		"option_requirements": {
			"discard_one_card": {"seat_id": target_seat_id, "hand_min": 1},
		},
	}
	var options: Array = host.feasible_options(
		context, ["discard_one_card", "let_source_draw_one"]
	)
	if host.jiantian.discard_candidates(host, host.zones.cards_in(target.hand_zone_id)).is_empty(): options.erase("discard_one_card")
	var frame: RefCounted = host.kernel_new_choice_frame(
		target_seat_id,
		F2Enums.ChoiceKind.CHOOSE_OPTION,
		options,
		false,
		context
	)
	local["dual_sword_frame_id"] = int(frame.frame_id)
	_await_choice_frame = frame
	step_cursor = STEP_RESOLVE_RESPONSE
	local["awaiting"] = "cixiongshuanggujian"
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "cixiongshuanggujian_ask",
		"target_seat_id": target_seat_id,
		"target_hand_count": host.hand_count(target_seat_id),
		"options": Array(options),
		"timing": "TARGET_CONFIRMED",
	})
	return true


# ============================================================
# 询问闪（A 2.6 / 3.2）
# ============================================================

func _step_ask_dodge() -> RefCounted:
	var target_seat_id := current_target_seat_id()
	var target := current_target_player()
	if target == null or not target.alive:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	# 藤甲（A 3.5.2）：普通杀对你无效，必须在发布闪请求之前结束此目标的牌效。
	# 此时已处理指定目标后的武器效果，且属性已包含朱雀羽扇的声明转换。
	if not bool(local.get("mingbai", false)) and not bool(local.get("ignore_armor", false)) \
			and host.rules_query().armor_definition_id(target_seat_id) == &"tengjia" \
			and int(local.get("damage_attribute", CardEnums.DamageAttribute.NORMAL)) == CardEnums.DamageAttribute.NORMAL:
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id,
			"action": "tengjia_immune_normal_slash",
			"source_seat_id": source_seat_id,
			"target_seat_id": target_seat_id,
			"card_id": slash_card_id(),
			"armor": "tengjia",
			"timing": "SLASH_ASK_DODGE",
		})
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	if local.get("mingbai", false): return _apply_slash_damage("mingbai")
	if local.get("unrespondable", false): return _apply_slash_damage("hunya")
	# 八卦阵（A 3.5.2）：当你需要使用或打出一张闪时，可进行判定；若为红色，视为你使用或打出了
	# 一张闪。每次需要闪时只询问一次（baguazhen_asked 在本次目标内保持）。
	if _baguazhen_available(target_seat_id) and not bool(local.get("baguazhen_asked", false)):
		local["baguazhen_asked"] = true
		var baguazhen_frame: RefCounted = host.kernel_new_choice_frame(
			target_seat_id, F2Enums.ChoiceKind.CHOOSE_OPTION,
			["use_baguazhen", "decline"], true,
			{
				"reason": "baguazhen_confirm",
				"source_seat_id": source_seat_id,
				"target_seat_id": target_seat_id,
				"card_id": slash_card_id(),
			}
		)
		_await_choice_frame = baguazhen_frame
		local["baguazhen_confirm_frame_id"] = int(baguazhen_frame.frame_id)
		local["awaiting"] = "baguazhen_confirm"
		step_cursor = STEP_RESOLVE_RESPONSE
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id,
			"action": "baguazhen_ask",
			"source_seat_id": source_seat_id,
			"card_id": slash_card_id(),
		})
		return StepResultScript.make_ok()
	var candidates: Array = host.action_validator().response_card_candidates(target_seat_id, &"shan")
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = target_seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = true
	request.context = {
		"need": "shan",
		"reason": "slash_target_response",
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id,
		"card_id": slash_card_id(),
		"armor_ignored": bool(local.get("ignore_armor", false)),
		"required_responses": 2 if host.fairy.has_skill(host, source_seat_id, "wushuang") else 1,
		"completed_responses": int(local.get("wushuang_dodges", 0)),
	}
	host.publish_request(self, request)
	local["dodge_asked"] = true
	local["dodge_request_seq"] = int(request.seq)
	step_cursor = STEP_RESOLVE_RESPONSE
	local["awaiting"] = "dodge"
	return StepResultScript.make_input(request)


## 八卦阵是否可用：防具为八卦阵，且本次杀未无视防具（青釭剑）。
func _baguazhen_available(seat_id: int) -> bool:
	if bool(local.get("ignore_armor", false)):
		return false
	return host.rules_query().armor_definition_id(seat_id) == &"baguazhen"


## 本帧等待的效果选择帧是否仍在结算中（尚未结束）。
func _awaiting_choice_running() -> bool:
	return _await_choice_frame != null and not _await_choice_frame.done


## 取等待中的效果选择帧的答复（子帧结束后可用；未结束时返回空字典）。
func _awaited_choice_decision() -> Dictionary:
	if _await_choice_frame == null:
		return {}
	return _await_choice_frame.decision()


## 按答复分支（含雌雄双股剑的选择、闪、八卦阵、青龙偃月刀、贯石斧）。
func _step_resolve() -> RefCounted:
	var awaiting := str(local.get("awaiting", "dodge"))
	match awaiting:
		"cixiong_source_confirm":
			return _resolve_dual_sword_confirm()
		"cixiongshuanggujian":
			return _resolve_dual_sword()
		"baguazhen_confirm":
			return _resolve_baguazhen_confirm()
		"qinglong_continue":
			return _resolve_qinglong()
		"guanshi_confirm":
			return _resolve_guanshi()
		_:
			return _resolve_dodge()


## 消费「闪」答复：空选择 → 伤害；选择 → 落实为打出闪。
func _resolve_dodge() -> RefCounted:
	var target_seat_id := current_target_seat_id()
	var decision: Dictionary = local.get("decision", {})
	local.erase("decision")
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		if not local.erase("anxu_checked"):
			host.wushuai.missed(host, target_seat_id, source_seat_id)
			if not host.top_frame_is(self):
				local["anxu_checked"] = true
				return StepResultScript.make_ok()
		return _apply_slash_damage("no_dodge")
	var dodge_card_id := int(card_ids[0])
	return _play_dodge(dodge_card_id)


## 打出闪（A 2.6：打出的牌进入处理区，结算后进入弃牌堆）。
func _play_dodge(dodge_card_id: int) -> RefCounted:
	var target_seat_id := current_target_seat_id()
	var target := current_target_player()
	if target == null:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var problem: String = host.action_validator().validate_play(target_seat_id, dodge_card_id, &"shan")
	if problem != "":
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": target_seat_id,
			"reason": problem,
			"error_code": "DODGE_REJECTED",
		})
		host.consume_pending_request()
		step_cursor = STEP_ASK_DODGE
		return StepResultScript.make_ok()
	var move: RefCounted = host.play_card(dodge_card_id, target_seat_id, &"card_play", {
		"need": "shan",
		"against_card_id": slash_card_id(),
		"source_seat_id": source_seat_id,
	})
	if not move.ok:
		host.consume_pending_request()
		step_cursor = STEP_ASK_DODGE
		return StepResultScript.make_ok()
	host.send_to_discard([dodge_card_id], &"card_played_finished", {"seat_id": target_seat_id})
	host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
		"seat_id": target_seat_id,
		"card_id": dodge_card_id,
		"definition_id": "shan",
		"need": "shan",
		"against_card_id": slash_card_id(),
		"source_seat_id": source_seat_id,
	})
	if host.wushuai.marked(host, target_seat_id, dodge_card_id):
		return _apply_slash_damage("invalid_dodge")
	if _needs_second_dodge(): return StepResultScript.make_ok()
	host.log_event(EventJournalScript.EVENT_SLASH_DODGED, {
		"seat_id": target_seat_id,
		"source_seat_id": source_seat_id,
		"card_id": slash_card_id(),
		"dodge_card_id": dodge_card_id,
	})
	return _after_slash_dodged(target_seat_id)


# ============================================================
# 闪被抵消后的插入处理（A 3.5.1 青龙偃月刀 / 贯石斧；B 第 7 章 AFTER_SLASH_DODGED）
# ============================================================

func _needs_second_dodge() -> bool:
	if not host.fairy.has_skill(host, source_seat_id, "wushuang"): return false
	local["wushuang_dodges"] = int(local.get("wushuang_dodges", 0)) + 1
	if int(local.wushuang_dodges) >= 2: return false
	local.erase("baguazhen_asked")
	local.erase("decision")
	step_cursor = STEP_ASK_DODGE
	return true


func _after_slash_dodged(target_seat_id: int) -> RefCounted:
	if local.get("played_slash", false):
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var source: RefCounted = host.store.player(source_seat_id)
	if source == null or not source.alive:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var weapon: StringName = host.rules_query().weapon_definition_id(source_seat_id)
	match String(weapon):
		"qinglongyanyuedao":
			if host.fairy.has_skill(host, source_seat_id, "boqing_quanjian") and host.state.turn.turn_seat_id == source_seat_id and host.slash_used_this_turn() >= 5:
				step_cursor = STEP_NEXT_TARGET
				return StepResultScript.make_ok()
			# 你使用杀被闪抵消后，可对其继续使用一张杀。
			var candidates: Array = host.action_validator().response_card_candidates(source_seat_id, &"sha")
			if candidates.is_empty():
				step_cursor = STEP_NEXT_TARGET
				return StepResultScript.make_ok()
			var qinglong_frame: RefCounted = host.kernel_new_choice_frame(
				source_seat_id, F2Enums.ChoiceKind.CHOOSE_CARDS, [], true,
				{
					"reason": "qinglong_continue_slash",
					"card_candidates": candidates,
					"target_seat_id": target_seat_id,
					"card_id": slash_card_id(),
				}
			)
			_await_choice_frame = qinglong_frame
			local["qinglong_frame_id"] = int(qinglong_frame.frame_id)
			local["awaiting"] = "qinglong_continue"
			local["qinglong_target_seat_id"] = target_seat_id
			step_cursor = STEP_RESOLVE_RESPONSE
			return StepResultScript.make_ok()
		"guanshifu":
			# 你使用杀被闪抵消后，可弃置两张牌，令此杀依然造成伤害。
			var discardable: Array = []
			discardable.append_array(host.zones.cards_in(source.hand_zone_id))
			discardable.append_array(host.zones.cards_in(source.equipment_zone_id))
			discardable.append_array(host.zones.cards_in(source.treasure_zone_id))
			discardable = host.jiantian.discard_candidates(host, discardable)
			discardable.sort()
			if discardable.size() < 2:
				step_cursor = STEP_NEXT_TARGET
				return StepResultScript.make_ok()
			var guanshi_frame: RefCounted = host.kernel_new_choice_frame(
				source_seat_id, F2Enums.ChoiceKind.CHOOSE_CARDS, [], true,
				{
					"reason": "guanshifu_discard_two",
					"card_candidates": discardable,
					"min_count": 2,
					"max_count": 2,
					"target_seat_id": target_seat_id,
					"card_id": slash_card_id(),
				}
			)
			_await_choice_frame = guanshi_frame
			local["guanshi_frame_id"] = int(guanshi_frame.frame_id)
			local["awaiting"] = "guanshi_confirm"
			local["guanshi_target_seat_id"] = target_seat_id
			step_cursor = STEP_RESOLVE_RESPONSE
			return StepResultScript.make_ok()
		_:
			step_cursor = STEP_NEXT_TARGET
			return StepResultScript.make_ok()


## 青龙偃月刀：继续使用一张杀（对同一目标；该杀走标准杀与闪响应）。
func _resolve_qinglong() -> RefCounted:
	# 子帧（继续使用杀的选择）仍在结算中：原地等待，不提前推进目标（A 2.12 后进先出）。
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("awaiting")
	local.erase("decision")
	var target_seat_id := int(local.get("qinglong_target_seat_id", -1))
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var new_slash_id := int(card_ids[0])
	var move: RefCounted = host.play_card(new_slash_id, source_seat_id, &"card_play", {
		"need": "sha",
		"against_card_id": slash_card_id(),
		"reason": "qinglongyanyuedao",
	})
	if not move.ok:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	host.wushuai.note_slash(host, source_seat_id, new_slash_id)
	if host.wushuai.marked(host, source_seat_id, new_slash_id):
		host.send_to_discard([new_slash_id], &"card_played_finished")
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	host.consume_pending_request()
	# 内层杀作为新的杀结算帧压入栈顶：本帧不是栈顶，直到内层杀完整结算并弹栈后才会被再次推进，
	# 因此此处直接指向「下一个目标」即可保证「先完整结算内层杀，再回到本帧推进目标」。
	var inner_frame: RefCounted = host.new_slash_frame(source_seat_id, [target_seat_id], new_slash_id, {"unrespondable": host.qinbaisheng.consume_use(host, source_seat_id)})
	host.boqing.used_slash(host, source_seat_id)
	local["qinglong_inner_frame_id"] = int(inner_frame.frame_id)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "qinglongyanyuedao_continue_slash",
		"card_id": new_slash_id,
		"target_seat_id": target_seat_id,
		"timing": "AFTER_SLASH_DODGED",
	})
	step_cursor = STEP_NEXT_TARGET
	return StepResultScript.make_ok()


## 贯石斧：弃置两张牌令此杀依然造成伤害（A 3.5.1）。
func _resolve_guanshi() -> RefCounted:
	# 子帧（弃两张牌的选择）仍在结算中：原地等待。
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("awaiting")
	local.erase("decision")
	var target_seat_id := int(local.get("guanshi_target_seat_id", -1))
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.size() != 2:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var source: RefCounted = host.store.player(source_seat_id)
	var movable: Array = []
	for value in card_ids:
		var card_id := int(value)
		var instance: RefCounted = host.store.card(card_id)
		if instance == null:
			continue
		if instance.current_zone_id == source.hand_zone_id \
				or instance.current_zone_id == source.equipment_zone_id \
				or instance.current_zone_id == source.treasure_zone_id:
			movable.append(card_id)
	if movable.size() != 2:
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	host.consume_pending_request()
	host.send_to_discard(movable, &"guanshifu_discard", {
		"seat_id": source_seat_id, "target_seat_id": target_seat_id,
	})
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "guanshifu_force_damage",
		"card_ids": movable,
		"target_seat_id": target_seat_id,
		"timing": "AFTER_SLASH_DODGED",
	})
	return _apply_slash_damage("guanshifu")


# ============================================================
# 雌雄双股剑的答复与八卦阵
# ============================================================

func _resolve_dual_sword() -> RefCounted:
	# 子帧（二选一）仍在结算中：原地等待。
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("decision")
	local.erase("awaiting")
	var option := str(decision.get("option", ""))
	var target_seat_id := current_target_seat_id()
	if option == "discard_one_card":
		# 目标弃置一张手牌；压入选择帧由目标自己选。
		var target := current_target_player()
		var candidates: Array = host.zones.cards_in(target.hand_zone_id)
		candidates = host.jiantian.discard_candidates(host, candidates)
		if candidates.is_empty():
			# 最后防线：候选生成与提交校验都已禁止无手牌目标选择「弃置一张手牌」
			# （AUD-F3-Q02），因此本分支不应可达。若仍到达，绝不静默跳过代价，
			# 改按唯一可行的另一分支（令使用者摸一张牌）结算并留痕。
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": source_seat_id,
				"action": "cixiongshuangguijian_empty_discard_rejected",
				"target_seat_id": target_seat_id,
				"fallback": "let_source_draw_one",
				"timing": "TARGET_CONFIRMED",
			})
			return _dual_sword_source_draw()
		var discard_frame: RefCounted = host.kernel_new_choice_frame(
			target_seat_id, F2Enums.ChoiceKind.CHOOSE_CARDS, [], false,
			{
				"reason": "cixiongshuangguijian_discard",
				"card_candidates": candidates,
				"min_count": 1,
				"max_count": 1,
				"source_seat_id": source_seat_id,
				"card_id": slash_card_id(),
			}
		)
		_await_choice_frame = discard_frame
		local["awaiting"] = "cixiongshuanggujian_discard"
		step_cursor = STEP_DODGE_EFFECT
		return StepResultScript.make_ok()
	# 令使用者摸一张牌。
	return _dual_sword_source_draw()


## 雌雄双股剑的另一分支：令使用者摸一张牌（A 3.5.1）。
func _dual_sword_source_draw() -> RefCounted:
	var draw: RefCounted = host.zones.draw_cards(source_seat_id, 1, &"cixiongshuangguijian_draw")
	host.log_event(EventJournalScript.EVENT_CARDS_DRAWN, {
		"seat_id": source_seat_id,
		"requested": 1,
		"count": draw.drawn_card_ids.size(),
		"card_ids": Array(draw.drawn_card_ids),
		"reason": "cixiongshuangguijian",
		"draw_summary": true,
	})
	step_cursor = STEP_ASK_DODGE
	return StepResultScript.make_ok()


func _resolve_baguazhen_confirm() -> RefCounted:
	# 子帧（是否发动八卦阵）仍在结算中：原地等待。
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("decision")
	local.erase("awaiting")
	if bool(decision.get("pass", false)) or str(decision.get("option", "")) == "decline":
		step_cursor = STEP_ASK_DODGE
		return StepResultScript.make_ok()
	var frame: RefCounted = JudgmentFrameScript.new()
	frame.source_seat_id = current_target_seat_id()
	frame.target_seat_ids = [current_target_seat_id()]
	frame.local["judged_seat_id"] = current_target_seat_id()
	frame.local["reason"] = "baguazhen"
	frame.local["need_rank"] = false
	# Preserve the public judgment origin for live display, result events and load.
	for card_id in host.rules_query().equipment_card_ids(current_target_seat_id()):
		if host.store.card(card_id).definition_id == &"baguazhen":
			frame.local["card_id"] = card_id
			break
	host.push_frame(frame)
	_baguazhen_judgment_frame = frame
	local["baguazhen_judgment_frame_id"] = int(frame.frame_id)
	step_cursor = STEP_DODGE_JUDGMENT
	return StepResultScript.make_ok()


## step 3 尾部：雌雄双股剑「弃置一张手牌」的答复。
func _step_dodge_effect() -> RefCounted:
	if _awaiting_choice_running():
		return StepResultScript.make_ok()
	var decision: Dictionary = _awaited_choice_decision()
	local.erase("decision")
	local.erase("awaiting")
	var card_ids: Array = decision.get("card_ids", [])
	if not card_ids.is_empty():
		host.send_to_discard(card_ids, &"cixiongshuangguijian_discard", {
			"seat_id": current_target_seat_id(),
			"source_seat_id": source_seat_id,
		})
	step_cursor = STEP_ASK_DODGE
	return StepResultScript.make_ok()


## 八卦阵判定：红色 → 视为打出了一张闪（A 3.5.2）。
func _step_dodge_judgment() -> RefCounted:
	# 判定帧结束后会被内核弹栈；本帧持有对象引用，弹栈后仍能读取判定结果。
	var frame: RefCounted = _baguazhen_judgment_frame
	if frame == null:
		return StepResultScript.make_error(&"NO_JUDGMENT", "八卦阵判定帧缺失")
	if not frame.done:
		return StepResultScript.make_ok()
	var judgment: Dictionary = frame.judgment_result()
	# F4-A（A v1.9 2.10 P-008 / T44）：判定无结果时八卦阵**不获得虚拟闪**，
	# 也不产生判定时机，继续原来的合法闪响应流程，不产生任何移牌。
	if str(judgment.get("status", "RESULT")) == "NO_RESULT":
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": current_target_seat_id(),
			"action": "baguazhen_judgment_no_result",
			"status": "NO_RESULT",
			"reason": str(judgment.get("reason", "")),
			"virtual_dodge": false,
			"card_id": slash_card_id(),
			"note": "判定无结果：八卦阵不视为闪，继续正常闪响应（A v1.9 2.10）",
		})
		step_cursor = STEP_ASK_DODGE
		return StepResultScript.make_ok()
	var suit := int(judgment.get("suit", CardEnums.SUIT_NONE))
	var is_red: bool = suit == CardEnums.Suit.HEART or suit == CardEnums.Suit.DIAMOND
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": current_target_seat_id(),
		"action": "baguazhen_judgment",
		"judged_suit": suit,
		"judged_rank": int(judgment.get("rank", CardEnums.RANK_NONE)),
		"is_red": is_red,
		"card_id": slash_card_id(),
	})
	if is_red:
		# 视为使用或打出了一张闪：该杀被抵消，不产生伤害。
		host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
			"seat_id": current_target_seat_id(),
			"card_id": -1,
			"definition_id": "shan",
			"need": "shan",
			"against_card_id": slash_card_id(),
			"source_seat_id": source_seat_id,
			"virtual": true,
			"cause": "baguazhen",
		})
		if _needs_second_dodge(): return StepResultScript.make_ok()
		host.log_event(EventJournalScript.EVENT_SLASH_DODGED, {
			"seat_id": current_target_seat_id(),
			"source_seat_id": source_seat_id,
			"card_id": slash_card_id(),
			"dodge_card_id": -1,
			"cause": "baguazhen",
		})
		return _after_slash_dodged(current_target_seat_id())
	step_cursor = STEP_ASK_DODGE
	return StepResultScript.make_ok()


# ============================================================
# 伤害：由 DamageFrame 统一处理（酒增伤、古锭刀、藤甲、白银狮子、铁索传导都在那里）
# ============================================================

func _apply_slash_damage(cause: String) -> RefCounted:
	var target_seat_id := current_target_seat_id()
	# 基础伤害为 1；酒增伤与古锭刀加伤由伤害帧在「造成伤害时」统一计算
	# （A v1.8 3.2 酒 / A 3.5.1 古锭刀），此处只把上下文交给伤害帧。
	var amount := 1 + int(local.get("quanjian_bonus", 0)) + int(local.get("qihai_bonus", 0))
	# 古锭刀：锁定技，你使用杀造成伤害时，若目标没有手牌，此伤害加 1（A 3.5.1）。
	var source: RefCounted = host.store.player(source_seat_id)
	if source != null and source.alive:
		if not local.get("played_slash", false) and host.rules_query().weapon_definition_id(source_seat_id) == &"gudingdao" \
				and host.hand_count(target_seat_id) == 0:
			amount += 1
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": source_seat_id,
				"action": "gudingdao_bonus",
				"target_seat_id": target_seat_id,
				"amount": amount,
			})
	var attribute := int(local.get("damage_attribute", CardEnums.DamageAttribute.NORMAL))
	# 朱雀羽扇：你可将一张普通杀当火焰杀使用（A 3.5.1）——属性由使用帧在声明阶段选择后传入。
	# 青釭剑：锁定技，你使用杀指定目标后，无视其防具（A 3.5.1）——伤害帧据此跳过防具修正。
	var ignore_armor_flag: bool = bool(local.get("ignore_armor", false))
	host.start_damage(source_seat_id, target_seat_id, amount, attribute, &"slash", slash_card_id())
	if host.stack.top() != null and host.stack.top().kind_token() == "DAMAGE":
		# 把本次杀的上下文交给伤害帧（无视防具影响防具修正；酒增伤由伤害帧累加）。
		host.stack.top().local["ignore_armor"] = ignore_armor_flag
		if local.has("quanjian_frame_id"): host.stack.top().local["quanjian_frame_id"] = int(local.quanjian_frame_id)
		if local.has("qihai_frame_id"): host.stack.top().local["qihai_frame_id"] = int(local.qihai_frame_id)
		if int(local.get("wine_boost", 0)) > 0:
			host.stack.top().local["wine_boost"] = int(local.get("wine_boost", 0))
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "slash_damage_started",
		"target_seat_id": target_seat_id,
		"amount": amount,
		"wine_boost": int(local.get("wine_boost", 0)),
		"attribute": attribute,
		"cause": cause,
		"card_id": slash_card_id(),
		"ignore_armor": ignore_armor_flag,
	})
	step_cursor = STEP_NEXT_TARGET
	return StepResultScript.make_ok()


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var incoming_seq: int = int(decision_input.get("request_seq", -1))
	var current_seq: int = int(local.get("dodge_request_seq", -2))
	if str(local.get("awaiting", "")) == "dodge" and incoming_seq != current_seq:
		return StepResultScript.make_ok()
	local["decision"] = decision_input.duplicate(true)
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	local.erase("decision")
	if step_cursor == STEP_RESOLVE_RESPONSE and str(local.get("awaiting", "")) == "dodge":
		step_cursor = STEP_ASK_DODGE


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": slash_card_id(),
		"target_seat_ids": Array(target_seat_ids),
		"target_cursor": target_cursor,
		"current_target_seat_id": current_target_seat_id(),
		"damage_attribute": int(local.get("damage_attribute", CardEnums.DamageAttribute.NORMAL)),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
