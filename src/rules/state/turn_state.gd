## 回合状态 —— 当前回合、当前阶段与阶段内计数器的权威记录。
##
## 依据：A v1.6 2.5（每名角色依次经过六个阶段；阶段顺序不可颠倒）、
##       2.6 合法性校验清单（杀每回合默认限 1 次）、B v1.0 第 4 章 GameState
##       （当前回合/阶段、计数器）。
##
## 本类是纯数据；写入一律经 StateStore / SessionKernel 的规则步骤，
## 不得由效果脚本或控制器直接改字段（B v1.0 第 2 章：规则层是唯一合法状态写入者）。
extends RefCounted

## 当前回合角色的席位 ID；无进行中的回合时为 -1。
var turn_seat_id: int = -1
## 当前阶段（F2Enums.Phase）；无进行中的回合时为 -1。
var phase: int = -1
## 本回合已进行的阶段序号（用于日志与报告）。
var phase_index: int = -1
## 当前回合已使用「杀」的次数（A 2.6：杀每回合默认限 1 次）。
var slash_used_this_turn: int = 0
## 回合序号（第几个回合，从 1 开始；用于日志与确定性比对）。
var turn_number: int = 0


## 开始一个新回合。
func begin_turn(seat_id: int, number: int) -> void:
	turn_seat_id = seat_id
	turn_number = number
	phase = -1
	phase_index = -1
	slash_used_this_turn = 0


## 进入某个阶段。
func enter_phase(p_phase: int, p_index: int) -> void:
	phase = p_phase
	phase_index = p_index


## 是否处于进行中的回合。
func in_turn() -> bool:
	return turn_seat_id >= 0 and phase >= 0


## 序列化。
func to_dict() -> Dictionary:
	return {
		"turn_seat_id": turn_seat_id,
		"turn_number": turn_number,
		"phase": phase,
		"phase_index": phase_index,
		"slash_used_this_turn": slash_used_this_turn,
	}
