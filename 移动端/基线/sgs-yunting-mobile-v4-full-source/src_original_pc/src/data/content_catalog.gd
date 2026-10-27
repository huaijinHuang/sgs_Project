extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
var catalog_id : StringName = &''
var definitions : Dictionary = { }
var texts : Dictionary = { }
var load_errors : PackedStringArray = PackedStringArray ( )
func add_definition ( definition : RefCounted ) -> void :
	var key : StringName = definition . definition_id
	if key == &'' :
		load_errors . append ( '存在 definition_id 为空的定义' )
		return
	if definitions . has ( key ) :
		load_errors . append ( '定义 ID 重复：%s' % String ( key ) )
		return
	definitions [ key ] = definition
	for message in definition . parse_errors :
		load_errors . append ( '定义 %s：%s' % [ String ( key ) , message ] )
func add_text ( key : StringName , value : String ) -> void :
	if texts . has ( key ) :
		load_errors . append ( '文案键重复：%s' % String ( key ) )
		return
	texts [ key ] = value
func definition ( definition_id : StringName ) -> RefCounted :
	if definitions . has ( definition_id ) :
		return definitions [ definition_id ]
	return null
func has_definition ( definition_id : StringName ) -> bool :
	return definitions . has ( definition_id )
func definition_count ( ) -> int :
	return definitions . size ( )
func text_for ( text_key : StringName ) -> String :
	if texts . has ( text_key ) :
		return String ( texts [ text_key ] )
	return ''
func display_name ( definition_id : StringName ) -> String :
	var item := definition ( definition_id )
	if item == null :
		return String ( definition_id )
	var name_text := text_for ( item . text_key )
	if name_text == '' :
		return String ( definition_id )
	return name_text
func card_class_of ( definition_id : StringName ) -> int :
	var item := definition ( definition_id )
	if item == null :
		return -1
	return item . card_class
func equip_slot_of ( definition_id : StringName ) -> int :
	var item := definition ( definition_id )
	if item == null :
		return CardEnums . EquipSlot . NOT_APPLICABLE
	return item . equip_slot
func default_destination_of ( definition_id : StringName ) -> int :
	var item := definition ( definition_id )
	if item == null :
		return -1
	return item . default_destination
func attack_range_of ( definition_id : StringName ) -> int :
	var item := definition ( definition_id )
	if item == null :
		return -1
	return item . attack_range
func is_delayed_trick ( definition_id : StringName ) -> bool :
	var item := definition ( definition_id )
	if item == null :
		return false
	return item . is_delayed_trick ( )
func trick_timing_of ( definition_id : StringName ) -> int :
	var item := definition ( definition_id )
	if item == null :
		return CardEnums . TrickTiming . NOT_APPLICABLE
	return item . trick_timing
func is_treasure ( definition_id : StringName ) -> bool :
	var item := definition ( definition_id )
	if item == null :
		return false
	return item . is_treasure ( )
func tags_of ( definition_id : StringName ) -> PackedStringArray :
	var item := definition ( definition_id )
	if item == null :
		return PackedStringArray ( )
	return item . tags
func contains_test_definitions ( ) -> bool :
	for key in definitions . keys ( ) :
		if definitions [ key ] . is_test_only :
			return true
	return false
func test_definition_ids ( ) -> Array :
	var result : Array = [ ]
	for key in definitions . keys ( ) :
		if definitions [ key ] . is_test_only :
			result . append ( String ( key ) )
	result . sort ( )
	return result
func definition_ids ( ) -> Array :
	var result : Array = [ ]
	for key in definitions . keys ( ) :
		result . append ( String ( key ) )
	result . sort ( )
	return result
func display_name_index ( ) -> Dictionary :
	var index := { }
	for key in definitions . keys ( ) :
		var name_text := display_name ( key )
		if index . has ( name_text ) :
			load_errors . append ( '文案显示名重复：%s（定义 %s 与 %s）' % [
				name_text , String ( index [ name_text ] ) , String ( key ) ,
			] )
			index . erase ( name_text )
		else :
			index [ name_text ] = key
	return index
