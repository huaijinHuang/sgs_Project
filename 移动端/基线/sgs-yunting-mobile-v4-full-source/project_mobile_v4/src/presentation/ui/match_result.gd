extends Control
signal table_requested
signal log_requested
signal rematch_requested
signal lobby_requested
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
const MobileLayout = preload ( 'res://src/presentation/ui/mobile_layout.gd' )
const ROLES := { 'lord' : '主公' , 'loyalist' : '忠臣' , 'rebel' : '反贼' , 'spy' : '内奸' }
const CAMPS := { 'camp_lord' : '主公阵营' , 'camp_rebel' : '反贼阵营' , 'camp_spy' : '内奸阵营' }
var observation : Dictionary = { }
var won : bool = false
var motion_enabled : bool = true
var celebration_age : float = 0.0
static func player_won ( view : Dictionary ) -> bool :
	var victory : Dictionary = view . get ( 'victory' , { } )
	if not victory . get ( 'finished' , false ) : return false
	var own := int ( view . get ( 'observer_seat_id' , 1 ) )
	for row in victory . get ( 'revealed_identities' , [ ] ) :
		if int ( row . seat_id ) == own : return str ( row . camp_id ) == str ( victory . get ( 'winning_camp' , '' ) )
	return false
func present ( view : Dictionary ) -> void :
	observation = view . duplicate ( true )
	won = player_won ( observation )
	_build ( )
func _ready ( ) -> void :
	name = 'MatchResult'
	resized . connect ( _build )
	set_process ( motion_enabled )
func _process ( delta : float ) -> void :
	celebration_age += delta
	queue_redraw ( )
	if celebration_age >= 2.4 : set_process ( false )
func _draw ( ) -> void :
	var center := Vector2 ( size . x * 0.5 , 135 )
	var color := Visuals . GOLD if won else Visuals . JADE
	for side in [ -1 , 1 ] :
		var x : float = center . x + side * 140
		draw_line ( Vector2 ( x , center . y ) , Vector2 ( x + side * 150 , center . y ) , Color ( color , 0.24 ) , 1 , true )
		var point := Vector2 ( x , center . y )
		draw_colored_polygon ( PackedVector2Array ( [ point + Vector2 ( -4 , 0 ) , point + Vector2 ( 0 , -4 ) , point + Vector2 ( 4 , 0 ) , point + Vector2 ( 0 , 4 ) ] ) , Color ( color , 0.7 ) )
	if not motion_enabled or celebration_age >= 2.4 : return
	var t := celebration_age / 2.4
	for index in range ( 32 ) :
		var angle := index * TAU / 32
		var direction := Vector2 . from_angle ( angle )
		var point := center + direction * Vector2 ( 170 + t * 210 , 55 + t * 75 )
		draw_circle ( point , 1.2 + index % 3 * 0.5 , Color ( color , sin ( t * PI ) * 0.55 ) )
func _build ( ) -> void :
	for child in get_children ( ) :
		remove_child ( child )
		child . queue_free ( )
	if observation . is_empty ( ) or not observation . get ( 'victory' , { } ) . get ( 'finished' , false ) : return
	var safe := MobileLayout . safe_rect ( size )
	var accent := Visuals . GOLD if won else Visuals . JADE
	var width := minf ( 920 , safe . size . x - 16 )
	var left := safe . position . x + ( safe . size . x - width ) * 0.5
	var top_y := safe . position . y + 6
	var banner := Label . new ( )
	banner . name = 'Outcome'
	banner . text = '胜  利' if won else '惜  败'
	banner . add_theme_font_size_override ( 'font_size' , 42 )
	banner . add_theme_color_override ( 'font_color' , accent )
	banner . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner . position = Vector2 ( left , top_y )
	banner . size = Vector2 ( width , 52 )
	add_child ( banner )
	var victory : Dictionary = observation . victory
	var camp := str ( victory . get ( 'winning_camp' , '' ) )
	var caption := Label . new ( )
	caption . text = '%s获胜   /   %d 人身份局   /   第 %d 轮' % [ CAMPS . get ( camp , camp ) , observation . players . size ( ) , int ( observation . get ( 'round' , 0 ) ) ]
	caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption . add_theme_font_size_override ( 'font_size' , 17 )
	caption . add_theme_color_override ( 'font_color' , Visuals . PAPER )
	caption . position = Vector2 ( left , top_y + 52 )
	caption . size = Vector2 ( width , 26 )
	add_child ( caption )
	var reason := Label . new ( )
	reason . name = 'Reason'
	reason . text = str ( victory . get ( 'reason_text' , '对局已结束' ) )
	reason . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	reason . add_theme_color_override ( 'font_color' , Visuals . MUTED )
	reason . position = Vector2 ( left + 20 , top_y + 78 )
	reason . size = Vector2 ( width - 40 , 30 )
	add_child ( reason )
	var panel := PanelContainer . new ( )
	panel . name = 'Standings'
	panel . position = Vector2 ( left , top_y + 112 )
	panel . size = Vector2 ( width , minf ( safe . end . y - ( top_y + 112 ) - 64 , 68 + observation . players . size ( ) * 46 ) )
	panel . add_theme_stylebox_override ( 'panel' , Visuals . surface ( Visuals . RECESSED , Visuals . BORDER , 14 ) )
	add_child ( panel )
	var layout := VBoxContainer . new ( )
	layout . add_theme_constant_override ( 'separation' , 10 )
	panel . add_child ( layout )
	var heading := Label . new ( )
	heading . text = '终局战况    /    全员身份已揭晓'
	heading . add_theme_color_override ( 'font_color' , accent )
	layout . add_child ( heading )
	var scroll := ScrollContainer . new ( )
	scroll . name = 'PlayersScroll'
	scroll . size_flags_vertical = Control . SIZE_EXPAND_FILL
	scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	layout . add_child ( scroll )
	var rows := VBoxContainer . new ( )
	rows . size_flags_horizontal = Control . SIZE_EXPAND_FILL
	rows . add_theme_constant_override ( 'separation' , 5 )
	scroll . add_child ( rows )
	var identities := { }
	for entry in victory . get ( 'revealed_identities' , [ ] ) : identities [ int ( entry . seat_id ) ] = entry
	var players : Array = observation . players . duplicate ( true )
	players . sort_custom ( func ( a : Dictionary , b : Dictionary ) : return int ( a . seat_number ) < int ( b . seat_number ) )
	for player in players :
		var identity : Dictionary = identities . get ( int ( player . seat_id ) , { } )
		var winner := str ( identity . get ( 'camp_id' , '' ) ) == camp
		var own := int ( player . seat_id ) == int ( observation . get ( 'observer_seat_id' , 1 ) )
		var row := PanelContainer . new ( )
		row . name = 'Player%d' % int ( player . seat_id )
		row . custom_minimum_size . y = 43
		row . add_theme_stylebox_override ( 'panel' , Visuals . surface ( Visuals . GOLD_SURFACE if own else Visuals . SURFACE , accent if own else Visuals . BORDER_SOFT , 6 ) )
		rows . add_child ( row )
		var columns := HBoxContainer . new ( )
		columns . add_theme_constant_override ( 'separation' , 12 )
		row . add_child ( columns )
		_cell ( columns , '%d 号' % int ( player . seat_number ) , 60 , Visuals . MUTED )
		var hero := _cell ( columns , str ( player . label ) + ( ' · 你' if own else '' ) , 190 , Visuals . PAPER )
		hero . size_flags_horizontal = Control . SIZE_EXPAND_FILL
		_cell ( columns , str ( ROLES . get ( identity . get ( 'identity_id' , '' ) , '未知' ) ) , 65 , accent )
		_cell ( columns , '%d / %d 体力' % [ int ( player . health ) , int ( player . max_health ) ] if player . alive else '已阵亡' , 120 , Visuals . MUTED )
		_cell ( columns , '获胜' if winner else '落败' , 60 , Visuals . GOLD if winner else Visuals . MUTED )
	var commands := HBoxContainer . new ( )
	commands . name = 'Commands'
	commands . add_theme_constant_override ( 'separation' , 14 )
	commands . position = Vector2 ( left , panel . position . y + panel . size . y + 10 )
	add_child ( commands )
	_action ( commands , '再来一局' , 'Rematch' , func ( ) : rematch_requested . emit ( ) , true )
	_action ( commands , '查看牌桌' , 'ReviewTable' , func ( ) : table_requested . emit ( ) )
	_action ( commands , '战况记录' , 'ReviewLog' , func ( ) : log_requested . emit ( ) )
	_action ( commands , '返回大厅' , 'ReturnLobby' , func ( ) : lobby_requested . emit ( ) )
func _cell ( parent : Node , value : String , width : float , color : Color ) -> Label :
	var label := Label . new ( )
	label . text = value
	label . tooltip_text = value
	label . custom_minimum_size . x = width
	label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	label . add_theme_color_override ( 'font_color' , color )
	parent . add_child ( label )
	return label
func _action ( parent : Node , value : String , node_name : String , callback : Callable , primary : bool = false ) -> void :
	var button := Button . new ( )
	button . name = node_name
	button . text = value
	button . custom_minimum_size = Vector2 ( 160 , 42 )
	if primary : button . theme_type_variation = 'AccentButton'
	button . pressed . connect ( callback )
	parent . add_child ( button )
