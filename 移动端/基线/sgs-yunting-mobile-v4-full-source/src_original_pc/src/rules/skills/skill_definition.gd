extends RefCounted
enum SkillType {
	TRIGGERED ,
	ACTIVE ,
	VISION ,
	LOCKED ,
	LIMITED ,
	AWAKENING ,
	LORD ,
}
const SKILL_TYPE_TOKENS := {
	'triggered' : SkillType . TRIGGERED ,
	'active' : SkillType . ACTIVE ,
	'vision' : SkillType . VISION ,
	'locked' : SkillType . LOCKED ,
	'limited' : SkillType . LIMITED ,
	'awakening' : SkillType . AWAKENING ,
	'lord' : SkillType . LORD ,
}
enum UsageLimit {
	UNLIMITED ,
	ONCE_PER_TURN ,
	ONCE_PER_PHASE ,
	ONCE_PER_GAME ,
}
const USAGE_LIMIT_TOKENS := {
	'unlimited' : UsageLimit . UNLIMITED ,
	'once_per_turn' : UsageLimit . ONCE_PER_TURN ,
	'once_per_phase' : UsageLimit . ONCE_PER_PHASE ,
	'once_per_game' : UsageLimit . ONCE_PER_GAME ,
}
const DECLARED_TIMINGS := [
	'PHASE_START' , 'PHASE_END' , 'ON_DRAW' , 'CARD_USING' , 'CARD_USE_FINISHED' ,
	'CARD_RESPONDING' , 'CARD_RESPONDED' , 'TARGET_CONFIRMED' , 'BEFORE_CAUSE_DAMAGE' ,
	'BEFORE_RECEIVE_DAMAGE' , 'AFTER_RECEIVE_DAMAGE' , 'BEFORE_JUDGMENT_EFFECTIVE' ,
	'AFTER_JUDGMENT_EFFECTIVE' , 'ON_DEATH' , 'AFTER_LEAVING_EQUIPMENT' , 'AFTER_SLASH_DODGED' ,
]
var definition_id : StringName = &''
var text_key : StringName = &''
var display_name : String = ''
var skill_type : int = SkillType . TRIGGERED
var timings : PackedStringArray = PackedStringArray ( )
var mandatory : bool = false
var usage_limit : int = UsageLimit . UNLIMITED
var is_public : bool = true
var description : String = ''
var effect_id : StringName = &''
var requires_lord : bool = false
var is_test_only : bool = false
var parse_errors : PackedStringArray = PackedStringArray ( )
func load_from_dict ( data : Dictionary ) -> void :
	parse_errors = PackedStringArray ( )
	timings = PackedStringArray ( )
	definition_id = StringName ( str ( data . get ( 'skill_id' , '' ) ) )
	text_key = StringName ( str ( data . get ( 'text_key' , '' ) ) )
	display_name = str ( data . get ( 'display_name' , '' ) )
	description = str ( data . get ( 'description' , '' ) )
	effect_id = StringName ( str ( data . get ( 'effect_id' , '' ) ) )
	is_test_only = bool ( data . get ( 'test_only' , false ) )
	if definition_id == &'' :
		parse_errors . append ( 'skill_id 缺失' )
	var type_token := str ( data . get ( 'skill_type' , 'triggered' ) )
	if not SKILL_TYPE_TOKENS . has ( type_token ) :
		parse_errors . append ( '未知 skill_type：%s' % type_token )
	else :
		skill_type = int ( SKILL_TYPE_TOKENS [ type_token ] )
	var limit_token := str ( data . get ( 'usage_limit' , 'unlimited' ) )
	if not USAGE_LIMIT_TOKENS . has ( limit_token ) :
		parse_errors . append ( '未知 usage_limit：%s' % limit_token )
	else :
		usage_limit = int ( USAGE_LIMIT_TOKENS [ limit_token ] )
	mandatory = bool ( data . get ( 'mandatory' , skill_type == SkillType . LOCKED ) )
	requires_lord = bool ( data . get ( 'requires_lord' , skill_type == SkillType . LORD ) )
	var timing_value : Variant = data . get ( 'timings' , [ ] )
	if timing_value is Array :
		for token in timing_value :
			var timing := str ( token )
			if not DECLARED_TIMINGS . has ( timing ) :
				parse_errors . append ( '未登记的技能时机：%s' % timing )
				continue
			timings . append ( timing )
	if skill_type == SkillType . TRIGGERED or skill_type == SkillType . LOCKED or skill_type == SkillType . AWAKENING :
		if timings . is_empty ( ) :
			parse_errors . append ( '触发技／锁定技／觉醒技必须声明至少一个触发时机' )
func type_token ( ) -> String :
	for token in SKILL_TYPE_TOKENS . keys ( ) :
		if int ( SKILL_TYPE_TOKENS [ token ] ) == skill_type :
			return String ( token )
	return 'unknown'
func usage_limit_token ( ) -> String :
	for token in USAGE_LIMIT_TOKENS . keys ( ) :
		if int ( USAGE_LIMIT_TOKENS [ token ] ) == usage_limit :
			return String ( token )
	return 'unknown'
func to_dict ( ) -> Dictionary :
	return {
		'skill_id' : String ( definition_id ) ,
		'text_key' : String ( text_key ) ,
		'display_name' : display_name ,
		'skill_type' : type_token ( ) ,
		'timings' : Array ( timings ) ,
		'mandatory' : mandatory ,
		'usage_limit' : usage_limit_token ( ) ,
		'is_public' : is_public ,
		'description' : description ,
		'effect_id' : String ( effect_id ) ,
		'requires_lord' : requires_lord ,
		'is_test_only' : is_test_only ,
	}
