## 统一决策请求（ChoiceRequest）。
##
## 依据：A v1.6 2.6（使用与打出的严格区分）、7.4（输入记录只记录语义选择）、
##       B v1.0 第 4 章 ChoiceRequest 契约（请求 ID、接收角色、所属帧 ID、请求种类、
##       合法范围/候选、数量限制、可否放弃、上下文、所依据状态修订号）、
##       第 5 章（请求种类与统一输入协议）。
##
## 候选不得泄露本不允许查看的手牌、身份或牌堆顺序：本结构只登记「接收者本人可以查看的
## 语义选项」，不登记其他角色的具体手牌。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")

## 请求 ID（会话内唯一；由「帧 ID:步骤序号」组合而成）。
var request_id: StringName = &""
## 请求序号（递增；用于过期与重复答复拒绝，B v1.0 第 10 章）。
var seq: int = 0
## 接收角色的席位 ID。
var seat_id: int = -1
## 请求所属结算帧 ID。
var frame_id: int = -1
## 发布本请求的帧 ID（与 frame_id 相同；显式保留以便核对请求归属）。
var owner_frame_id: int = -1
## 请求种类（F2Enums.ChoiceKind）。
var kind: int = F2Enums.ChoiceKind.CHOOSE_ACTION
## 合法动作候选（kind = CHOOSE_ACTION；元素为动作 Dictionary）。
var actions: Array = []
## 合法候选牌 ID（kind = CHOOSE_CARDS；升序）。
var card_candidates: Array = []
## 最少可选张数。
var min_count: int = 0
## 最多可选张数；-1 表示不限。
var max_count: int = 0
## 合法目标席位（kind = CHOOSE_TARGETS；升序）。
var target_candidates: Array = []
## 最少目标数。
var min_targets: int = 0
## 最多目标数。
var max_targets: int = 0
## 合法选项（kind = CHOOSE_OPTION）。
var options: Array = []
## 是否允许放弃（kind = CHOOSE_ACTION 的「结束出牌阶段」与 CHOOSE_OPTION 的「放弃」）。
var can_pass: bool = false
## 上下文（供日志与报告；不参与合法性判定中的隐藏信息推断）。
var context: Dictionary = {}
## 生成该请求时的状态修订号（B 第 4 章「所依据状态修订号」）。
var revision: int = 0
## 生成该请求时的过期校验令牌（由依赖卡牌与依赖席位的当前事实派生；
## 答复时重新计算，不一致即判定为过期答复）。
var token: String = ""


## 请求种类的 Token。
func kind_token() -> String:
	return F2Enums.choice_kind_token(kind)


## 序列化（键排序，保证确定性输出；A v1.6 7.3 DT-03）。
## p_for_observer_seat_id 传入观察者席位时，只返回该观察者有权查看的内容：
## 候选动作、候选牌与候选目标属于「接收者本人可见」，不得泄露给其他观察者
## （B v1.0 第 4 章：候选不得泄露本不允许查看的手牌、身份或牌堆顺序）。
## -1 表示权威视角（快照/调试/测试），返回完整内容。
func to_dict(p_for_observer_seat_id: int = -1) -> Dictionary:
	var owner_visible: bool = p_for_observer_seat_id < 0 \
		or p_for_observer_seat_id == seat_id
	var result := {
		"request_id": String(request_id),
		"seq": seq,
		"seat_id": seat_id,
		"frame_id": frame_id,
		"kind": kind,
		"kind_token": kind_token(),
		"can_pass": can_pass,
		"revision": revision,
		"candidates_visible": owner_visible,
		"action_count": actions.size(),
		"card_candidate_count": card_candidates.size(),
		"target_candidate_count": target_candidates.size(),
		"min_count": min_count,
		"max_count": max_count,
		"min_targets": min_targets,
		"max_targets": max_targets,
	}
	if owner_visible:
		result["actions"] = actions.duplicate(true)
		result["card_candidates"] = Array(card_candidates)
		result["target_candidates"] = Array(target_candidates)
		result["options"] = Array(options)
		result["context"] = context.duplicate(true)
	else:
		# 其他观察者只能看到「有人正在被询问」这一事实与其种类。
		result["actions"] = []
		result["card_candidates"] = []
		result["target_candidates"] = []
		result["options"] = []
		result["context"] = {}
	return result


## 简短文本（供日志与证据输出）。
func to_line() -> String:
	return "request#%s seq=%d seat=%d frame=%d kind=%s actions=%d cards=%d targets=%d options=%d pass=%s rev=%d" % [
		String(request_id), seq, seat_id, frame_id, kind_token(),
		actions.size(), card_candidates.size(), target_candidates.size(),
		options.size(), str(can_pass), revision,
	]
