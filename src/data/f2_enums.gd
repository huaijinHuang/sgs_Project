## F2「黄金路径」的枚举与状态常量（纯数据，无副作用）。
##
## 依据：A v1.6 2.5（六个阶段）、2.6（使用与打出的严格区分）、2.8（伤害属性）、
##       4.4（技能七分类，F2 只登记枚举不做完整技能系统）；B v1.0 第 4 章核心数据契约
##       （ChoiceRequest 的请求种类、ResolutionFrame 的帧类型）、第 5 章统一决策接口、
##       第 11 章 F2「黄金路径」。
##
## 约束：不依赖 Node / Control / UI / 帧时间 / 系统时钟（B v1.0 第 2 章 TC-02）。
##       本文件只放枚举与标签，不放任何规则判定逻辑。
extends RefCounted

## 回合六阶段（A v1.6 2.5）。顺序即枚举顺序，TurnMachine 按此推进，不可颠倒。
enum Phase {
	PREPARE,    ## 准备阶段
	JUDGMENT,   ## 判定阶段
	DRAW,       ## 摸牌阶段
	PLAY,       ## 出牌阶段
	DISCARD,    ## 弃牌阶段
	FINISH,     ## 结束阶段
}

## 阶段中文标签，索引与 Phase 一一对应。
const PHASE_LABELS := ["准备阶段", "判定阶段", "摸牌阶段", "出牌阶段", "弃牌阶段", "结束阶段"]

## 玩家动作种类。F2 只实现基本牌的主动使用与被动打出。
enum ActionKind {
	USE_CARD,     ## 使用牌（主动发起、选目标；A 2.6）
	PLAY_CARD,    ## 打出牌（被动响应、不选目标；A 2.6）
	PASS,         ## 放弃（结束出牌阶段 / 放弃响应）
}

## 统一询问的请求种类（B v1.0 第 5 章「请求种类」）。
## F2 实现 CHOOSE_ACTION / CHOOSE_CARDS / CHOOSE_TARGETS / CHOOSE_OPTION；
## CONFIRM_SKILL 与 JUDGMENT_CHOICE 属 F3 机制，本批只保留枚举值不生成请求。
enum ChoiceKind {
	CHOOSE_ACTION,     ## 选择要执行的动作
	CHOOSE_CARDS,      ## 选择若干张牌
	CHOOSE_TARGETS,    ## 选择目标席位
	CHOOSE_OPTION,     ## 在给定选项中选择
	CONFIRM_SKILL,     ## 确认是否发动技能（F3）
	JUDGMENT_CHOICE,   ## 判定相关选择（F3）
}

## 请求种类 Token（供日志与报告；值与枚举名一致，便于对照 B 第 5 章）。
const CHOICE_KIND_TOKENS := [
	"CHOOSE_ACTION", "CHOOSE_CARDS", "CHOOSE_TARGETS", "CHOOSE_OPTION",
	"CONFIRM_SKILL", "JUDGMENT_CHOICE",
]

## 结算帧类型（B v1.0 第 4 章 ResolutionFrame 的「帧类型」；F2 实际会压栈的帧）。
enum FrameKind {
	TURN,        ## 回合帧：推进六阶段
	PHASE,       ## 阶段帧：执行单个阶段的默认动作
	CARD_USE,    ## 牌使用帧：声明 → 指定目标 → 校验 → 结算 → 收尾（A 2.6）
	SLASH,       ## 杀结算帧：目标响应闪 → 伤害
	DAMAGE,      ## 伤害结算帧：A 2.8 的五个步骤
	DYING,       ## 濒死救援帧：A 2.9 的询问游标
	DEATH,       ## 死亡结算帧：A 2.9 的六步
	DISCARD,     ## 弃牌帧：弃牌阶段与死亡弃牌
}

## 帧类型 Token。
const FRAME_KIND_TOKENS := [
	"TURN", "PHASE", "CARD_USE", "SLASH", "DAMAGE", "DYING", "DEATH", "DISCARD",
]

## 动作种类 Token。
const ACTION_KIND_TOKENS := ["USE_CARD", "PLAY_CARD", "PASS"]

## 规则上下文的原因标记（供日志定位，不参与判定）。
enum Reason {
	UNSPECIFIED,          ## 未指定
	TURN_PHASE,           ## 阶段默认动作
	SLASH_TARGET_RESPONSE, ## 被杀指定后要求打出闪
	RESCUE_DYING,         ## 濒死救援询问
	DEATH_DISCARD,        ## 死亡弃置全部牌
	DISCARD_PHASE,        ## 弃牌阶段弃至手牌上限
	REBEL_REWARD,         ## 击杀反贼奖励摸牌
	LORD_PUNISH,          ## 主公误杀忠臣惩罚
}

const REASON_TOKENS := [
	"UNSPECIFIED", "TURN_PHASE", "SLASH_TARGET_RESPONSE", "RESCUE_DYING",
	"DEATH_DISCARD", "DISCARD_PHASE", "REBEL_REWARD", "LORD_PUNISH",
]

## 玩家存活状态标记（A v1.6 2.4 状态标记列；F2 只建立必要标记）。
## 翻面、横置、酒等属 F3 机制，本批不创建对应字段，避免留下没有实际用途的占位。
enum StateFlag {
	DYING,      ## 濒死中（体力值不大于 0）
	DEAD,       ## 已阵亡
}

## 状态标记 Token。
const STATE_FLAG_TOKENS := ["DYING", "DEAD"]

## 身份牌明置状态（A v1.6 2.2 第 2 条：主公身份自始明置，其余阵亡时翻开）。
enum IdentityReveal {
	HIDDEN,     ## 暗置
	PUBLIC,     ## 明置（主公自始明置）
	REVEALED,   ## 阵亡时翻开
}

const IDENTITY_REVEAL_TOKENS := ["HIDDEN", "PUBLIC", "REVEALED"]

## 阶段的中文标签。
static func phase_label(phase: int) -> String:
	if phase < 0 or phase >= PHASE_LABELS.size():
		return "未知阶段(%d)" % phase
	return PHASE_LABELS[phase]


## 阶段是否合法。
static func is_valid_phase(phase: int) -> bool:
	return phase >= Phase.PREPARE and phase <= Phase.FINISH


## 请求种类的 Token；越界返回 "UNKNOWN"。
static func choice_kind_token(kind: int) -> String:
	if kind < 0 or kind >= CHOICE_KIND_TOKENS.size():
		return "UNKNOWN"
	return CHOICE_KIND_TOKENS[kind]


## 帧类型的 Token；越界返回 "UNKNOWN"。
static func frame_kind_token(kind: int) -> String:
	if kind < 0 or kind >= FRAME_KIND_TOKENS.size():
		return "UNKNOWN"
	return FRAME_KIND_TOKENS[kind]


## 动作种类的 Token；越界返回 "UNKNOWN"。
static func action_kind_token(kind: int) -> String:
	if kind < 0 or kind >= ACTION_KIND_TOKENS.size():
		return "UNKNOWN"
	return ACTION_KIND_TOKENS[kind]


## 原因标记的 Token；越界返回 "UNKNOWN"。
static func reason_token(reason: int) -> String:
	if reason < 0 or reason >= REASON_TOKENS.size():
		return "UNKNOWN"
	return REASON_TOKENS[reason]


## 状态标记的 Token；越界返回 "UNKNOWN"。
static func state_flag_token(flag: int) -> String:
	if flag < 0 or flag >= STATE_FLAG_TOKENS.size():
		return "UNKNOWN"
	return STATE_FLAG_TOKENS[flag]
