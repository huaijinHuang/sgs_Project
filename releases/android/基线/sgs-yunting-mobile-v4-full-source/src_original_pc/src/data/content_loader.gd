extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const CardDefinitionScript = preload ( 'res://src/data/card_definition.gd' )
const CardInstanceScript = preload ( 'res://src/data/card_instance.gd' )
const ContentCatalogScript = preload ( 'res://src/data/content_catalog.gd' )
const BASE_DEFINITIONS_PATH := 'res://data/cards/card_definitions.json'
const BASE_DECK_PATH := 'res://data/cards/basic_deck_160.json'
const BASE_TEXT_PATH := 'res://data/text/card_text_zh.json'
const FAIRY_CARDS_PATH := 'res://data/cards/fairy_outside_cards.json'
const TREASURE_TEST_PATH := 'res://tests/fixtures/treasure_test_cards.json'
const EXPECTATION_PATH := 'res://tests/fixtures/deck_expectation_from_a.json'
static func read_json_object ( path : String , errors : Array ) -> Dictionary :
	if not FileAccess . file_exists ( path ) :
		errors . append ( '文件不存在：%s' % path )
		return { }
	var file := FileAccess . open ( path , FileAccess . READ )
	if file == null :
		errors . append ( '无法打开文件：%s（错误码 %d）' % [ path , FileAccess . get_open_error ( ) ] )
		return { }
	var text : String = file . get_as_text ( )
	file . close ( )
	var parser := JSON . new ( )
	var error : int = parser . parse ( text )
	if error != OK :
		errors . append ( 'JSON 解析失败：%s 第 %d 行：%s' % [
			path , parser . get_error_line ( ) , parser . get_error_message ( ) ,
		] )
		return { }
	if typeof ( parser . data ) != TYPE_DICTIONARY :
		errors . append ( 'JSON 根节点不是对象：%s' % path )
		return { }
	return parser . data
static func load_definitions_into (
	catalog : RefCounted ,
	path : String ,
	test_only : bool ,
	errors : Array
) -> void :
	var data := read_json_object ( path , errors )
	if data . is_empty ( ) :
		return
	var rows : Variant = data . get ( 'definitions' , null )
	if typeof ( rows ) != TYPE_ARRAY :
		errors . append ( '定义文件缺少 definitions 数组：%s' % path )
		return
	var row_list : Array = rows
	for row in row_list :
		if typeof ( row ) != TYPE_DICTIONARY :
			errors . append ( '定义条目不是对象：%s' % path )
			continue
		var row_dict : Dictionary = row
		var definition : RefCounted = CardDefinitionScript . new ( )
		definition . load_from_dict ( row_dict , test_only )
		catalog . add_definition ( definition )
static func load_texts_into (
	catalog : RefCounted ,
	path : String ,
	errors : Array
) -> void :
	var data := read_json_object ( path , errors )
	if data . is_empty ( ) :
		return
	var rows : Variant = data . get ( 'texts' , null )
	if typeof ( rows ) != TYPE_DICTIONARY :
		errors . append ( '文案文件缺少 texts 对象：%s' % path )
		return
	var row_dict : Dictionary = rows
	for key in row_dict . keys ( ) :
		catalog . add_text ( StringName ( str ( key ) ) , str ( row_dict [ key ] ) )
static func load_card_instances ( path : String , errors : Array ) -> Array :
	var data := read_json_object ( path , errors )
	if data . is_empty ( ) :
		return [ ]
	var rows : Variant = data . get ( 'cards' , data . get ( 'instances' , null ) )
	if typeof ( rows ) != TYPE_ARRAY :
		errors . append ( '实体牌文件缺少 cards/instances 数组：%s' % path )
		return [ ]
	var row_list : Array = rows
	var result : Array = [ ]
	for row in row_list :
		if typeof ( row ) != TYPE_DICTIONARY :
			errors . append ( '实体牌条目不是对象：%s' % path )
			continue
		var row_dict : Dictionary = row
		var instance : RefCounted = CardInstanceScript . new ( )
		instance . load_from_dict ( row_dict )
		result . append ( instance )
	return result
static func load_base_catalog ( errors : Array ) -> RefCounted :
	var catalog : RefCounted = ContentCatalogScript . new ( )
	catalog . catalog_id = &'base_definitions_160'
	load_definitions_into ( catalog , BASE_DEFINITIONS_PATH , false , errors )
	load_texts_into ( catalog , BASE_TEXT_PATH , errors )
	load_definitions_into ( catalog , FAIRY_CARDS_PATH , false , errors )
	load_texts_into ( catalog , FAIRY_CARDS_PATH , errors )
	return catalog
static func apply_test_fixture (
	catalog : RefCounted ,
	path : String ,
	errors : Array
) -> Array :
	var data := read_json_object ( path , errors )
	if data . is_empty ( ) :
		return [ ]
	if not bool ( data . get ( 'test_only' , false ) ) :
		errors . append ( '测试夹具缺少 test_only 标记，拒绝加载：%s' % path )
		return [ ]
	load_definitions_into ( catalog , path , true , errors )
	load_texts_into ( catalog , path , errors )
	return load_card_instances ( path , errors )
static func load_expectation ( errors : Array ) -> Dictionary :
	return read_json_object ( EXPECTATION_PATH , errors )
static func load_f1_content (
	include_test_fixture : bool ,
	errors : Array
) -> Dictionary :
	var catalog := load_base_catalog ( errors )
	var deck_instances := load_card_instances ( BASE_DECK_PATH , errors )
	var test_instances : Array = [ ]
	if include_test_fixture :
		test_instances = apply_test_fixture ( catalog , TREASURE_TEST_PATH , errors )
	var expectation := load_expectation ( errors )
	return {
		'catalog' : catalog ,
		'outside_instances' : load_card_instances ( FAIRY_CARDS_PATH , errors ) ,
		'deck_instances' : deck_instances ,
		'test_instances' : test_instances ,
		'expectation' : expectation ,
		'errors' : errors ,
	}
