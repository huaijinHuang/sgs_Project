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

## 玩家动作种类。
enum ActionKind {
	USE_CARD,     ## 使用牌（主动发起、选目标；A 2.6）
	PLAY_CARD,    ## 打出牌（被动响应、不选目标；A 2.6）
	PASS,         ## 放弃（结束出牌阶段 / 放弃响应）
	RECAST,       ## 重铸（弃置此牌并摸一张牌，不产生任何效果结算；A 2.11 / 3.3）
	VISION_SLASH, ## 视为杀（丈八蛇矛：两张手牌当一张杀使用；A 3.5.1 视为技）
}

## CHOOSE_ACTION 选项：丈八蛇矛的两张材料牌已随目标一起确认。
const VISION_SLASH_CONFIRM_CARDS := "confirm_vision_cards"

## 统一询问的请求种类（B v1.0 第 5 章「请求种类」）。
## F2 实现 CHOOSE_ACTION / CHOOSE_CARDS / CHOOSE_TARGETS / CHOOSE_OPTION；
## F3 增加 CONFIRM_SKILL（技能确认）与 JUDGMENT_CHOICE（判定：改判 / 宝物自由选择花色与点数）。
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

## 结算帧类型（B v1.0 第 4 章 ResolutionFrame 的「帧类型」；F3 实际会压栈的帧）。
enum FrameKind {
	TURN,        ## 回合帧：推进六阶段
	PHASE,       ## 阶段帧：执行单个阶段的默认动作
	CARD_USE,    ## 牌使用帧：声明 → 指定目标 → 校验 → 结算 → 收尾（A 2.6）
	SLASH,       ## 杀结算帧：目标响应闪 → 伤害
	DAMAGE,      ## 伤害结算帧：A 2.8 的五个步骤
	DYING,       ## 濒死救援帧：A 2.9 的询问游标
	DEATH,       ## 死亡结算帧：A 2.9 的六步
	DISCARD,     ## 弃牌帧：弃牌阶段与死亡弃牌
	TRICK,       ## 锦囊逐目标结算帧（F3；B 14.1）
	NULLIFY,     ## 无懈可击询问帧（F3；一层作用域一个窗口）
	JUDGMENT,    ## 判定帧（F3；A 2.10 / 3.6.6）
	PIN_DIAN,    ## 拼点帧（F3；A 2.11 / 3.6.7 / B 14.6）
	EFFECT_CHOICE, ## 效果选择帧（F4-A；B v1.3.2 16.8 DEF-04：独立类型，不再借用 PHASE）
	CHAIN_CONDUCTION, ## 铁索传导批次帧（F4-A／P-009；B v1.3.3 15.3：固定基数与单目标推进）
}

## 帧类型 Token。
const FRAME_KIND_TOKENS := [
	"TURN", "PHASE", "CARD_USE", "SLASH", "DAMAGE", "DYING", "DEATH", "DISCARD",
	"TRICK", "NULLIFY", "JUDGMENT", "PIN_DIAN", "EFFECT_CHOICE", "CHAIN_CONDUCTION",
]

## 帧类型 Token → FrameKind 枚举值（由 FRAME_KIND_TOKENS 的既定顺序派生，不重复维护）。
## F4-A（B v1.3.2 16.8 DEF-04）：持久化只保存稳定字符串 frame_type，
## 恢复时按本表白名单校验；未知类型一律拒绝，不按请求 token 猜测帧类型。
const FRAME_KINDS_BY_TOKEN := {
	"TURN": 0, "PHASE": 1, "CARD_USE": 2, "SLASH": 3, "DAMAGE": 4, "DYING": 5,
	"DEATH": 6, "DISCARD": 7, "TRICK": 8, "NULLIFY": 9, "JUDGMENT": 10,
	"PIN_DIAN": 11, "EFFECT_CHOICE": 12, "CHAIN_CONDUCTION": 13,
	# PLAY 是「出牌阶段帧」的持久化别名：日志仍以 PHASE 记录，但快照重建必须区分，
	# 因此 token→枚举 仍映射到 PHASE（1）。
	"PLAY": 1,
	# F4-B: stable persisted types for existing execution classes; existing enum values stay fixed.
	"EFFECT": 2, "MULTI_EFFECT": 2, "DELAYED_TRICK": 8, "VISION": 2, "RECAST": 1,
	"FAIRY": 12,
	"LONGGONG": 12,
	"JIANTIAN": 12,
	"QINBAISHENG": 12,
	"WUYONG": 12,
	"BOQING": 12,
	"QIHAI": 12,
	"HONGLIAN": 12,
	"LANDLORD": 12,
	"FENGJIUGE": 12,
	"WUSHUAI": 12,
}

## 帧持久化 schema 版本（B v1.3.2 16.8：持久化同时保存 frame_type 稳定字符串与
## frame_schema_version；未知类型／schema 组合一律拒绝加载）。
const FRAME_SCHEMA_VERSION := 1

## 帧类型 → schema 标识。未登记的帧类型不得进入快照。
const FRAME_SCHEMAS := {
	"TURN": "TURN.v1",
	"PHASE": "PHASE.v1",
	"CARD_USE": "CARD_USE.v1",
	"SLASH": "SLASH.v1",
	"DAMAGE": "DAMAGE.v1",
	"DYING": "DYING.v1",
	"DEATH": "DEATH.v1",
	"DISCARD": "DISCARD.v1",
	"TRICK": "TRICK.v1",
	"NULLIFY": "NULLIFY.v1",
	"JUDGMENT": "JUDGMENT.v1",
	"PIN_DIAN": "PIN_DIAN.v1",
	"EFFECT_CHOICE": "EFFECT_CHOICE.v1",
	"CHAIN_CONDUCTION": "CHAIN_CONDUCTION.v1",
	"EFFECT": "EFFECT.v1",
	"MULTI_EFFECT": "MULTI_EFFECT.v1",
	"DELAYED_TRICK": "DELAYED_TRICK.v1",
	"VISION": "VISION.v1",
	"RECAST": "RECAST.v1",
	"PLAY": "PLAY.v1",
	"FAIRY": "FAIRY.v1",
	"LONGGONG": "LONGGONG.v1",
	"JIANTIAN": "JIANTIAN.v1",
	"QINBAISHENG": "QINBAISHENG.v1",
	"WUYONG": "WUYONG.v1",
	"BOQING": "BOQING.v1",
	"QIHAI": "QIHAI.v1",
	"HONGLIAN": "HONGLIAN.v1",
	"LANDLORD": "LANDLORD.v1",
	"FENGJIUGE": "FENGJIUGE.v1",
	"WUSHUAI": "WUSHUAI.v1",
}


## 某帧类型的持久化 schema 标识；未登记的类型返回空串（调用方必须据此拒绝加载）。
static func frame_schema_of(frame_type: String) -> String:
	return String(FRAME_SCHEMAS.get(frame_type, ""))


## 帧类型 Token 是否已登记（持久化恢复前的类型白名单校验）。
static func is_known_frame_type(frame_type: String) -> bool:
	return FRAME_KINDS_BY_TOKEN.has(frame_type)


## 帧类型 Token → FrameKind 枚举值；未知返回 -1。
static func frame_kind_from_token(frame_type: String) -> int:
	if not FRAME_KINDS_BY_TOKEN.has(frame_type):
		return -1
	return int(FRAME_KINDS_BY_TOKEN[frame_type])

## 动作种类 Token。
const ACTION_KIND_TOKENS := ["USE_CARD", "PLAY_CARD", "PASS", "RECAST", "VISION_SLASH"]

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

## 玩家存活状态标记（A v1.6 2.4 状态标记列）。
## F3 增量（A v1.8 2.4「状态标记：翻面、横置（铁索）、酒、额外回合等」）：
##   FLIPPED —— 翻面（A 2.11：轮到该角色回合开始时翻回正面并跳过该回合）
##   CHAINED —— 横置 / 铁索连环（A 2.11：属性伤害结算完毕后传导给其他横置角色并各自重置）
##   JIU_*   —— 酒的两条独立通道（A v1.8 3.2 / B 14.2）：
##              出牌增伤每回合每角色限 1 次；濒死自救不限次数且不占增伤额度。
enum StateFlag {
	DYING,          ## 濒死中（体力值不大于 0）
	DEAD,           ## 已阵亡
	FLIPPED,        ## 翻面（跳过下一个回合）
	CHAINED,        ## 横置（铁索连环）
	JIU_BOOST_USED, ## 本回合已使用增伤酒（每回合每角色 1 次）
	JIU_BOOST_READY,## 增伤标记已生效，等待下一张杀消耗
}

## 状态标记 Token。
const STATE_FLAG_TOKENS := [
	"DYING", "DEAD", "FLIPPED", "CHAINED", "JIU_BOOST_USED", "JIU_BOOST_READY",
]

## 酒的效果模式（A v1.8 3.2 / B 14.2：由规则上下文限定，二者不得串用）。
enum JiuMode {
	NOT_APPLICABLE,  ## 非酒上下文
	DAMAGE_BOOST,    ## 出牌阶段的增伤模式：设置下一张杀的伤害标记，不回复体力
	SELF_RESCUE,     ## 本人濒死救援模式：只回复 1 点体力，不设置增伤标记
}

## 酒模式 Token。
const JIU_MODE_TOKENS := ["NOT_APPLICABLE", "DAMAGE_BOOST", "SELF_RESCUE"]

## 阶段跳过标记的 Token 表（A v1.6 2.5：阶段可以被技能跳过；跳过时不产生该阶段的时机）。
## 由乐不思蜀（跳过出牌阶段）、兵粮寸断（跳过摸牌阶段）与翻面（跳过整个回合）产生。
const PHASE_SKIP_FLAG_TOKENS := [
	"SKIP_PREPARE", "SKIP_JUDGMENT", "SKIP_DRAW", "SKIP_PLAY", "SKIP_DISCARD", "SKIP_FINISH",
]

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


## 某个阶段的「跳过」标记 Token（A v1.6 2.5：阶段可以被跳过；跳过时不产生该阶段时机）。
## phase 取 Phase 枚举；越界返回空串。
static func phase_skip_flag_token(phase: int) -> StringName:
	if phase < 0 or phase >= PHASE_SKIP_FLAG_TOKENS.size():
		return &""
	return StringName(PHASE_SKIP_FLAG_TOKENS[phase])


## 酒模式的 Token（A v1.8 3.2 / B 14.2）。
static func jiu_mode_token(mode: int) -> String:
	if mode < 0 or mode >= JIU_MODE_TOKENS.size():
		return "UNKNOWN"
	return JIU_MODE_TOKENS[mode]
