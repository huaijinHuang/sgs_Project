extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const HANDLERS_DIR := 'res://src/rules/effects/handlers'
const BASIC_CARDS_PATH := 'res://src/rules/effects/handlers/basic_cards.gd'
const INSTANT_TRICKS_PATH := 'res://src/rules/effects/handlers/instant_tricks.gd'
const DELAYED_TRICKS_PATH := 'res://src/rules/effects/handlers/delayed_tricks.gd'
const EQUIPMENT_PATH := 'res://src/rules/effects/handlers/equipment.gd'
const TREASURE_PATH := 'res://src/rules/effects/handlers/treasure.gd'
const HANDLER_CLASS_TABLE := {
	BASIC_CARDS_PATH : [ 'DodgeEffect' , 'FireSlashEffect' , 'PeachEffect' , 'SlashEffect' ,
		'ThunderSlashEffect' , 'WineEffect' ] ,
	INSTANT_TRICKS_PATH : [ 'ArrowRainEffect' , 'BorrowedSwordEffect' , 'ChainEffect' ,
		'DismantleEffect' , 'DrawTwoEffect' , 'DuelEffect' , 'FireAttackEffect' ,
		'HarvestEffect' , 'NullifyEffect' , 'PeachGardenEffect' , 'SnatchEffect' ,
		'SouthernInvasionEffect' ] ,
	DELAYED_TRICKS_PATH : [ 'IndulgenceEffect' , 'LightningEffect' , 'SupplyShortageEffect' ] ,
}
var _bindings : Dictionary = { }
var _shared_bindings : Dictionary = { }
var load_errors : PackedStringArray = PackedStringArray ( )
var loaded : bool = false
func load_all ( ) -> void :
	_bindings . clear ( )
	_shared_bindings . clear ( )
	load_errors = PackedStringArray ( )
	loaded = false
	_register_file ( BASIC_CARDS_PATH )
	_register_file ( INSTANT_TRICKS_PATH )
	_register_file ( DELAYED_TRICKS_PATH )
	loaded = true
func _register_file ( path : String ) -> void :
	var script : Resource = load ( path )
	if script == null :
		load_errors . append ( '效果处理器脚本加载失败：%s' % path )
		return
	var script_obj : GDScript = script
	if not HANDLER_CLASS_TABLE . has ( path ) :
		load_errors . append ( '效果处理器脚本未在 HANDLER_CLASS_TABLE 登记：%s' % path )
		return
	var class_names : Array = HANDLER_CLASS_TABLE [ path ]
	for class_name_text in class_names :
		var instance : RefCounted = _instantiate ( script_obj , str ( class_name_text ) )
		if instance == null :
			load_errors . append ( '无法实例化效果处理器类：%s（%s）' % [ str ( class_name_text ) , path ] )
			continue
		var key : StringName = instance . effect_id ( )
		if key == &'' :
			load_errors . append ( '效果处理器类 %s 未声明 effect_id（%s）' % [ str ( class_name_text ) , path ] )
			continue
		if _bindings . has ( key ) :
			load_errors . append ( 'effect_id 重复绑定：%s（%s 与 %s）' % [
				String ( key ) , String ( _bindings [ key ] [ 'file' ] ) , path ,
			] )
			continue
		_bindings [ key ] = {
			'script' : script_obj ,
			'class_name_text' : str ( class_name_text ) ,
			'file' : path ,
		}
func _instantiate ( script : GDScript , class_name_text : String ) -> RefCounted :
	var consts : Dictionary = script . get_script_constant_map ( )
	if not consts . has ( class_name_text ) :
		return null
	var inner : Variant = consts [ class_name_text ]
	if not ( inner is GDScript ) :
		return null
	var inner_script : GDScript = inner
	return inner_script . new ( )
func bind_catalog_definitions ( catalog : RefCounted ) -> bool :
	if catalog == null :
		return false
	var equipment_class : GDScript = _class_of_file ( EQUIPMENT_PATH , 'EquipmentEffect' )
	var treasure_class : GDScript = _class_of_file ( TREASURE_PATH , 'TreasureEffect' )
	if equipment_class == null or treasure_class == null :
		load_errors . append ( '装备牌或宝物牌处理器类未找到' )
		return false
	var ok := true
	for definition_id_value in catalog . definition_ids ( ) :
		var definition_id := StringName ( str ( definition_id_value ) )
		var definition : RefCounted = catalog . definition ( definition_id )
		if definition == null :
			continue
		var effect_id : StringName = definition . effect_id
		if effect_id == &'' :
			continue
		if _bindings . has ( effect_id ) :
			continue
		if definition . card_class == CardEnums . CardClass . EQUIPMENT :
			_shared_bindings [ effect_id ] = {
				'script' : equipment_class ,
				'bound_effect_id' : effect_id ,
				'file' : EQUIPMENT_PATH ,
			}
		elif definition . card_class == CardEnums . CardClass . TREASURE :
			_shared_bindings [ effect_id ] = {
				'script' : treasure_class ,
				'bound_effect_id' : effect_id ,
				'file' : TREASURE_PATH ,
			}
		else :
			ok = false
			load_errors . append ( '牌定义 %s 的 effect_id=%s 没有绑定的效果处理器' % [
				String ( definition_id ) , String ( effect_id ) ,
			] )
	return ok
func _class_of_file ( path : String , class_name_text : String ) -> GDScript :
	var script : Resource = load ( path )
	if script == null :
		return null
	var consts : Dictionary = ( script as GDScript ) . get_script_constant_map ( )
	if not consts . has ( class_name_text ) :
		return null
	var value : Variant = consts [ class_name_text ]
	if value is GDScript :
		return value
	return null
func missing_effect_ids ( catalog : RefCounted ) -> Array :
	var missing : Array = [ ]
	if catalog == null :
		return missing
	for definition_id_value in catalog . definition_ids ( ) :
		var definition : RefCounted = catalog . definition ( StringName ( str ( definition_id_value ) ) )
		if definition == null :
			continue
		var effect_id : StringName = definition . effect_id
		if effect_id == &'' :
			continue
		if not is_registered ( effect_id ) :
			missing . append ( String ( effect_id ) )
	missing . sort ( )
	return missing
func is_registered ( effect_id : StringName ) -> bool :
	return _bindings . has ( effect_id ) or _shared_bindings . has ( effect_id )
func binding_count ( ) -> int :
	return _bindings . size ( ) + _shared_bindings . size ( )
func registered_effect_ids ( ) -> Array :
	var ids : Array = [ ]
	for key in _bindings . keys ( ) :
		ids . append ( String ( key ) )
	for key in _shared_bindings . keys ( ) :
		ids . append ( String ( key ) )
	ids . sort ( )
	return ids
func create_handler ( effect_id : StringName , host : RefCounted , p_context : Dictionary ) -> RefCounted :
	var entry : Dictionary = { }
	if _bindings . has ( effect_id ) :
		entry = _bindings [ effect_id ]
	elif _shared_bindings . has ( effect_id ) :
		entry = _shared_bindings [ effect_id ]
	else :
		return null
	var script : GDScript = entry [ 'script' ]
	var class_name_text := str ( entry . get ( 'class_name_text' , '' ) )
	var handler : RefCounted = _instantiate ( script , class_name_text )
	if handler == null :
		load_errors . append ( '效果处理器实例化失败：effect_id=%s class=%s file=%s' % [
			String ( effect_id ) , class_name_text , str ( entry . get ( 'file' , '' ) ) ,
		] )
		return null
	if not handler . has_method ( 'initialize' ) :
		load_errors . append ( '效果处理器缺少 initialize：effect_id=%s class=%s file=%s' % [
			String ( effect_id ) , class_name_text , str ( entry . get ( 'file' , '' ) ) ,
		] )
		return null
	if entry . has ( 'bound_effect_id' ) :
		handler . bound_effect_id = entry [ 'bound_effect_id' ]
	handler . initialize ( host , p_context )
	return handler
func create_handler_for_card ( card_id_value : int , host : RefCounted , p_context : Dictionary ) -> RefCounted :
	var instance : RefCounted = host . store . card ( card_id_value )
	if instance == null :
		return null
	var definition : RefCounted = host . catalog . definition ( instance . definition_id )
	if definition == null :
		return null
	var merged : Dictionary = p_context . duplicate ( true )
	merged [ 'card_id' ] = card_id_value
	merged [ 'definition_id' ] = String ( instance . definition_id )
	return create_handler ( definition . effect_id , host , merged )
