extends RefCounted
const ModeConfigScript = preload ( 'res://src/data/mode_config.gd' )
const MODE_ID_5 := &'classic_identity_5'
const MODE_ID_8 := &'classic_identity_8'
const VICTORY_STRATEGY_ID := &'classic_identity'
const IDENTITY_LORD := &'lord'
const IDENTITY_LOYALIST := &'loyalist'
const IDENTITY_REBEL := &'rebel'
const IDENTITY_SPY := &'spy'
const CAMP_LORD := &'camp_lord'
const CAMP_REBEL := &'camp_rebel'
const CAMP_SPY := &'camp_spy'
static func classic_identity_5 ( ) -> RefCounted :
	var mode : RefCounted = ModeConfigScript . new ( )
	mode . mode_id = MODE_ID_5
	mode . display_name = '经典身份局·5 人局'
	mode . min_players = 5
	mode . max_players = 5
	mode . starting_hand_size = 4
	mode . lord_max_health_bonus = 1
	mode . lord_identity_id = IDENTITY_LORD
	mode . identities = _identity_definitions ( )
	mode . camps = _camp_definitions ( )
	mode . identity_counts_by_players = {
		5 : {
			IDENTITY_LORD : 1 ,
			IDENTITY_LOYALIST : 1 ,
			IDENTITY_REBEL : 2 ,
			IDENTITY_SPY : 1 ,
		} ,
	}
	mode . identity_to_camp = _identity_to_camp_map ( )
	mode . victory_strategy_id = VICTORY_STRATEGY_ID
	return mode
static func classic_identity_8 ( ) -> RefCounted :
	var mode : RefCounted = ModeConfigScript . new ( )
	mode . mode_id = MODE_ID_8
	mode . display_name = '经典身份局·8 人局'
	mode . min_players = 8
	mode . max_players = 8
	mode . starting_hand_size = 4
	mode . lord_max_health_bonus = 1
	mode . lord_identity_id = IDENTITY_LORD
	mode . identities = _identity_definitions ( )
	mode . camps = _camp_definitions ( )
	mode . identity_counts_by_players = {
		8 : {
			IDENTITY_LORD : 1 ,
			IDENTITY_LOYALIST : 2 ,
			IDENTITY_REBEL : 4 ,
			IDENTITY_SPY : 1 ,
		} ,
	}
	mode . identity_to_camp = _identity_to_camp_map ( )
	mode . victory_strategy_id = VICTORY_STRATEGY_ID
	return mode
static func by_id ( mode_id : StringName ) -> RefCounted :
	match mode_id :
		MODE_ID_5 :
			return classic_identity_5 ( )
		MODE_ID_8 :
			return classic_identity_8 ( )
	return null
static func mode_ids ( ) -> Array :
	return [ MODE_ID_5 , MODE_ID_8 ]
static func _identity_definitions ( ) -> Array :
	return [
		{
			'identity_id' : IDENTITY_LORD ,
			'label' : '主公' ,
			'camp_id' : CAMP_LORD ,
			'is_lord' : true ,
			'is_public' : true ,
		} ,
		{
			'identity_id' : IDENTITY_LOYALIST ,
			'label' : '忠臣' ,
			'camp_id' : CAMP_LORD ,
			'is_lord' : false ,
			'is_public' : false ,
		} ,
		{
			'identity_id' : IDENTITY_REBEL ,
			'label' : '反贼' ,
			'camp_id' : CAMP_REBEL ,
			'is_lord' : false ,
			'is_public' : false ,
		} ,
		{
			'identity_id' : IDENTITY_SPY ,
			'label' : '内奸' ,
			'camp_id' : CAMP_SPY ,
			'is_lord' : false ,
			'is_public' : false ,
		} ,
	]
static func _camp_definitions ( ) -> Array :
	return [
		{
			'camp_id' : CAMP_LORD ,
			'label' : '主公阵营' ,
			'identity_ids' : [ IDENTITY_LORD , IDENTITY_LOYALIST ] ,
		} ,
		{
			'camp_id' : CAMP_REBEL ,
			'label' : '反贼阵营' ,
			'identity_ids' : [ IDENTITY_REBEL ] ,
		} ,
		{
			'camp_id' : CAMP_SPY ,
			'label' : '内奸阵营' ,
			'identity_ids' : [ IDENTITY_SPY ] ,
		} ,
	]
static func _identity_to_camp_map ( ) -> Dictionary :
	var mapping : Dictionary = { }
	for camp in _camp_definitions ( ) :
		var camp_id := StringName ( camp [ 'camp_id' ] )
		var identity_ids : Array = camp [ 'identity_ids' ]
		for identity_id in identity_ids :
			mapping [ StringName ( identity_id ) ] = camp_id
	return mapping
