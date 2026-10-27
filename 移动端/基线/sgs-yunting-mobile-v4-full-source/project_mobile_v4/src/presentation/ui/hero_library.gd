extends VBoxContainer
signal hero_selected ( hero : Dictionary )
signal filters_changed ( state : Dictionary )
signal tile_requested ( parent : Node , hero : Dictionary , dimensions : Vector2 , callback : Callable )
const Catalog = preload ( 'res://src/data/hero_catalog.gd' )
const Pool = preload ( 'res://src/presentation/ui/hero_pool.gd' )
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
var catalog : RefCounted = Catalog . new ( )
var state := { 'world_id' : '' , 'chapter_id' : '' , 'query' : '' , 'test_only' : false }
var world_filter : OptionButton
var chapter_filter : OptionButton
var search : LineEdit
var testing : CheckButton
var summary : Label
var scroll : ScrollContainer
var sections : VBoxContainer
var _world_ids : Array = [ '' ]
var _chapter_ids : Array = [ '' ]
func _ready ( ) -> void :
	name = 'HeroLibrary'
	add_theme_constant_override ( 'separation' , 12 )
	catalog . load_default ( )
	var filters := HFlowContainer . new ( )
	filters . name = 'Filters'
	filters . add_theme_constant_override ( 'h_separation' , 12 )
	add_child ( filters )
	world_filter = OptionButton . new ( )
	world_filter . name = 'WorldFilter'
	world_filter . custom_minimum_size = Vector2 ( 200 , 42 )
	world_filter . add_item ( '全部世界观' )
	for world in catalog . worlds ( ) :
		_world_ids . append ( world . world_id )
		world_filter . add_item ( '世界观-' + world . label )
	world_filter . select ( maxi ( 0 , _world_ids . find ( state . world_id ) ) )
	filters . add_child ( world_filter )
	world_filter . item_selected . connect ( func ( index : int ) :
		state . world_id = _world_ids [ index ]
		state . chapter_id = ''
		_fill_chapters ( )
		_refresh ( ) )
	chapter_filter = OptionButton . new ( )
	chapter_filter . name = 'ChapterFilter'
	chapter_filter . custom_minimum_size = Vector2 ( 180 , 42 )
	filters . add_child ( chapter_filter )
	_fill_chapters ( )
	chapter_filter . item_selected . connect ( func ( index : int ) : state . chapter_id = _chapter_ids [ index ] ; _refresh ( ) )
	search = LineEdit . new ( )
	search . name = 'Search'
	search . placeholder_text = '搜索武将、名字或技能'
	search . custom_minimum_size = Vector2 ( 240 , 42 )
	search . text = state . query
	filters . add_child ( search )
	search . text_changed . connect ( func ( value : String ) : state . query = value ; _refresh ( ) )
	testing = CheckButton . new ( )
	testing . name = 'TestOnly'
	testing . text = '开发测试角色'
	testing . button_pressed = state . test_only
	filters . add_child ( testing )
	testing . toggled . connect ( func ( value : bool ) :
		state . test_only = value
		world_filter . disabled = value
		chapter_filter . disabled = value
		_refresh ( ) )
	summary = Label . new ( )
	summary . name = 'Summary'
	summary . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	summary . add_theme_color_override ( 'font_color' , Visuals . MUTED )
	summary . add_theme_font_size_override ( 'font_size' , 14 )
	add_child ( summary )
	scroll = ScrollContainer . new ( )
	scroll . name = 'LibraryScroll'
	scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	scroll . size_flags_vertical = Control . SIZE_EXPAND_FILL
	add_child ( scroll )
	sections = VBoxContainer . new ( )
	sections . name = 'Sections'
	sections . size_flags_horizontal = Control . SIZE_EXPAND_FILL
	sections . add_theme_constant_override ( 'separation' , 18 )
	scroll . add_child ( sections )
	resized . connect ( _resize_grids )
	_refresh ( )
func _fill_chapters ( ) -> void :
	chapter_filter . clear ( )
	chapter_filter . add_item ( '全部篇章' )
	_chapter_ids = [ '' ]
	for chapter in catalog . chapters ( state . world_id ) :
		_chapter_ids . append ( chapter . chapter_id )
		chapter_filter . add_item ( chapter . label if state . world_id != '' else catalog . world_label ( chapter . world_id ) + ' / ' + chapter . label )
	chapter_filter . select ( maxi ( 0 , _chapter_ids . find ( state . chapter_id ) ) )
func _refresh ( ) -> void :
	for child in sections . get_children ( ) : sections . remove_child ( child ) ; child . queue_free ( )
	world_filter . disabled = state . test_only
	chapter_filter . disabled = state . test_only
	var heroes : Array = Pool . test_all ( ) if state . test_only else catalog . heroes ( state . world_id , state . chapter_id , state . query )
	if state . test_only and state . query . strip_edges ( ) != '' :
		heroes = heroes . filter ( func ( hero : Dictionary ) : return str ( hero . label ) . contains ( state . query . strip_edges ( ) ) )
	summary . text = '开发测试角色 · %d 位 · 用于基础规则与交互验证' % heroes . size ( ) if state . test_only else '原创武将 · %d 位 · 按世界观与故事篇章收录' % heroes . size ( )
	if not catalog . errors . is_empty ( ) : summary . text = '目录加载失败：' + '；' . join ( catalog . errors )
	if heroes . is_empty ( ) :
		var empty := Label . new ( )
		empty . name = 'EmptyState'
		empty . text = '没有符合条件的武将，试试其他关键词或分类。'
		empty . custom_minimum_size . y = 90
		empty . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty . add_theme_color_override ( 'font_color' , Visuals . MUTED )
		sections . add_child ( empty )
	elif state . test_only :
		_add_section ( '开发测试角色' , heroes )
	else :
		for chapter in catalog . chapters ( state . world_id ) :
			if state . chapter_id != '' and chapter . chapter_id != state . chapter_id : continue
			var rows : Array = heroes . filter ( func ( hero : Dictionary ) : return hero . get ( 'chapter_ids' , [ hero . chapter_id ] ) . has ( chapter . chapter_id ) )
			if not rows . is_empty ( ) : _add_section ( catalog . world_label ( chapter . world_id ) + ' / ' + chapter . label , rows )
	_resize_grids ( )
	filters_changed . emit ( state . duplicate ( true ) )
func _add_section ( title : String , heroes : Array ) -> void :
	var heading := Label . new ( )
	heading . text = title + '  ·  %d 位' % heroes . size ( )
	heading . add_theme_font_size_override ( 'font_size' , 22 )
	heading . add_theme_color_override ( 'font_color' , Visuals . GOLD )
	sections . add_child ( heading )
	var grid := GridContainer . new ( )
	grid . name = 'HeroGrid%d' % sections . get_child_count ( )
	grid . add_theme_constant_override ( 'h_separation' , 18 )
	grid . add_theme_constant_override ( 'v_separation' , 18 )
	sections . add_child ( grid )
	for hero in heroes :
		var row : Dictionary = hero . duplicate ( true )
		tile_requested . emit ( grid , row , Vector2 ( 188 , 236 ) , func ( ) : hero_selected . emit ( row ) )
		var tile : Button = grid . get_child ( -1 )
		tile . name = row . hero_id
func _resize_grids ( ) -> void :
	if sections == null : return
	for child in sections . get_children ( ) :
		if child is GridContainer : child . columns = maxi ( 1 , int ( ( size . x - 16 ) / 202 ) )
