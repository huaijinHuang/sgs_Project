## 摸牌结果。
##
## 依据：A v1.6 2.4（摸牌统一从主牌堆顶取）、2.5（摸牌阶段从主牌堆摸 2 张）、
##       3.0.2 流转规则第 3/4 条、3.0.4 DK-04/DK-06；T8（主牌堆耗尽）。
extends RefCounted

## 是否成功（两堆皆空不算失败，见 DK-06）。
var ok: bool = true
## 失败码。
var error_code: StringName = &""
## 失败说明。
var message: String = ""
## 实际摸到的牌（按摸取顺序）。
var drawn_card_ids: Array[int] = []
## 本次摸牌中发生的弃牌堆重洗次数。
var reshuffle_count: int = 0
## 本次摸牌中因两堆皆空而未产生牌的次数（A 3.0.2 第 4 条：不报错）。
var empty_draw_count: int = 0
## 提交前后的状态修订号。
var revision_before: int = 0
var revision_after: int = 0


## 序列化。
func to_dict() -> Dictionary:
	return {
		"ok": ok,
		"error_code": String(error_code),
		"message": message,
		"drawn_card_ids": Array(drawn_card_ids),
		"reshuffle_count": reshuffle_count,
		"empty_draw_count": empty_draw_count,
		"revision_before": revision_before,
		"revision_after": revision_after,
	}
