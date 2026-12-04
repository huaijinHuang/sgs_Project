extends RefCounted
enum Phase {
	PREPARE ,
	JUDGMENT ,
	DRAW ,
	PLAY ,
	DISCARD ,
	FINISH ,
}
const PHASE_LABELS := [ '准备阶段' , '判定阶段' , '摸牌阶段' , '出牌阶段' , '弃牌阶段' , '结束阶段' ]
enum ActionKind {
	USE_CARD ,
	PLAY_CARD ,
	PASS ,
	RECAST ,
	VISION_SLASH ,
}
enum ChoiceKind {
	CHOOSE_ACTION ,
	CHOOSE_CARDS ,
	CHOOSE_TARGETS ,
	CHOOSE_OPTION ,
	CONFIRM_SKILL ,
	JUDGMENT_CHOICE ,
}
const CHOICE_KIND_TOKENS := [
	'CHOOSE_ACTION' , 'CHOOSE_CARDS' , 'CHOOSE_TARGETS' , 'CHOOSE_OPTION' ,
	'CONFIRM_SKILL' , 'JUDGMENT_CHOICE' ,
]
enum FrameKind {
	TURN ,
	PHASE ,
	CARD_USE ,
	SLASH ,
	DAMAGE ,
	DYING ,
	DEATH ,
	DISCARD ,
	TRICK ,
	NULLIFY ,
	JUDGMENT ,
	PIN_DIAN ,
	EFFECT_CHOICE ,
	CHAIN_CONDUCTION ,
}
const FRAME_KIND_TOKENS := [
	'TURN' , 'PHASE' , 'CARD_USE' , 'SLASH' , 'DAMAGE' , 'DYING' , 'DEATH' , 'DISCARD' ,
	'TRICK' , 'NULLIFY' , 'JUDGMENT' , 'PIN_DIAN' , 'EFFECT_CHOICE' , 'CHAIN_CONDUCTION' ,
]
const FRAME_KINDS_BY_TOKEN := {
	'TURN' : 0 , 'PHASE' : 1 , 'CARD_USE' : 2 , 'SLASH' : 3 , 'DAMAGE' : 4 , 'DYING' : 5 ,
	'DEATH' : 6 , 'DISCARD' : 7 , 'TRICK' : 8 , 'NULLIFY' : 9 , 'JUDGMENT' : 10 ,
	'PIN_DIAN' : 11 , 'EFFECT_CHOICE' : 12 , 'CHAIN_CONDUCTION' : 13 ,
	'PLAY' : 1 ,
	'EFFECT' : 2 , 'MULTI_EFFECT' : 2 , 'DELAYED_TRICK' : 8 , 'VISION' : 2 , 'RECAST' : 1 ,
	'FAIRY' : 12 ,
	'LONGGONG' : 12 ,
	'JIANTIAN' : 12 ,
	'QINBAISHENG' : 12 ,
	'WUYONG' : 12 ,
	'BOQING' : 12 ,
}
const FRAME_SCHEMA_VERSION := 1
const FRAME_SCHEMAS := {
	'TURN' : 'TURN.v1' ,
	'PHASE' : 'PHASE.v1' ,
	'CARD_USE' : 'CARD_USE.v1' ,
	'SLASH' : 'SLASH.v1' ,
	'DAMAGE' : 'DAMAGE.v1' ,
	'DYING' : 'DYING.v1' ,
	'DEATH' : 'DEATH.v1' ,
	'DISCARD' : 'DISCARD.v1' ,
	'TRICK' : 'TRICK.v1' ,
	'NULLIFY' : 'NULLIFY.v1' ,
	'JUDGMENT' : 'JUDGMENT.v1' ,
	'PIN_DIAN' : 'PIN_DIAN.v1' ,
	'EFFECT_CHOICE' : 'EFFECT_CHOICE.v1' ,
	'CHAIN_CONDUCTION' : 'CHAIN_CONDUCTION.v1' ,
	'EFFECT' : 'EFFECT.v1' ,
	'MULTI_EFFECT' : 'MULTI_EFFECT.v1' ,
	'DELAYED_TRICK' : 'DELAYED_TRICK.v1' ,
	'VISION' : 'VISION.v1' ,
	'RECAST' : 'RECAST.v1' ,
	'PLAY' : 'PLAY.v1' ,
	'FAIRY' : 'FAIRY.v1' ,
	'LONGGONG' : 'LONGGONG.v1' ,
	'JIANTIAN' : 'JIANTIAN.v1' ,
	'QINBAISHENG' : 'QINBAISHENG.v1' ,
	'WUYONG' : 'WUYONG.v1' ,
	'BOQING' : 'BOQING.v1' ,
}
static func frame_schema_of ( frame_type : String ) -> String :
	return String ( FRAME_SCHEMAS . get ( frame_type , '' ) )
static func is_known_frame_type ( frame_type : String ) -> bool :
	return FRAME_KINDS_BY_TOKEN . has ( frame_type )
static func frame_kind_from_token ( frame_type : String ) -> int :
	if not FRAME_KINDS_BY_TOKEN . has ( frame_type ) :
		return -1
	return int ( FRAME_KINDS_BY_TOKEN [ frame_type ] )
const ACTION_KIND_TOKENS := [ 'USE_CARD' , 'PLAY_CARD' , 'PASS' , 'RECAST' , 'VISION_SLASH' ]
enum Reason {
	UNSPECIFIED ,
	TURN_PHASE ,
	SLASH_TARGET_RESPONSE ,
	RESCUE_DYING ,
	DEATH_DISCARD ,
	DISCARD_PHASE ,
	REBEL_REWARD ,
	LORD_PUNISH ,
}
const REASON_TOKENS := [
	'UNSPECIFIED' , 'TURN_PHASE' , 'SLASH_TARGET_RESPONSE' , 'RESCUE_DYING' ,
	'DEATH_DISCARD' , 'DISCARD_PHASE' , 'REBEL_REWARD' , 'LORD_PUNISH' ,
]
enum StateFlag {
	DYING ,
	DEAD ,
	FLIPPED ,
	CHAINED ,
	JIU_BOOST_USED ,
	JIU_BOOST_READY ,
}
const STATE_FLAG_TOKENS := [
	'DYING' , 'DEAD' , 'FLIPPED' , 'CHAINED' , 'JIU_BOOST_USED' , 'JIU_BOOST_READY' ,
]
enum JiuMode {
	NOT_APPLICABLE ,
	DAMAGE_BOOST ,
	SELF_RESCUE ,
}
const JIU_MODE_TOKENS := [ 'NOT_APPLICABLE' , 'DAMAGE_BOOST' , 'SELF_RESCUE' ]
const PHASE_SKIP_FLAG_TOKENS := [
	'SKIP_PREPARE' , 'SKIP_JUDGMENT' , 'SKIP_DRAW' , 'SKIP_PLAY' , 'SKIP_DISCARD' , 'SKIP_FINISH' ,
]
enum IdentityReveal {
	HIDDEN ,
	PUBLIC ,
	REVEALED ,
}
const IDENTITY_REVEAL_TOKENS := [ 'HIDDEN' , 'PUBLIC' , 'REVEALED' ]
static func phase_label ( phase : int ) -> String :
	if phase < 0 or phase >= PHASE_LABELS . size ( ) :
		return '未知阶段(%d)' % phase
	return PHASE_LABELS [ phase ]
static func is_valid_phase ( phase : int ) -> bool :
	return phase >= Phase . PREPARE and phase <= Phase . FINISH
static func choice_kind_token ( kind : int ) -> String :
	if kind < 0 or kind >= CHOICE_KIND_TOKENS . size ( ) :
		return 'UNKNOWN'
	return CHOICE_KIND_TOKENS [ kind ]
static func frame_kind_token ( kind : int ) -> String :
	if kind < 0 or kind >= FRAME_KIND_TOKENS . size ( ) :
		return 'UNKNOWN'
	return FRAME_KIND_TOKENS [ kind ]
static func action_kind_token ( kind : int ) -> String :
	if kind < 0 or kind >= ACTION_KIND_TOKENS . size ( ) :
		return 'UNKNOWN'
	return ACTION_KIND_TOKENS [ kind ]
static func reason_token ( reason : int ) -> String :
	if reason < 0 or reason >= REASON_TOKENS . size ( ) :
		return 'UNKNOWN'
	return REASON_TOKENS [ reason ]
static func state_flag_token ( flag : int ) -> String :
	if flag < 0 or flag >= STATE_FLAG_TOKENS . size ( ) :
		return 'UNKNOWN'
	return STATE_FLAG_TOKENS [ flag ]
static func phase_skip_flag_token ( phase : int ) -> StringName :
	if phase < 0 or phase >= PHASE_SKIP_FLAG_TOKENS . size ( ) :
		return &''
	return StringName ( PHASE_SKIP_FLAG_TOKENS [ phase ] )
static func jiu_mode_token ( mode : int ) -> String :
	if mode < 0 or mode >= JIU_MODE_TOKENS . size ( ) :
		return 'UNKNOWN'
	return JIU_MODE_TOKENS [ mode ]
