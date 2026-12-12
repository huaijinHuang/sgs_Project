## 死亡结算帧（DeathFrame）—— A v1.6 2.9 的死亡结算顺序。
##
## 依据：A v1.6 2.9「死亡结算顺序」六步：
##       1 角色阵亡，翻开其身份牌；
##       2 触发「阵亡时」相关技能；
##       3 结算击杀奖惩：任何角色杀死反贼，击杀者摸 3 张牌；主公杀死忠臣，
##         主公弃置所有手牌、装备区与宝物区的牌；
##       4 弃置阵亡角色的所有牌（手牌、装备区、宝物区、判定区）；
##       5 检查胜负条件是否满足，满足则游戏结束；
##       6 若当前正在进行的结算未完成，继续完成（阵亡的角色跳过其后续行动）。
##       2.3：每当有角色完成阵亡结算后立即执行一次胜负判定。
##
## 步骤：
##   step 0：阵亡标记 + 翻开身份牌（IDENTITY_REVEALED）
##   step 1：阵亡时技能时机（技能系统属后续批次，本批只记录时机，不伪造技能效果）
##   step 2：击杀奖惩
##   step 3：弃置阵亡角色的所有牌
##   step 4：胜负判定（A 2.3 判定触发时机；未结束则继续未完成的结算）
##   step 5：完成
##
## 本批未实现：「阵亡时」类技能效果（技能系统属 F3/F4）；本帧照实记录时机并继续六步流程，
## 不用默认行为掩盖技能缺口。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_MARK_DEATH := 0
const STEP_REVEAL_IDENTITY := 1
const STEP_DEATH_TRIGGER := 2
const STEP_REWARDS := 3
const STEP_DISCARD_CARDS := 4
const STEP_VICTORY := 5
const STEP_DONE := 6

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.DEATH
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
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_MARK_DEATH:
			return "DEATH_MARK"
		STEP_REVEAL_IDENTITY:
			return "DEATH_REVEAL_IDENTITY"
		STEP_DEATH_TRIGGER:
			return "DEATH_ON_DEATH_TIMING"
		STEP_REWARDS:
			return "DEATH_REWARDS"
		STEP_DISCARD_CARDS:
			return "DEATH_DISCARD_CARDS"
		STEP_VICTORY:
			return "DEATH_VICTORY_CHECK"
		_:
			return "DEATH_DONE"


## 阵亡角色席位。
func dead_seat_id() -> int:
	if target_seat_ids.is_empty():
		return -1
	return int(target_seat_ids[0])


## 击杀者席位；-1 表示无来源。
func killer_seat_id() -> int:
	return int(local.get("killer_seat_id", -1))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_MARK_DEATH:
			return _step_mark_death()
		STEP_REVEAL_IDENTITY:
			return _step_reveal_identity()
		STEP_DEATH_TRIGGER:
			return _step_death_trigger()
		STEP_REWARDS:
			return _step_rewards()
		STEP_DISCARD_CARDS:
			return _step_discard_cards()
		STEP_VICTORY:
			return _step_victory()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：角色阵亡（第 1 步的前半）。
func _step_mark_death() -> RefCounted:
	var player: RefCounted = host.store.player(dead_seat_id())
	if player == null:
		return StepResultScript.make_error(&"NO_TARGET", "阵亡角色席位不存在")
	if player.alive:
		player.alive = false
		player.dying = false
		player.set_flag(F2Enums.StateFlag.DEAD, true)
		player.set_flag(F2Enums.StateFlag.DYING, false)
		host.log_event(EventJournalScript.EVENT_CHARACTER_DIED, {
			"seat_id": dead_seat_id(),
			"label": String(player.label),
			"killer_seat_id": killer_seat_id(),
			"cause": str(local.get("cause", "")),
			"identity_id": String(player.identity_id),
			"camp_id": String(player.camp_id),
			"is_lord": player.is_lord,
		})
	step_cursor = STEP_REVEAL_IDENTITY
	return StepResultScript.make_ok()


## step 1：翻开身份牌（A 2.2 第 2 条：身份牌在阵亡时翻开）。
func _step_reveal_identity() -> RefCounted:
	var player: RefCounted = host.store.player(dead_seat_id())
	if player == null:
		return StepResultScript.make_error(&"NO_TARGET", "阵亡角色席位不存在")
	if player.identity_reveal != F2Enums.IdentityReveal.PUBLIC \
			and player.identity_reveal != F2Enums.IdentityReveal.REVEALED:
		player.identity_reveal = F2Enums.IdentityReveal.REVEALED
		host.log_event(EventJournalScript.EVENT_IDENTITY_REVEALED, {
			"seat_id": dead_seat_id(),
			"identity_id": String(player.identity_id),
			"camp_id": String(player.camp_id),
			"reason": "death",
		})
	# 主公阵亡终局通道：按照原规划，主公阵亡则自动结束对局进入结算逻辑。
	# 跳过阵亡技能（避免武将技能插入结算干扰终局）与击杀奖惩，直接弃牌并判定胜负终局。
	host.wushuai.on_death(host, dead_seat_id())
	if host.is_lord_dead():
		step_cursor = STEP_DISCARD_CARDS
		_step_discard_cards()
		return _step_victory()
	step_cursor = STEP_DEATH_TRIGGER
	return StepResultScript.make_ok()


## step 2：阵亡时技能时机（第 2 步）。
## 技能系统属后续批次：本批记录时机但不伪造任何技能效果。
func _step_death_trigger() -> RefCounted:
	host.log_event(EventJournalScript.EVENT_ON_DEATH, {
		"seat_id": dead_seat_id(),
		"killer_seat_id": killer_seat_id(),
		"trigger": "ON_DEATH",
		"implemented": host.store.player(dead_seat_id()).hero_runtime.get("skills", []).has("tongfeng"),
		"note": "登记阵亡时机，并结算已注册的阵亡技能",
	})
	step_cursor = STEP_REWARDS
	host.honglian.on_death(host, dead_seat_id(), str(local.get("cause", "")))
	host.qinbaisheng.on_death(host, dead_seat_id(), killer_seat_id())
	return StepResultScript.make_ok()


## step 3：击杀奖惩（A 2.9 第 3 步）。
func _step_rewards() -> RefCounted:
	var deeds: Array = host.apply_death_rewards(dead_seat_id(), killer_seat_id())
	local["reward_deeds"] = deeds
	step_cursor = STEP_DISCARD_CARDS
	host.landlord.after_farmer_death(host, dead_seat_id())
	return StepResultScript.make_ok()


## step 4：弃置阵亡角色的所有牌（A 2.9 第 4 步）。
## 即使一个牌也没有，也必须记录本步骤的事件：死亡结算的六步顺序要能从日志逐条核对。
func _step_discard_cards() -> RefCounted:
	var discarded: Array = host.discard_all_cards_of(dead_seat_id(), &"death")
	local["discarded_card_ids"] = discarded
	host.log_event(EventJournalScript.EVENT_DEATH_DISCARD, {
		"seat_id": dead_seat_id(),
		"count": discarded.size(),
		"card_ids": discarded,
		"reason": "death_settlement_step4",
		"empty": discarded.is_empty(),
	})
	step_cursor = STEP_VICTORY
	return StepResultScript.make_ok()


## step 5：胜负判定（A 2.9 第 5 步 / A 2.3 判定触发时机：完成阵亡结算后立即判定一次）。
func _step_victory() -> RefCounted:
	var victory: RefCounted = host.evaluate_victory(dead_seat_id())
	if victory != null:
		local["victory"] = victory.to_dict()
		result_code = &"game_finished"
	else:
		host.log_event(EventJournalScript.EVENT_VICTORY_CHECK, {
			"trigger_seat_id": dead_seat_id(),
			"finished": false,
			"alive_seats": Array(host.state.alive_seat_id_list()),
		})
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "死亡结算帧不接受答复")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"dead_seat_id": dead_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"killer_seat_id": killer_seat_id(),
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
