extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
var definition_id : StringName = &''
var text_key : StringName = &''
var card_class : int = -1
var trick_timing : int = CardEnums . TrickTiming . NOT_APPLICABLE
var equip_slot : int = CardEnums . EquipSlot . NOT_APPLICABLE
var default_destination : int = -1
var attack_range : int = -1
var damage_attribute : int = CardEnums . DamageAttribute . NONE
var target_rule : Dictionary = { }
var effect_id : StringName = &''
var tags : PackedStringArray = PackedStringArray ( )
var is_test_only : bool = false
var parse_errors : PackedStringArray = PackedStringArray ( )
func load_from_dict ( data : Dictionary , test_only : bool = false ) -> void :
	parse_errors = PackedStringArray ( )
	tags = PackedStringArray ( )
	is_test_only = test_only
	definition_id = StringName ( str ( data . get ( 'definition_id' , '' ) ) )
	text_key = StringName ( str ( data . get ( 'text_key' , '' ) ) )
	effect_id = StringName ( str ( data . get ( 'effect_id' , '' ) ) )
	if definition_id == &'' :
		parse_errors . append ( 'definition_id 缺失' )
	if text_key == &'' :
		parse_errors . append ( 'text_key 缺失' )
	var class_token := str ( data . get ( 'card_class' , '' ) )
	card_class = CardEnums . card_class_from_token ( class_token )
	if card_class < 0 :
		parse_errors . append ( '未知 card_class：%s' % class_token )
	var timing_value : Variant = data . get ( 'trick_timing' , null )
	if timing_value == null :
		trick_timing = CardEnums . TrickTiming . NOT_APPLICABLE
	else :
		trick_timing = CardEnums . trick_timing_from_token ( str ( timing_value ) )
		if trick_timing < 0 :
			parse_errors . append ( '未知 trick_timing：%s' % str ( timing_value ) )
	var slot_value : Variant = data . get ( 'equip_slot' , null )
	if slot_value == null :
		equip_slot = CardEnums . EquipSlot . NOT_APPLICABLE
	else :
		equip_slot = CardEnums . equip_slot_from_token ( str ( slot_value ) )
		if equip_slot < 0 :
			parse_errors . append ( '未知 equip_slot：%s' % str ( slot_value ) )
	var destination_token := str ( data . get ( 'default_destination' , '' ) )
	default_destination = CardEnums . zone_kind_from_token ( destination_token )
	if default_destination < 0 :
		parse_errors . append ( '未知 default_destination：%s' % destination_token )
	var range_value : Variant = data . get ( 'attack_range' , null )
	if range_value == null :
		attack_range = -1
	else :
		attack_range = int ( range_value )
	damage_attribute = CardEnums . damage_attribute_from_token (
		str ( data . get ( 'damage_attribute' , 'none' ) )
	)
	if damage_attribute < 0 :
		parse_errors . append ( '未知 damage_attribute' )
	var rule_value : Variant = data . get ( 'target_rule' , null )
	if typeof ( rule_value ) == TYPE_DICTIONARY :
		var rule_dict : Dictionary = rule_value
		target_rule = rule_dict . duplicate ( true )
	else :
		parse_errors . append ( 'target_rule 缺失或不是对象' )
	var tags_value : Variant = data . get ( 'tags' , null )
	if typeof ( tags_value ) == TYPE_ARRAY :
		var tag_list : Array = tags_value
		for tag in tag_list :
			tags . append ( str ( tag ) )
	else :
		parse_errors . append ( 'tags 缺失或不是数组' )
func card_class_label ( ) -> String :
	return CardEnums . card_class_label ( card_class )
func is_treasure ( ) -> bool :
	return card_class == CardEnums . CardClass . TREASURE
func is_equipment ( ) -> bool :
	return card_class == CardEnums . CardClass . EQUIPMENT
func is_delayed_trick ( ) -> bool :
	return card_class == CardEnums . CardClass . TRICK and trick_timing == CardEnums . TrickTiming . DELAYED
func has_equip_slot ( ) -> bool :
	return equip_slot >= CardEnums . EquipSlot . WEAPON and equip_slot <= CardEnums . EquipSlot . MOUNT_MINUS
func to_dict ( ) -> Dictionary :
	return {
		'definition_id' : String ( definition_id ) ,
		'text_key' : String ( text_key ) ,
		'card_class' : card_class ,
		'trick_timing' : trick_timing ,
		'equip_slot' : equip_slot ,
		'default_destination' : default_destination ,
		'attack_range' : attack_range ,
		'damage_attribute' : damage_attribute ,
		'target_rule' : target_rule . duplicate ( true ) ,
		'effect_id' : String ( effect_id ) ,
		'tags' : Array ( tags ) ,
		'is_test_only' : is_test_only ,
	}
