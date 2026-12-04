extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
var instance_id : int = -1
var definition_id : StringName = &''
var suit : int = CardEnums . SUIT_NONE
var rank : int = CardEnums . RANK_NONE
var current_zone_id : StringName = &''
var source_set : StringName = &''
var transient_pool_id : int = 0
var durability : int = -1
var parse_errors : PackedStringArray = PackedStringArray ( )
func load_from_dict ( data : Dictionary ) -> void :
	parse_errors = PackedStringArray ( )
	instance_id = int ( data . get ( 'instance_id' , -1 ) )
	definition_id = StringName ( str ( data . get ( 'definition_id' , '' ) ) )
	source_set = StringName ( str ( data . get ( 'source_set' , '' ) ) )
	durability = 5 if definition_id == &'jiantian_ta' else -1
	if instance_id < 0 :
		parse_errors . append ( 'instance_id 缺失或非法：%s' % str ( data . get ( 'instance_id' , null ) ) )
	if definition_id == &'' :
		parse_errors . append ( 'definition_id 缺失' )
	var suit_value : Variant = data . get ( 'suit' , null )
	if suit_value == null :
		suit = CardEnums . SUIT_NONE
	else :
		suit = CardEnums . suit_from_token ( str ( suit_value ) )
		if suit == CardEnums . SUIT_NONE :
			parse_errors . append ( '未知花色记号：%s' % str ( suit_value ) )
	var rank_value : Variant = data . get ( 'rank' , null )
	if rank_value == null :
		rank = CardEnums . RANK_NONE
	else :
		rank = CardEnums . rank_from_token ( str ( rank_value ) )
		if rank == CardEnums . RANK_NONE :
			parse_errors . append ( '未知点数记号：%s' % str ( rank_value ) )
	if has_suit ( ) != has_rank ( ) :
		parse_errors . append ( '花色与点数必须同时存在或同时为无' )
func has_suit ( ) -> bool :
	return CardEnums . is_valid_suit ( suit )
func has_rank ( ) -> bool :
	return CardEnums . is_valid_rank ( rank )
func face_key ( ) -> String :
	return '%s|%d|%d' % [ String ( definition_id ) , suit , rank ]
func face_label ( display_name : String ) -> String :
	return '%s%s %s' % [ CardEnums . suit_label ( suit ) , CardEnums . rank_label ( rank ) , display_name ]
func to_dict ( ) -> Dictionary :
	return {
		'instance_id' : instance_id ,
		'definition_id' : String ( definition_id ) ,
		'suit' : suit ,
		'rank' : rank ,
		'current_zone_id' : String ( current_zone_id ) ,
		'source_set' : String ( source_set ) ,
		'transient_pool_id' : transient_pool_id ,
		'durability' : durability ,
	}
