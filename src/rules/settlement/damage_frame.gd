## 伤害结算帧（DamageFrame）—— A v1.8 2.8 的伤害结算流程 + F3 防具与铁索传导。
##
## 依据：A v1.8 2.8：
##       1 确定：伤害来源、受伤角色、伤害数值、伤害属性；
##       2 时机「造成伤害时」：技能可修改数值或防止伤害；若伤害被完全防止，流程终止，不进入第 3 步；
##       3 时机「受到伤害时」：受伤方技能可介入；
##       4 实际扣减体力（体力值减去伤害数值）；
##       5 时机「受到伤害后」：触发奸雄类、反馈类、刚烈类、遗计类技能（技能系统属后续批次）；
##       6 若体力值不大于 0，进入濒死流程（见 2.9）。
##       另：一次伤害只触发一次「受到伤害后」；伤害来源可以是「无来源」。
##       2.11（横置／铁索：当横置角色受到属性伤害后，伤害结算完毕时该角色重置，并对所有其他
##       横置角色依次造成同来源、同属性、同数值的伤害，后者再各自重置）、
##       3.5.2（防具：藤甲「南蛮入侵、万箭齐发与普通杀对你无效；你受到火焰伤害时此伤害加 1」、
##       仁王盾「黑色的杀对你无效」、白银狮子「你受到伤害时若伤害值大于 1，防止多余的伤害」）、
##       2.13 第 13 问（伤害被完全防止不会触发受到伤害后）、第 14 问（铁索传导的伤害来源与原伤害相同）、
##       B v1.2 第 7 章（BEFORE_CAUSE_DAMAGE / BEFORE_RECEIVE_DAMAGE / AFTER_RECEIVE_DAMAGE 时机）
##
## 步骤（与 STEP_* 常量一一对应）：
##   step 0：BEFORE_CAUSE_DAMAGE（造成伤害时：传导子帧可适用状态复查、加伤与防具修正、伤害防止）
##   step 1：AFTER_CAUSE_DAMAGE（占位，保持既有步骤编号）
##   step 2：BEFORE_RECEIVE_DAMAGE（受到伤害时）
##   step 3：DAMAGE_WEAPON_ALTERNATIVE（寒冰剑／麒麟弓的武器替代效果询问；可选）
##   step 4：实际扣减体力（并在**濒死与死亡清理之前**捕获传导资格与不可变上下文）
##   step 5：AFTER_RECEIVE_DAMAGE（受到伤害后，只触发一次）
##   step 6：若体力值不大于 0，压入濒死帧（插入结算，父帧游标保持不变）
##   step 7：属性伤害的铁索传导批次启动（本次伤害、濒死、救援与死亡全部完成后，若 RUNNING
##           则压入**一个**专属调度帧 ChainConductionFrame；本帧不自行逐个压入子帧）
##   step 8：完成
##
## 铁索传导的记录语义（P-009 / B v1.3.3 15.3；见 `_capture_chain_qualification` 与
## `_step_chain`）：
##   - 初始横置者**实际受到**火／雷属性伤害时（step 4 扣血生效后、进入濒死之前）就固化：
##     `chain_qualified`、`chain_origin_target_seat_id`、`chain_source_seat_id`、`chain_attribute`、
##     `chain_card_id` 与 `chain_base_amount`（= 最终实际扣血数值）。此后不再依据
##     `alive`、当前横置标记或死亡清理结果否定已经成立的资格（CONF-F4A-001／002）。
##   - 本帧**不再**收集待处理集合、不再预填任何「计划／完成」集合、也不再一次性压栈全体子帧：
##     一次只创建一个子伤害，实际顺序、检查游标、活动子帧与完成序列全部由
##     `ChainConductionFrame` 逐席推进并只记录真实进度（CHAIN-ARCH-05）。
##   - 本帧若是传导产生的子帧（`local` 带 `chain_origin_frame_id`，指向调度帧），只完成
##     「受传导者实际受伤后重置自身」且不再发起新一轮传导（A 2.11：不二次传导）。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const PickOneSupport = preload("res://src/rules/effects/pick_one_support.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_BEFORE_CAUSE := 0
const STEP_AFTER_CAUSE := 1
const STEP_BEFORE_RECEIVE := 2
const STEP_WEAPON_CHOICE := 3
const STEP_APPLY := 4
const STEP_AFTER_RECEIVE := 5
const STEP_DYING := 6
const STEP_CHAIN := 7
const STEP_DONE := 8

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.DAMAGE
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

## 本帧在「造成伤害时」为武器替代效果（寒冰剑／麒麟弓）压入的效果选择帧。
## 子帧结束时会先弹栈、之后本帧才被推进，因此必须持有子帧对象引用才能取回其答复。
var _weapon_choice_frame: RefCounted = null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_BEFORE_CAUSE:
			return "DAMAGE_BEFORE_CAUSE"
		STEP_AFTER_CAUSE:
			return "DAMAGE_AFTER_CAUSE"
		STEP_BEFORE_RECEIVE:
			return "DAMAGE_BEFORE_RECEIVE"
		STEP_WEAPON_CHOICE:
			return "DAMAGE_WEAPON_ALTERNATIVE"
		STEP_APPLY:
			return "DAMAGE_APPLY"
		STEP_AFTER_RECEIVE:
			return "DAMAGE_AFTER_RECEIVE"
		STEP_DYING:
			return "DAMAGE_CHECK_DYING"
		STEP_CHAIN:
			return "DAMAGE_CHAIN_CONDUCTION"
		_:
			return "DAMAGE_DONE"


func target_seat_id() -> int:
	if target_seat_ids.is_empty():
		return -1
	return int(target_seat_ids[0])


func amount() -> int:
	return int(local.get("amount", 0))


## 本次伤害的实际数值（「造成伤害时」的防具修正之后）。
func final_amount() -> int:
	return int(local.get("final_amount", amount()))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	if host.is_finished_session() or host.is_lord_dead():
		step_cursor = STEP_DONE
		done = true
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_BEFORE_CAUSE:
			return _step_before_cause()
		STEP_AFTER_CAUSE:
			step_cursor = STEP_BEFORE_RECEIVE
			return StepResultScript.make_ok()
		STEP_BEFORE_RECEIVE:
			return _step_before_receive()
		STEP_WEAPON_CHOICE:
			return _step_weapon_choice()
		STEP_APPLY:
			return _step_apply()
		STEP_AFTER_RECEIVE:
			return _step_after_receive()
		STEP_DYING:
			return _step_dying()
		STEP_CHAIN:
			return _step_chain()
		_:
			done = true
			return StepResultScript.make_ok()


## 把本子帧的真实结果交接给所属传导调度帧（幂等；只在全部检查完成后调用）。
## 覆盖两条完成路径：①子帧走到传导步骤（`_step_chain`）；②子帧在「造成伤害时」被完全
## 防止或因目标已阵亡／已不横置而结束（`_step_before_cause`）。两条路径都必须交接，
## 否则「完全防止」与「成功受伤」在调度帧的完成记录里没有区别（B v1.3.3 15.3）。
func _note_child_result_if_chain_child() -> void:
	if not local.has("chain_origin_frame_id"):
		return
	if bool(local.get("chain_child_result_noted", false)):
		return
	local["chain_child_result_noted"] = true
	host.note_chain_child_result(
		int(local.get("chain_origin_frame_id", -1)),
		int(local.get("hudao_original_target", target_seat_id())),
		int(local.get("applied_amount", -1)),
		bool(local.get("prevented", false)),
		frame_id
	)


## step 0：时机「造成伤害时」——防具免疫／加伤、伤害防止（A 2.8 第 2 步 / 3.5.2）。
func _step_before_cause() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	local["prevented"] = false
	local["final_amount"] = amount()
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	if not target.alive:
		# 已阵亡角色不再参与任何结算（A 2.9）。
		# 子帧完整性（诚实登记，不伪造受伤害结果）：传导子帧到达时目标已阵亡时，
		# 明确记录 applied_amount = 0 与 prevent_reason，使日志不把「未结算」表述成已受伤。
		local["prevented"] = true
		local["prevent_reason"] = "target_dead"
		local["applied_amount"] = 0
		if local.has("chain_origin_frame_id"):
			host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
				"source_seat_id": source_seat_id,
				"target_seat_id": target_seat_id(),
				"prevented": true,
				"prevent_reason": "target_dead",
				"applied_amount": 0,
				"chain_origin_frame_id": int(local.get("chain_origin_frame_id", -1)),
				"timing": "DAMAGE_PREVENTED",
			})
		_note_child_result_if_chain_child()
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# F4-A（B v1.3.3 15.3）：传导子帧在真正结算前重新检查可适用状态——
	# 若目标已不再横置（被其他效果重置），本次传导子伤害不发生、不重置、不阻断后续批次。
	if local.has("chain_origin_frame_id") and not target.has_flag(F2Enums.StateFlag.CHAINED):
		local["prevented"] = true
		local["prevent_reason"] = "chain_target_no_longer_chained"
		local["applied_amount"] = 0
		step_cursor = STEP_DONE
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"source_seat_id": source_seat_id,
			"target_seat_id": target_seat_id(),
			"prevented": true,
			"prevent_reason": "chain_target_no_longer_chained",
			"applied_amount": 0,
			"chain_origin_frame_id": int(local.get("chain_origin_frame_id", -1)),
			"timing": "DAMAGE_PREVENTED",
		})
		_note_child_result_if_chain_child()
		return StepResultScript.make_ok()
	local["health_before"] = target.health
	host.log_event(EventJournalScript.EVENT_DAMAGE_STARTED, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": amount(),
		"attribute": int(local.get("attribute", CardEnums.DamageAttribute.NONE)),
		"cause": str(local.get("cause", "")),
		"card_id": int(local.get("card_id", -1)),
		"timing": "BEFORE_CAUSE_DAMAGE",
	})
	_apply_damage_boosts()
	if host.longgong.has_skill(host, source_seat_id, "qizong"):
		local["final_amount"] = final_amount() + host.longgong.shang_count(host, source_seat_id)
	var effect_kind: String = str(local.get("effect_kind", "card"))
	var mingbai_forced: bool = host.jiantian.forced(host, int(local.get("card_id", -1)))
	if mingbai_forced:
		# 【命败】穿透仙命技（清贵光环／尊雅）时，在伤害结算处留下明确战况，
		# 让玩家看到本次伤害为何没有被仙命技防止，而不是误以为技能失效。
		var pierced: String = host.fairy.protection_skill(host, target_seat_id(), source_seat_id, effect_kind)
		if pierced != "":
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": target_seat_id(),
				"source_seat_id": source_seat_id,
				"action": "mingbai_pierced_fairy",
				"protection_skill": pierced,
				"effect_kind": effect_kind,
				"card_id": int(local.get("card_id", -1)),
			})
	elif host.fairy.prevent(host, target_seat_id(), source_seat_id, effect_kind, "damage"):
		local["prevented"] = true
		local["prevent_reason"] = "fairy_immunity"
	_apply_armor_modifiers(target)
	if bool(local.get("prevented", false)):
		# 伤害被完全防止：流程终止，不进入后续步骤，也不触发「受到伤害后」（A 2.13 第 13 问）。
		# 实际伤害数值在此显式置 0（而非留哨兵），使「完全防止」的完成记录与「尚未结算」
		# 可区分：调度帧的 chain_child_completed.applied_amount 记录真实为 0（B 15.3）。
		local["applied_amount"] = 0
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"source_seat_id": source_seat_id,
			"target_seat_id": target_seat_id(),
			"amount": amount(),
			"prevented": true,
			"prevent_reason": str(local.get("prevent_reason", "")),
			"timing": "DAMAGE_PREVENTED",
		})
		_note_child_result_if_chain_child()
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	step_cursor = STEP_AFTER_CAUSE
	return StepResultScript.make_ok()


## 「造成伤害时」的加伤修正（在防具修正之前）：
## 酒增伤（A v1.8 3.2：出牌阶段的酒令本回合下一张杀伤害 +1；由使用的杀在声明阶段消耗标记后传入）。
func _apply_damage_boosts() -> void:
	var wine_boost := int(local.get("wine_boost", 0))
	if wine_boost <= 0:
		return
	local["final_amount"] = final_amount() + wine_boost
	host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"action": "wine_damage_boost",
		"wine_boost": wine_boost,
		"amount_after": final_amount(),
		"timing": "BEFORE_CAUSE_DAMAGE",
	})


## 防具在「造成伤害时」的修正（A 3.5.2；类型与区域双重隔离，宝物牌不参与）。
## 青釭剑无视防具时（local["ignore_armor"]）跳过全部防具修正（A 3.5.1）。
func _apply_armor_modifiers(target: RefCounted) -> void:
	var force_hit: bool = host.jiantian.forced(host, int(local.get("card_id", -1)))
	if bool(local.get("ignore_armor", false)):
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"target_seat_id": target_seat_id(),
			"action": "armor_ignored",
			"weapon": "qinggangjian",
			"timing": "BEFORE_CAUSE_DAMAGE",
		})
		return
	var armor: StringName = host.rules_query().armor_definition_id(target_seat_id())
	if armor == &"":
		return
	var attribute := int(local.get("attribute", CardEnums.DamageAttribute.NORMAL))
	var cause := str(local.get("cause", ""))
	match String(armor):
		"tengjia":
			# 藤甲：南蛮入侵、万箭齐发与普通杀对你无效；你受到火焰伤害时，此伤害加 1。
			if not force_hit and (cause == "nanmanruqin" or cause == "wanjianqifa"):
				local["prevented"] = true
				local["prevent_reason"] = "tengjia_immune_trick"
				return
			if not force_hit and cause == "slash" and attribute == CardEnums.DamageAttribute.NORMAL:
				local["prevented"] = true
				local["prevent_reason"] = "tengjia_immune_normal_slash"
				return
			if attribute == CardEnums.DamageAttribute.FIRE:
				local["final_amount"] = final_amount() + 1
				host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
					"target_seat_id": target_seat_id(),
					"armor": "tengjia",
					"action": "fire_damage_bonus",
					"amount_after": final_amount(),
					"timing": "BEFORE_CAUSE_DAMAGE",
				})
		"renwangdun":
			# 仁王盾（EX，锁定技）：黑色的杀对你无效。
			if not force_hit and cause == "slash" and _slash_is_black():
				local["prevented"] = true
				local["prevent_reason"] = "renwangdun_immune_black_slash"
		"baiyinshizi":
			# 白银狮子（锁定技）：你受到伤害时，若伤害值大于 1，防止多余的伤害。
			if not force_hit and final_amount() > 1:
				host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
					"target_seat_id": target_seat_id(),
					"armor": "baiyinshizi",
					"action": "excess_damage_prevented",
					"amount_before": final_amount(),
					"amount_after": 1,
					"timing": "BEFORE_CAUSE_DAMAGE",
				})
				local["final_amount"] = 1
		_:
			pass


## 造成本次伤害的杀是否为黑色（仁王盾判定）。
## 杀的实体牌为黑色（黑桃 / 梅花）时视为黑色杀；无实体牌（技能造成的杀）时不免疫。
func _slash_is_black() -> bool:
	var card_id_value := int(local.get("card_id", -1))
	if card_id_value < 0:
		return false
	var instance: RefCounted = host.store.card(card_id_value)
	if instance == null or not instance.has_suit():
		return false
	return instance.suit == CardEnums.Suit.SPADE or instance.suit == CardEnums.Suit.CLUB


## step 2：时机「受到伤害时」。
func _step_before_receive() -> RefCounted:
	if not host.jiantian.forced(host, int(local.get("card_id", -1))) and not local.get("longjia_checked", false) and host.longgong.has_skill(host, target_seat_id(), "longjia"):
		local["longjia_checked"] = true
		host.longgong.push(host, "longjia", target_seat_id(), [], {"damage_frame_id": frame_id})
		return StepResultScript.make_ok()
	if not local.get("prevented", false) and not host.jiantian.forced(host, int(local.get("card_id", -1))) and not local.get("jiandun_checked", false) and host.fairy.has_skill(host, target_seat_id(), "jiandun"):
		local["jiandun_checked"] = true
		if host.boqing.escape_candidates(host, target_seat_id()).size() >= 2:
			host.boqing.push(host, "jiandun", target_seat_id(), {"damage_frame_id": frame_id})
			return StepResultScript.make_ok()
	if local.get("prevented", false):
		local["applied_amount"] = 0
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {"source_seat_id": source_seat_id, "target_seat_id": target_seat_id(), "timing": "DAMAGE_PREVENTED", "prevented": true, "prevent_reason": local.get("prevent_reason", "")})
		_note_child_result_if_chain_child()
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": amount(),
		"timing": "BEFORE_RECEIVE_DAMAGE",
	})
	step_cursor = STEP_APPLY
	return StepResultScript.make_ok()


## step 2：武器在「造成伤害时」的可选替代效果（寒冰剑 / 麒麟弓；A 3.5.1），
## 以及实际扣减体力（A 2.8 第 4 步）。数值为防具修正后的实际伤害（final_amount）。
func _step_apply() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	# 武器替代效果只在「杀造成的伤害」且使用者的武器满足条件时询问一次。
	if not host.jiantian.forced(host, int(local.get("card_id", -1))) and not bool(local.get("weapon_choice_asked", false)) and _weapon_alternative_available():
		local["weapon_choice_asked"] = true
		local["weapon_choice_frame_id"] = -1
		var frame: RefCounted = host.kernel_new_choice_frame(
			source_seat_id, F2Enums.ChoiceKind.CHOOSE_OPTION, _weapon_choice_options(), true,
			{
				"reason": "weapon_damage_alternative",
				"source_seat_id": source_seat_id,
				"target_seat_id": target_seat_id(),
				"card_id": int(local.get("card_id", -1)),
			}
		)
		local["weapon_choice_frame_id"] = int(frame.frame_id)
		_weapon_choice_frame = frame
		step_cursor = STEP_WEAPON_CHOICE
		return StepResultScript.make_ok()
	if not local.get("hudao_checked", false):
		var singer: int = host.fengjiuge.protect_owner(host, target_seat_id(), final_amount())
		if singer > 0:
			local["hudao_checked"] = true
			if final_amount() < target.health:
				host.fengjiuge.push(host, "hudao", target_seat_id(), {"singer": singer, "damage_frame_id": frame_id})
				return StepResultScript.make_ok()
			local["hudao_transfer"] = singer
	if local.has("hudao_transfer"):
		local["hudao_original_target"] = target_seat_id()
		target_seat_ids[0] = int(local.hudao_transfer)
		target = host.store.player(target_seat_id())
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"source_seat_id": source_seat_id, "target_seat_id": target_seat_id(),
			"original_target_seat_id": int(local.hudao_original_target),
			"amount": final_amount(), "timing": "HUDAO_TRANSFERRED",
		})
	var before: int = target.health
	var applied := final_amount()
	if applied < 0:
		applied = 0
	host.apply_health_loss(target_seat_id(), applied, true)
	local["applied_amount"] = applied
	host.log_event(EventJournalScript.EVENT_DAMAGE_APPLIED, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": applied,
		"declared_amount": amount(),
		"attribute": int(local.get("attribute", CardEnums.DamageAttribute.NONE)),
		"health_before": before,
		"health_after": target.health,
		"cause": str(local.get("cause", "")),
		"card_id": int(local.get("card_id", -1)),
		"timing": "AFTER_DAMAGE",
	})
	# P-009 / B v1.3.3 15.3：实际扣血已经生效、且尚未进入濒死与死亡清理，
	# 此刻固化传导资格与不可变上下文（CHAIN-ARCH-02 / SUG-02）。
	_capture_chain_qualification(applied)
	# A 2.11：横置角色**实际受到**属性伤害后按既有规则重置。传导子伤害在扣血生效后
	# 立即重置自身（此时尚未进入濒死／死亡清理），因此即使该角色随后阵亡也不会残留
	# 横置标记；完全防止（子帧在更早的步骤结束）不重置。子帧仍不发起新一轮传导。
	# 同一帧只重置并记录一次（幂等令牌；重复记录会污染权威日志与强度断言）。
	if applied > 0 and local.has("chain_origin_frame_id"):
		_conduct_reset_once(applied)
	step_cursor = STEP_AFTER_RECEIVE
	return StepResultScript.make_ok()


## 本帧自身「实际受伤后重置」的唯一提交点（同一帧只做一次；幂等令牌按帧 ID）。
func _conduct_reset_once(applied: int) -> void:
	var token := "CHAIN_RESET:%d" % frame_id
	if processed_tokens.has(token):
		return
	processed_tokens[token] = true
	host.conduct_chain_reset(
		target_seat_id(), source_seat_id,
		int(local.get("attribute", CardEnums.DamageAttribute.NONE)),
		applied, int(local.get("card_id", -1)), frame_id
	)


## 在「实际扣血生效后、濒死与死亡清理之前」捕获传导资格与不可变上下文（P-009 第 4 节 /
## B v1.3.3 15.3「启动与上下文」/ F-ARCH-003 SUG-02）。
##
## 资格条件（缺一不成立，缺一则本批不启动）：
##   - 本帧不是传导子帧（`local` 不带 `chain_origin_frame_id`；子帧不二次传导）；
##   - 实际扣血 `applied > 0`（完全防止／零实际伤害不启动）；
##   - 属性为火焰或雷电；
##   - 该角色在受伤结算路径上确实处于横置状态（`alive` 与阵亡清理前后的标记都不再参与判断）。
##
## 捕获后一律写入 `chain_qualified`（真／假都写），使「完全防止不启动」与
## 「资格成立但随后阵亡」在传导步骤里可被区分，且不再依赖任何可被清理的状态。
func _capture_chain_qualification(applied: int) -> void:
	if local.has("chain_qualified"):
		# 同一帧重复经过本步骤（例如武器替代效果分支）时不得重复捕获。
		return
	var attribute := int(local.get("attribute", CardEnums.DamageAttribute.NONE))
	var target: RefCounted = host.store.player(target_seat_id())
	var chained: bool = target != null and target.has_flag(F2Enums.StateFlag.CHAINED)
	var qualifies: bool = applied > 0 \
		and (attribute == CardEnums.DamageAttribute.FIRE or attribute == CardEnums.DamageAttribute.THUNDER) \
		and chained \
		and not local.has("chain_origin_frame_id")
	local["chain_qualified"] = qualifies
	if not qualifies:
		local["chain_qualification_reason"] = _chain_disqualification_reason(applied, attribute, chained)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": target_seat_id(),
			"action": "chain_qualification_evaluated",
			"qualified": false,
			"reason": str(local["chain_qualification_reason"]),
			"applied_amount": applied,
			"attribute": attribute,
			"source_seat_id": source_seat_id,
			"card_id": int(local.get("card_id", -1)),
			"chain_origin_frame_id": int(local.get("chain_origin_frame_id", -1)),
		})
		return
	# 资格成立：固化不可变上下文。基数固定为最初目标**最终实际受到的伤害**
	# （CONF-F4A-002：不取修正前基础值，也不取后续任一子目标的局部实际值）。
	local["chain_origin_target_seat_id"] = target_seat_id()
	local["chain_source_seat_id"] = source_seat_id
	local["chain_attribute"] = attribute
	local["chain_card_id"] = int(local.get("card_id", -1))
	local["chain_base_amount"] = applied
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": target_seat_id(),
		"action": "chain_qualification_evaluated",
		"qualified": true,
		"reason": "qualified",
		"applied_amount": applied,
		"attribute": attribute,
		"source_seat_id": source_seat_id,
		"card_id": int(local.get("card_id", -1)),
		"chain_base_amount": applied,
		"note": "资格与不可变上下文在死亡清理之前捕获（B v1.3.3 15.3 启动与上下文）",
	})


## 资格不成立的可定位原因（供日志与证据；不参与判定）。
func _chain_disqualification_reason(applied: int, attribute: int, chained: bool) -> String:
	if local.has("chain_origin_frame_id"):
		return "chain_child_frame_never_restarts_conduction"
	if applied <= 0:
		return "no_applied_damage"
	if attribute != CardEnums.DamageAttribute.FIRE and attribute != CardEnums.DamageAttribute.THUNDER:
		return "not_attribute_damage"
	if not chained:
		return "target_not_chained_when_damaged"
	return "unspecified"


## 寒冰剑要求目标有可弃置的牌，麒麟弓要求目标装备区有坐骑。
func _weapon_alternative_available() -> bool:
	if int(local.get("card_id", -1)) < 0:
		return false
	if str(local.get("cause", "")) != "slash":
		return false
	var source: RefCounted = host.store.player(source_seat_id)
	if source == null or not source.alive:
		return false
	var weapon: StringName = host.rules_query().weapon_definition_id(source_seat_id)
	if weapon == &"hanbingjian":
		return not _hanbingjian_discard_candidates().is_empty()
	if weapon == &"qilingong":
		return _target_mount_cards().size() > 0
	return false


func _hanbingjian_discard_candidates() -> Array:
	var card_ids: Array = []
	for entry in host.zones.all_character_cards(target_seat_id()):
		card_ids.append(int(entry["card_id"]))
	return host.jiantian.discard_candidates(host, card_ids)


func _weapon_choice_options() -> Array:
	var source: RefCounted = host.store.player(source_seat_id)
	var weapon: StringName = host.rules_query().weapon_definition_id(source_seat_id)
	var options: Array = ["accept_damage"]
	if weapon == &"hanbingjian":
		options.append("hanbingjian_discard_two")
	elif weapon == &"qilingong":
		options.append("qilingong_discard_mount")
	options.sort()
	return options


## 目标装备区中的坐骑牌（加一马 / 减一马）。
func _target_mount_cards() -> Array:
	var result: Array = []
	for card_id in host.rules_query().equipment_card_ids(target_seat_id()):
		var slot: int = host.zones.equipment_real_slot_of(int(card_id))
		if slot == CardEnums.EquipSlot.MOUNT_PLUS or slot == CardEnums.EquipSlot.MOUNT_MINUS:
			result.append(int(card_id))
	result.sort()
	return result


## 武器替代效果的答复：选择弃置则防止本次伤害并按武器规则处置目标的两张牌 / 一匹坐骑。
func _step_weapon_choice() -> RefCounted:
	# 选择帧仍在结算中：原地等待（本帧不是栈顶，正常不会被推进；此处为防御性判断）。
	if _weapon_choice_frame != null and not _weapon_choice_frame.done:
		return StepResultScript.make_ok()
	if _weapon_choice_frame == null and local.has("hanbingjian_first_pick"):
		if _ask_hanbingjian_pick(int(local["hanbingjian_first_pick"])):
			return StepResultScript.make_ok()
		return _finish_hanbingjian()
	var decision: Dictionary = {}
	if _weapon_choice_frame != null:
		if _weapon_choice_frame.local.get("context", {}).get("reason", "") == PickOneSupport.HANBINGJIAN_PICK:
			return _step_hanbingjian_pick()
		decision = _weapon_choice_frame.decision()
	var option := str(decision.get("option", "accept_damage"))
	if option == "hanbingjian_discard_two":
		if _ask_hanbingjian_pick():
			return StepResultScript.make_ok()
	elif option == "qilingong_discard_mount":
		# 麒麟弓：可弃置目标装备区的一匹坐骑（A 3.5.1）。
		var mounts := _target_mount_cards()
		if not mounts.is_empty():
			host.send_to_discard([int(mounts[0])], &"qilingong_discard", {
				"seat_id": source_seat_id, "target_seat_id": target_seat_id(),
			})
			host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
				"source_seat_id": source_seat_id,
				"target_seat_id": target_seat_id(),
				"weapon": "qilingong",
				"action": "mount_discarded",
				"discarded_card_ids": [int(mounts[0])],
				"timing": "BEFORE_CAUSE_DAMAGE",
			})
	step_cursor = STEP_APPLY
	return StepResultScript.make_ok()


func _ask_hanbingjian_pick(excluded_card_id: int = -1) -> bool:
	var choice := PickOneSupport.push_choice(
		host, source_seat_id, target_seat_id(), int(local.get("card_id", -1)),
		PickOneSupport.HANBINGJIAN_PICK, excluded_card_id
	)
	if choice == null:
		return false
	choice.local["context"]["pick_number"] = 1 if excluded_card_id < 0 else 2
	_weapon_choice_frame = choice
	local["weapon_choice_frame_id"] = int(choice.frame_id)
	return true


func _step_hanbingjian_pick() -> RefCounted:
	var picked := PickOneSupport.resolve_choice(host, target_seat_id(), _weapon_choice_frame, true)
	var first_pick := not local.has("hanbingjian_first_pick")
	_weapon_choice_frame = null
	local["weapon_choice_frame_id"] = -1
	if picked.is_empty():
		if not first_pick:
			return _finish_hanbingjian()
		step_cursor = STEP_APPLY
		return StepResultScript.make_ok()
	var discard: RefCounted = host.send_to_discard(picked, &"hanbingjian_discard", {
		"seat_id": source_seat_id, "target_seat_id": target_seat_id(),
	})
	var discarded: Array = local.get("hanbingjian_discarded_card_ids", [])
	discarded.append_array(discard.moved_card_ids)
	local["hanbingjian_discarded_card_ids"] = discarded
	if first_pick:
		# 弃牌引发的结算先完成，再以最新牌区状态询问第二张。
		local["hanbingjian_first_pick"] = int(picked[0])
		return StepResultScript.make_ok()
	return _finish_hanbingjian()


func _finish_hanbingjian() -> RefCounted:
	local["prevented"] = true
	local["prevent_reason"] = "hanbingjian_damage_prevented"
	host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"weapon": "hanbingjian",
		"action": "damage_prevented_discard_two",
		"discarded_card_ids": local.get("hanbingjian_discarded_card_ids", []),
		"timing": "BEFORE_CAUSE_DAMAGE",
	})
	# 初始伤害被完全防止则不启动传导，也不重置横置角色。
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


## step 3：时机「受到伤害后」（一次伤害只触发一次；A 2.8）。
func _step_after_receive() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	var token := "AFTER_RECEIVE_DAMAGE:%d:%d" % [frame_id, target_seat_id()]
	if not processed_tokens.has(token):
		processed_tokens[token] = true
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"source_seat_id": source_seat_id,
			"target_seat_id": target_seat_id(),
			"amount": final_amount(),
			"health_after": target.health,
			"timing": "AFTER_RECEIVE_DAMAGE",
		})
	step_cursor = STEP_DYING
	host.qinbaisheng.note_hit(host, self)
	host.qihai.note_hit(host, self)
	host.wushuai.after_damage(host, self)
	if int(local.get("applied_amount", 0)) > 0: host.longgong.add_shang(host, target_seat_id(), 1)
	return StepResultScript.make_ok()


## step 4：体力值不大于 0 则进入濒死流程（插入新帧；本帧游标保持不变）。
func _step_dying() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	if local.has("hudao_original_target") and not local.get("hudao_rewarded", false):
		local["hudao_rewarded"] = true
		host.fengjiuge.reward_transfer(host, target_seat_id(), int(local.hudao_original_target))
		return StepResultScript.make_ok()
	if target.health <= 0 and target.alive and not target.dying:
		host.start_dying_if_needed(target_seat_id(), source_seat_id)
		if host.stack.top() != null and host.stack.top().kind_token() == "DYING":
			host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
				"frame_id": host.stack.top().frame_id,
				"frame_kind": host.stack.top().kind_token(),
				"targets": [target_seat_id()],
				"depth_after": host.stack.resolution_depth(),
			})
	# 插入的濒死帧完成后继续本帧的属性伤害传导步骤（A 2.11）。
	step_cursor = STEP_CHAIN
	local["dying_started"] = target.health <= 0
	return StepResultScript.make_ok()


## step 7：属性伤害的铁索传导批次启动（A v1.10 2.11 / P-009 / B v1.3.3 15.3）。
##
## 时序（CONF-F4A-001／003）：
##   1. 本步骤只在**初始伤害、濒死、救援与死亡全部完成之后**才被推进到；
##   2. 若传导资格未成立（非属性伤害／实际伤害为 0／完全防止／受伤时非横置／本帧是子帧），
##      本批不启动，本帧直接结束；
##   3. 若已转 CLEANUP／FINISHED（任何死亡触发终局），立即停止本批，不再创建任何传导帧；
##   4. 否则：先重置本次受伤的横置角色（A 2.11「受传导者实际受伤后按既有规则重置」，
##      初始目标同样按既有规则重置），再压入**一个**专属调度帧 `ChainConductionFrame`
##      负责逐席推进。本帧不自行收集名单、不预填完成集合、不一次性压栈全体子帧。
##
## 关键点：**不**用 `alive == false` 或死亡清理后的横置标记否定已经成立的资格
## （初始目标阵亡只要未终局，本批仍须继续，CHAIN-ARCH-02 / CHAIN-ARCH-04）。
func _step_chain() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if not bool(local.get("chain_qualified", false)) and not local.has("chain_origin_frame_id"):
		# 资格不成立（含完全防止／无实际伤害）：不启动传导，也不重置横置角色。
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# 属性与来源一律取资格捕获时固化的不可变上下文（不再读当前属性字段，避免任何回写）。
	var attribute := int(local.get("chain_attribute", int(local.get("attribute", CardEnums.DamageAttribute.NONE))))
	if attribute != CardEnums.DamageAttribute.FIRE and attribute != CardEnums.DamageAttribute.THUNDER:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# 本帧是传导产生的子帧（`local` 带 `chain_origin_frame_id`）：A 2.11 要求
	# 「横置角色**实际受到**属性伤害后按既有规则重置」，由子帧自身完成该次重置；
	# 但子帧**不再**发起新一轮传导批次（否则会形成互相传导并无限循环），
	# 其完成结果由调度帧确认后记录（进度语义见 ChainConductionFrame）。
	if local.has("chain_origin_frame_id"):
		_conduct_reset_once(int(local.get("applied_amount", 0)))
		# 在子帧**完成其全部检查**（伤害、救援、死亡奖惩、胜负判定、既有重置）的这一刻，
		# 把本次子伤害的真实结果交给所属调度帧固化。子帧随后会被内核正常出栈，若无此交接，
		# 调度帧的完成记录将无法区分「成功受伤」与「完全防止」（B 15.3 进度与事件）。
		_note_child_result_if_chain_child()
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# 初始目标：已经**实际受到**属性伤害才重置（完全防止者不重置，B 15.3）。
	var chain_base := int(local.get("chain_base_amount", int(local.get("applied_amount", final_amount()))))
	var chain_source := int(local.get("chain_source_seat_id", source_seat_id))
	host.conduct_chain_reset(
		target_seat_id(), chain_source, attribute, chain_base,
		int(local.get("chain_card_id", int(local.get("card_id", -1)))), frame_id
	)
	if host.is_finished_session() or host.is_lord_dead():
		# 任何胜负判定已转 CLEANUP：立即停止后续传导，沿 14.4 统一技术收尾。
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# 批次启动时读取并固化回合锚点（B 15.3：合法对局必须具有有效回合锚点；
	# 损坏／缺失上下文明确报错，不以伤害来源或初始目标代填兜底）。
	var anchor_seat_id := -1
	if host.state.turn != null:
		anchor_seat_id = int(host.state.turn.turn_seat_id)
	if anchor_seat_id < 0 or host.store.player(anchor_seat_id) == null:
		return StepResultScript.make_error(
			&"CHAIN_NO_TURN_ANCHOR",
			"铁索传导批次缺少有效回合锚点（当前回合席位移位 %d）：按 B v1.3.3 15.3 明确报错，不用来源或初始目标兜底" % anchor_seat_id
		)
	var ring: Array = host.seat_ring_counter_clockwise(anchor_seat_id)
	if ring.is_empty():
		return StepResultScript.make_error(
			&"CHAIN_NO_TURN_ANCHOR",
			"铁索传导批次无法从回合锚点 %d 建立完整逆时针检查环" % anchor_seat_id
		)
	var scheduler: RefCounted = host.push_chain_conduction_frame(
		frame_id, target_seat_id(), chain_source, attribute, chain_base,
		int(local.get("chain_card_id", int(local.get("card_id", -1)))),
		anchor_seat_id, ring
	)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": target_seat_id(),
		"action": "chain_conduction",
		"source_seat_id": chain_source,
		"attribute": attribute,
		"amount": chain_base,
		"chain_base_amount": chain_base,
		"origin_frame_id": frame_id,
		"origin_target_seat_id": target_seat_id(),
		"scheduler_frame_id": int(scheduler.frame_id),
		"scheduler_parent_frame_id": int(scheduler.parent_frame_id),
		"anchor_seat_id": anchor_seat_id,
		"planned_seat_ids": Array(ring),
		"card_id": int(local.get("chain_card_id", int(local.get("card_id", -1)))),
		"note": "逐席实时检查、一次只分派一个子伤害；本事件只记录批次与计划检查环，不预报任何座位已完成（B v1.3.3 15.3 进度与事件）",
	})
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "伤害帧不接受答复")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"amount": amount(),
		"final_amount": final_amount(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}

## 本帧发布的待答请求被规则越过时的回调（统一帧接口）。
## 本帧的询问只用于「继续推进」，没有需要作废的局部选择，因此无需额外处理；
## 需要丢弃已作废选择的帧（出牌阶段帧）会覆写本方法。
func on_request_overtaken() -> void:
	pass
