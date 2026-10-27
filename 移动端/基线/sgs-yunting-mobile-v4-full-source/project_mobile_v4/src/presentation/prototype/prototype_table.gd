extends Control
const Words = preload ( 'res://src/presentation/prototype/prototype_words.gd' )
const Model = preload ( 'res://src/presentation/prototype/prototype_session.gd' )
var model : RefCounted = Model . new ( )
var obs : Dictionary = { }
var faces : Dictionary = { }
var text_names : Dictionary = { }
var card_rules : Dictionary = { }
var draft : Dictionary = { }
var selected_card : int = -1
var selected_target : int = -1
var last_request : String = ''
var render_key : String = ''
var table_root : Control
var hand_root : Panel
var side_root : Panel
var status_label : Label
var auto_button : Button
var save_button : Button
var seat_picker : OptionButton
var level_picker : OptionButton
var seed_input : SpinBox
var settings_root : VBoxContainer
var choices_root : VBoxContainer
var choice_scroll : ScrollContainer
var hand_scroll : ScrollContainer
var _choice_request : String = ''
var qa_pause : bool = false
var setup_seats : int = 5
var setup_level : int = 0
var setup_seed : int = 20261003
const ThemeTokens = preload ( 'res://src/presentation/ui/visual_theme.gd' )
const BG = ThemeTokens . BACKGROUND
const TABLE = ThemeTokens . RECESSED
const PANEL = ThemeTokens . SURFACE
const BORDER = ThemeTokens . BORDER
const INK = ThemeTokens . PAPER
const MUTED = ThemeTokens . MUTED
const JADE = ThemeTokens . JADE
const GOLD = ThemeTokens . GOLD
const WARN = ThemeTokens . DANGER
var IDENTITIES = { 'lord' : Words . text ( 'prototype.001' ) , 'loyalist' : Words . text ( 'prototype.002' ) , 'rebel' : Words . text ( 'prototype.003' ) , 'spy' : Words . text ( 'prototype.004' ) }
func _ready ( ) -> void :
	var font := SystemFont . new ( )
	font . font_names = PackedStringArray ( [ 'Microsoft YaHei' , 'Noto Sans CJK SC' , 'Arial' ] )
	var skin := Theme . new ( )
	skin . default_font = font
	skin . default_font_size = 15
	skin . set_color ( 'font_color' , 'Label' , INK )
	skin . set_color ( 'font_color' , 'Button' , INK )
	skin . set_color ( 'font_disabled_color' , 'Button' , MUTED )
	skin . set_color ( 'font_hover_color' , 'Button' , GOLD )
	skin . set_stylebox ( 'normal' , 'Button' , _style ( PANEL , BORDER , 8 ) )
	skin . set_stylebox ( 'hover' , 'Button' , _style ( ThemeTokens . HOVER , JADE , 8 ) )
	skin . set_stylebox ( 'pressed' , 'Button' , _style ( ThemeTokens . PRESSED , GOLD , 8 ) )
	skin . set_stylebox ( 'disabled' , 'Button' , _style ( ThemeTokens . DISABLED , BORDER , 8 ) )
	theme = skin
	var data : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/text/card_text_zh.json' ) )
	text_names = data . texts
	var outside : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/cards/fairy_outside_cards.json' ) )
	text_names . merge ( outside . texts , true )
	var definitions : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/cards/card_definitions.json' ) )
	for item in definitions . definitions : card_rules [ item . definition_id ] = item
	for item in outside . definitions : card_rules [ item . definition_id ] = item
	set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
	var background := ColorRect . new ( )
	background . color = BG
	background . mouse_filter = Control . MOUSE_FILTER_IGNORE
	background . set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
	add_child ( background )
	_build_top ( )
	table_root = Control . new ( )
	add_child ( table_root )
	hand_root = Panel . new ( )
	hand_root . add_theme_stylebox_override ( 'panel' , _style ( PANEL , BORDER , 14 ) )
	add_child ( hand_root )
	side_root = Panel . new ( )
	side_root . add_theme_stylebox_override ( 'panel' , _style ( PANEL , BORDER , 14 ) )
	add_child ( side_root )
	resized . connect ( _layout )
	get_tree ( ) . auto_accept_quit = false
	if not OS . has_feature ( 'android' ) : get_window ( ) . min_size = Vector2i ( 960 , 520 )
	_layout ( )
func _style ( color : Color , edge : Color , radius : int ) -> StyleBoxFlat :
	var result := StyleBoxFlat . new ( )
	result . bg_color = color
	result . border_color = edge
	result . set_border_width_all ( 1 )
	result . set_corner_radius_all ( radius )
	result . content_margin_left = 8
	result . content_margin_right = 8
	result . content_margin_top = 4
	result . content_margin_bottom = 4
	return result
func _label ( parent : Node , value : String , font_size : int = 16 , color : Color = INK ) -> Label :
	var result := Label . new ( )
	result . text = value
	result . add_theme_font_size_override ( 'font_size' , font_size )
	result . add_theme_color_override ( 'font_color' , color )
	parent . add_child ( result )
	return result
func _button ( parent : Node , value : String , callback : Callable , min_size : Vector2 = Vector2 ( 0 , 38 ) ) -> Button :
	var result := Button . new ( )
	result . text = value
	result . clip_text = true
	result . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	result . tooltip_text = value
	if min_size . x == 0 : min_size . x = clampf ( value . length ( ) * 16 + 24 , 56 , 285 )
	result . custom_minimum_size = min_size
	result . pressed . connect ( callback )
	parent . add_child ( result )
	return result
func _build_top ( ) -> void :
	_label ( self , Words . text ( 'prototype.005' ) , 25 ) . position = Vector2 ( 24 , 18 )
	_label ( self , Words . text ( 'prototype.006' ) , 14 , GOLD ) . position = Vector2 ( 265 , 27 )
	var controls := HBoxContainer . new ( )
	controls . position = Vector2 ( 450 , 18 )
	controls . add_theme_constant_override ( 'separation' , 8 )
	add_child ( controls )
	_button ( controls , Words . text ( 'prototype.007' ) , func ( ) : _new_game ( ) )
	save_button = _button ( controls , Words . text ( 'prototype.008' ) , func ( ) : model . save ( ) ; _refresh ( true ) )
	_button ( controls , Words . text ( 'prototype.009' ) , func ( ) : model . load_saved ( ) ; _refresh ( true ) )
	auto_button = _button ( controls , Words . text ( 'prototype.010' ) , func ( ) : model . toggle_autoplay ( ) ; _clear_draft ( ) ; _refresh ( true ) )
	status_label = _label ( self , model . message , 14 , MUTED )
	status_label . position = Vector2 ( 24 , 72 )
	status_label . size = Vector2 ( 1000 , 24 )
	status_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
func _layout ( ) -> void :
	if table_root == null : return
	table_root . position = Vector2 ( 24 , 110 )
	table_root . size = Vector2 ( size . x - 404 , size . y - 376 )
	hand_root . position = Vector2 ( 24 , size . y - 238 )
	hand_root . size = Vector2 ( size . x - 404 , 214 )
	side_root . position = Vector2 ( size . x - 356 , 110 )
	side_root . size = Vector2 ( 332 , size . y - 134 )
	_refresh ( true )
func _clear ( node : Node ) -> void :
	for child in node . get_children ( ) :
		node . remove_child ( child )
		child . queue_free ( )
func _process ( _delta : float ) -> void :
	if not qa_pause and model . runner != null and not model . runner . stopped :
		if not obs . get ( 'victory' , { } ) . get ( 'finished' , false ) : model . step ( )
	_refresh ( )
func _refresh ( force : bool = false ) -> void :
	obs = model . view ( )
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	var request_id := str ( request . get ( 'request_id' , '' ) )
	if request_id != last_request :
		last_request = request_id
		_clear_draft ( )
	var key := '%s:%s:%s:%s:%s:%s' % [ obs . get ( 'revision' , -1 ) , request_id , model . autoplay , model . message , selected_card , selected_target ]
	status_label . text = model . message
	auto_button . text = Words . text ( 'prototype.011' ) if model . autoplay else Words . text ( 'prototype.010' )
	auto_button . disabled = model . runner == null
	save_button . disabled = model . runner == null
	if not force and render_key == key : return
	render_key = key
	faces . clear ( )
	for zone in [ 'own_hand' , 'discard_pile' , 'processing' ] :
		for face in obs . get ( zone , [ ] ) : faces [ int ( face . card_id ) ] = face
	for player in obs . get ( 'players' , [ ] ) :
		for zone in [ 'equipment' , 'judgment' , 'treasure' ] :
			for face in player [ zone ] : faces [ int ( face . card_id ) ] = face
	_render_table ( )
	_render_hand ( )
	_render_side ( )
func _clear_draft ( ) -> void :
	draft . clear ( )
	selected_card = -1
	selected_target = -1
func _render_table ( ) -> void :
	_clear ( table_root )
	var felt := Panel . new ( )
	felt . position = Vector2 ( 45 , 70 )
	felt . size = table_root . size - Vector2 ( 90 , 140 )
	felt . add_theme_stylebox_override ( 'panel' , _style ( TABLE , ThemeTokens . BORDER , 100 ) )
	felt . mouse_filter = Control . MOUSE_FILTER_IGNORE
	table_root . add_child ( felt )
	if obs . is_empty ( ) :
		var intro := _label ( table_root , Words . text ( 'prototype.012' ) , 20 , JADE )
		intro . position = Vector2 ( 80 , 135 )
		return
	var players : Array = obs . get ( 'players' , [ ] )
	var turn : Dictionary = obs . get ( 'turn' , { } )
	var active := int ( turn . get ( 'turn_seat_id' , -1 ) )
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	for index in range ( players . size ( ) ) :
		var player : Dictionary = players [ index ]
		var seat := int ( player . seat_id )
		var angle := PI / 2 - _relative_seat_index ( seat ) * TAU / players . size ( )
		var position_center := table_root . size * 0.5 + Vector2 ( cos ( angle ) * table_root . size . x * 0.35 , sin ( angle ) * table_root . size . y * 0.33 )
		var compact : bool = table_root . size . x < 900 or table_root . size . y < 490
		var seat_size := Vector2 ( 138 , 94 ) if compact else Vector2 ( 152 , 126 )
		var card := Button . new ( )
		card . position = position_center - seat_size * 0.5
		card . size = seat_size
		var edge : Color = GOLD if seat == active else ( JADE if seat == 1 else BORDER )
		if selected_target == seat or draft . get ( 'targets' , [ ] ) . has ( seat ) : edge = GOLD
		card . add_theme_stylebox_override ( 'normal' , _style ( PANEL if player . alive else Color ( '20282b' ) , edge , 12 ) )
		card . pressed . connect ( func ( ) : _seat_clicked ( seat ) )
		card . tooltip_text = Words . text ( 'prototype.013' ) if request . get ( 'candidates_visible' , false ) else Words . text ( 'prototype.014' )
		table_root . add_child ( card )
		var identity := str ( IDENTITIES . get ( player . identity_id , Words . text ( 'prototype.015' ) ) )
		var title := Words . text ( 'prototype.016' ) % [ _seat_number ( seat ) , Words . text ( 'prototype.017' ) if seat == 1 else 'AI' , Words . text ( 'prototype.018' ) if not player . alive else '' ]
		_label ( card , title , 13 if compact else 15 , JADE if seat == 1 else INK ) . position = Vector2 ( 12 , 7 )
		var identity_label := _label ( card , '%s · %s' % [ player . label , identity ] , 11 if compact else 13 , MUTED )
		identity_label . position = Vector2 ( 12 , 27 if compact else 31 )
		identity_label . size . x = seat_size . x - 24
		identity_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
		_label ( card , Words . text ( 'prototype.019' ) % [ player . health , player . max_health , player . hand_count ] , 12 if compact else 14 , GOLD ) . position = Vector2 ( 12 , 45 if compact else 55 )
		var public_cards : Array = [ ]
		for zone in [ 'equipment' , 'judgment' , 'treasure' ] :
			for face in player [ zone ] : public_cards . append ( _card_name ( face ) )
		var zones := _label ( card , ' · ' . join ( public_cards ) if not public_cards . is_empty ( ) else Words . text ( 'prototype.020' ) , 11 , MUTED )
		zones . position = Vector2 ( 12 , 63 if compact else 82 )
		zones . size = Vector2 ( seat_size . x - 24 , 20 )
		zones . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
		zones . tooltip_text = ' · ' . join ( public_cards )
		card . tooltip_text += '\n%s · %s\n' % [ player . label , identity ] + ' · ' . join ( public_cards )
		var state_names := { 'CHAINED' : Words . text ( 'prototype.021' ) , 'FLIPPED' : Words . text ( 'prototype.022' ) , 'DYING' : Words . text ( 'prototype.023' ) , 'JIU_BOOST_READY' : Words . text ( 'prototype.024' ) }
		var states : Array = [ ]
		for flag in player . flags :
			if state_names . has ( str ( flag ) ) : states . append ( state_names [ str ( flag ) ] )
		if not states . is_empty ( ) :
			_label ( card , ' · ' . join ( states ) , 10 if compact else 12 , WARN ) . position = Vector2 ( 12 , 79 if compact else 104 )
		for child in card . get_children ( ) : child . mouse_filter = Control . MOUSE_FILTER_IGNORE
	var center := VBoxContainer . new ( )
	center . position = table_root . size * 0.5 - Vector2 ( 133 , 63 )
	center . size = Vector2 ( 266 , 126 )
	table_root . add_child ( center )
	var victory : Dictionary = obs . get ( 'victory' , { } )
	var phase_names := [ Words . text ( 'prototype.025' ) , Words . text ( 'prototype.026' ) , Words . text ( 'prototype.027' ) , Words . text ( 'prototype.028' ) , Words . text ( 'prototype.029' ) , Words . text ( 'prototype.030' ) ]
	var phase := int ( turn . get ( 'phase' , -1 ) )
	var heading := Words . text ( 'prototype.031' ) % [ _seat_number ( active ) , phase_names [ phase ] if phase >= 0 and phase < 6 else Words . text ( 'prototype.032' ) ]
	if victory . get ( 'finished' , false ) :
		var camps := { 'camp_lord' : Words . text ( 'prototype.camp_lord' ) , 'camp_rebel' : Words . text ( 'prototype.camp_rebel' ) , 'camp_spy' : Words . text ( 'prototype.camp_spy' ) }
		heading = str ( camps . get ( victory . get ( 'winning_camp' , '' ) , Words . text ( 'prototype.034' ) ) )
	var title := _label ( center , heading , 20 , GOLD )
	title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var counts := _label ( center , Words . text ( 'prototype.035' ) % [ turn . get ( 'turn_number' , 0 ) , obs . get ( 'main_deck_count' , 0 ) , obs . get ( 'discard_pile_count' , 0 ) ] , 13 , MUTED )
	counts . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tip := _label ( center , Words . text ( 'prototype.036' ) if request . get ( 'candidates_visible' , false ) and not model . autoplay else Words . text ( 'prototype.037' ) , 16 , JADE )
	tip . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if victory . get ( 'finished' , false ) : tip . text = Words . text ( 'prototype.038' )
	var processing : Array = [ ]
	for face in obs . get ( 'processing' , [ ] ) : processing . append ( _card_name ( face ) )
	var current := _label ( center , ' · ' . join ( processing ) . left ( 30 ) , 14 )
	current . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
func _card_name ( face : Dictionary ) -> String :
	var label := str ( text_names . get ( 'card.' + str ( face . get ( 'definition_id' , '' ) ) , Words . text ( 'prototype.039' ) ) )
	if face . has ( 'durability' ) : label += ' · 耐久%d/5' % int ( face . durability )
	return label
func _card_text ( card_id : int ) -> String :
	var face : Dictionary = faces . get ( card_id , { } )
	if face . is_empty ( ) : return Words . text ( 'prototype.040' )
	if int ( face . suit ) < 0 : return _card_name ( face )
	var suits := [ '♠' , '♥' , '♣' , '♦' ]
	return '%s %s%d' % [ _card_name ( face ) , suits [ int ( face . suit ) ] , face . rank ]
func _card_allowed ( card_id : int ) -> bool :
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	if not request . get ( 'candidates_visible' , false ) or model . autoplay : return false
	if draft . get ( 'action_kind' , '' ) == 'use_vision_slash' : return obs . get ( 'own_hand_card_ids' , [ ] ) . has ( card_id )
	if request . get ( 'kind_token' ) == 'CHOOSE_CARDS' : return request . get ( 'card_candidates' , [ ] ) . has ( card_id )
	if request . get ( 'kind_token' ) == 'CHOOSE_ACTION' :
		for action in request . get ( 'actions' , [ ] ) :
			if int ( action . get ( 'card_id' , -1 ) ) == card_id : return true
	return false
func _render_hand ( ) -> void :
	var previous_scroll : int = hand_scroll . scroll_horizontal if is_instance_valid ( hand_scroll ) else 0
	_clear ( hand_root )
	_label ( hand_root , Words . text ( 'prototype.041' ) , 17 , JADE ) . position = Vector2 ( 18 , 10 )
	_label ( hand_root , Words . text ( 'prototype.042' ) , 13 , MUTED ) . position = Vector2 ( 126 , 13 )
	var scroll := ScrollContainer . new ( )
	hand_scroll = scroll
	scroll . position = Vector2 ( 16 , 43 )
	scroll . size = Vector2 ( hand_root . size . x - 32 , 157 )
	scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	hand_root . add_child ( scroll )
	var row := HBoxContainer . new ( )
	row . add_theme_constant_override ( 'separation' , 12 )
	scroll . add_child ( row )
	for face in obs . get ( 'own_hand' , [ ] ) :
		var card_id := int ( face . card_id )
		var selected : bool = selected_card == card_id or draft . get ( 'card_ids' , [ ] ) . has ( card_id )
		var button := _button ( row , _card_text ( card_id ) . replace ( ' ' , '\n\n' ) , func ( ) : _card_clicked ( card_id ) , Vector2 ( 112 , 148 ) )
		button . disabled = not _card_allowed ( card_id )
		var paper := ThemeTokens . CARD if not button . disabled else ThemeTokens . CARD_DISABLED
		button . add_theme_stylebox_override ( 'normal' , _style ( paper , GOLD if selected else ThemeTokens . CARD_BORDER , 9 ) )
		button . add_theme_stylebox_override ( 'disabled' , _style ( paper , BORDER , 9 ) )
		button . add_theme_stylebox_override ( 'hover' , _style ( ThemeTokens . CARD_HOVER , JADE , 9 ) )
		button . add_theme_stylebox_override ( 'pressed' , _style ( ThemeTokens . CARD_PRESSED , GOLD , 9 ) )
		button . add_theme_font_size_override ( 'font_size' , 18 )
		button . add_theme_color_override ( 'font_color' , ThemeTokens . CARD_RED if int ( face . suit ) in [ 1 , 3 ] else ThemeTokens . CARD_INK )
		button . add_theme_color_override ( 'font_disabled_color' , ThemeTokens . CARD_MUTED )
		button . add_theme_color_override ( 'font_hover_color' , ThemeTokens . CARD_INK )
		button . tooltip_text = _card_text ( card_id ) + '\n' + _card_help ( face )
	scroll . set_deferred ( 'scroll_horizontal' , previous_scroll )
func _card_help ( face : Dictionary ) -> String :
	var rule : Dictionary = card_rules . get ( face . get ( 'definition_id' , '' ) , { } )
	var descriptions := { 'sha' : Words . text ( 'prototype.043' ) , 'huosha' : Words . text ( 'prototype.044' ) , 'leisha' : Words . text ( 'prototype.045' ) , 'shan' : Words . text ( 'prototype.046' ) , 'tao' : Words . text ( 'prototype.047' ) , 'jiu' : Words . text ( 'prototype.048' ) , 'tiesuolianhuan' : Words . text ( 'prototype.049' ) }
	if descriptions . has ( face . get ( 'definition_id' ) ) : return descriptions [ face . definition_id ]
	return Words . text ( 'prototype.050' ) + ( Words . text ( 'prototype.051' ) % rule . attack_range if rule . get ( 'attack_range' ) != null else '' )
func _build_settings ( ) -> void :
	settings_root = VBoxContainer . new ( )
	settings_root . position = Vector2 ( 16 , 14 )
	settings_root . size . x = 300
	settings_root . add_theme_constant_override ( 'separation' , 9 )
	side_root . add_child ( settings_root )
	var content := settings_root
	_label ( content , Words . text ( 'prototype.052' ) , 18 , GOLD )
	var settings := HBoxContainer . new ( )
	content . add_child ( settings )
	seat_picker = OptionButton . new ( )
	seat_picker . add_item ( Words . text ( 'prototype.053' ) , 5 )
	seat_picker . add_item ( Words . text ( 'prototype.054' ) , 8 )
	seat_picker . select ( 1 if setup_seats == 8 else 0 )
	seat_picker . item_selected . connect ( func ( index : int ) : setup_seats = 8 if index == 1 else 5 )
	settings . add_child ( seat_picker )
	level_picker = OptionButton . new ( )
	for title in [ Words . text ( 'prototype.056' ) , Words . text ( 'prototype.057' ) ] : level_picker . add_item ( title )
	level_picker . select ( setup_level )
	level_picker . item_selected . connect ( func ( index : int ) : setup_level = index )
	settings . add_child ( level_picker )
	var seed_row := HBoxContainer . new ( )
	content . add_child ( seed_row )
	_label ( seed_row , Words . text ( 'prototype.058' ) , 13 , MUTED )
	seed_input = SpinBox . new ( )
	seed_input . min_value = 1
	seed_input . max_value = 999999999
	seed_input . value = setup_seed
	seed_input . value_changed . connect ( func ( value : float ) : setup_seed = int ( value ) )
	seed_input . custom_minimum_size = Vector2 ( 175 , 32 )
	seed_row . add_child ( seed_input )
	_button ( content , Words . text ( 'prototype.059' ) , func ( ) : _new_game ( ) )
func _render_side ( ) -> void :
	var previous_scroll : int = choice_scroll . scroll_vertical if is_instance_valid ( choice_scroll ) and _choice_request == last_request else 0
	_choice_request = last_request
	if settings_root == null : _build_settings ( )
	if choices_root != null :
		side_root . remove_child ( choices_root )
		choices_root . queue_free ( )
	choices_root = VBoxContainer . new ( )
	choices_root . position = Vector2 ( 16 , 190 )
	choices_root . size = Vector2 ( 300 , side_root . size . y - 204 )
	choices_root . add_theme_constant_override ( 'separation' , 9 )
	side_root . add_child ( choices_root )
	var content := choices_root
	_label ( content , Words . text ( 'prototype.060' ) , 18 , JADE )
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	choice_scroll = ScrollContainer . new ( )
	choice_scroll . custom_minimum_size = Vector2 ( 298 , maxi ( 110 , int ( side_root . size . y ) - 456 ) )
	choice_scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	content . add_child ( choice_scroll )
	var choices := VBoxContainer . new ( )
	choices . size_flags_horizontal = Control . SIZE_EXPAND_FILL
	choice_scroll . add_child ( choices )
	if obs . is_empty ( ) :
		_wrapped ( choices , Words . text ( 'prototype.061' ) )
	elif obs . get ( 'victory' , { } ) . get ( 'finished' , false ) : _wrapped ( choices , Words . text ( 'prototype.062' ) )
	elif model . autoplay : _wrapped ( choices , Words . text ( 'prototype.063' ) % _seat_number ( 1 ) )
	elif not request . get ( 'candidates_visible' , false ) : _wrapped ( choices , Words . text ( 'prototype.064' ) )
	else :
		_wrapped ( choices , _request_hint ( request ) )
		_build_choices ( choices , request )
	choice_scroll . set_deferred ( 'scroll_vertical' , previous_scroll )
	var commands := HBoxContainer . new ( )
	content . add_child ( commands )
	var submit_button := _button ( commands , Words . text ( 'prototype.065' ) , func ( ) : model . submit ( _payload ( ) ) ; _refresh ( true ) , Vector2 ( 168 , 40 ) )
	submit_button . disabled = not request . get ( 'candidates_visible' , false ) or model . autoplay or obs . get ( 'victory' , { } ) . get ( 'finished' , false )
	var pass_button := _button ( commands , Words . text ( 'prototype.066' ) , func ( ) : model . submit ( _pass_payload ( request ) ) ; _refresh ( true ) , Vector2 ( 121 , 40 ) )
	pass_button . disabled = not _can_pass ( request ) or model . autoplay
	_label ( content , Words . text ( 'prototype.067' ) , 17 , GOLD )
	var log := RichTextLabel . new ( )
	log . custom_minimum_size = Vector2 ( 298 , 135 )
	log . scroll_following = true
	log . add_theme_font_size_override ( 'normal_font_size' , 13 )
	content . add_child ( log )
	var lines := PackedStringArray ( )
	for event in model . events :
		var line := _event_line ( event )
		if line != '' : lines . append ( line )
	log . text = '\n' . join ( lines . slice ( maxi ( 0 , lines . size ( ) - 30 ) ) )
func _wrapped ( parent : Node , value : String ) -> Label :
	var label := _label ( parent , value , 14 , MUTED )
	label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	label . custom_minimum_size . x = 285
	label . size . x = 285
	label . size_flags_horizontal = Control . SIZE_SHRINK_BEGIN
	return label
func _request_hint ( request : Dictionary ) -> String :
	var reason := str ( request . get ( 'context' , { } ) . get ( 'reason' , '' ) )
	var hints := { 'nullify_window' : Words . text ( 'prototype.068' ) , 'slash_response' : Words . text ( 'prototype.069' ) , 'slash_target_response' : Words . text ( 'prototype.069' ) , 'duel_response' : Words . text ( 'prototype.070' ) , 'rescue_dying' : Words . text ( 'prototype.071' ) , 'discard_phase' : Words . text ( 'prototype.072' ) , 'harvest_choose' : Words . text ( 'prototype.073' ) , 'huogong_show' : Words . text ( 'prototype.074' ) , 'huogong_discard' : Words . text ( 'prototype.075' ) , 'pin_dian_submit' : Words . text ( 'prototype.076' ) , 'jiedaosharen_command' : Words . text ( 'prototype.077' ) }
	var prefix : String = str ( hints . get ( reason , '' ) )
	if prefix != '' : return prefix
	match request . kind_token :
		'CHOOSE_ACTION' : return Words . text ( 'prototype.078' )
		'CHOOSE_CARDS' : return Words . text ( 'prototype.079' ) % [ request . min_count , request . max_count if int ( request . max_count ) >= 0 else request . card_candidates . size ( ) ]
		'CHOOSE_TARGETS' : return Words . text ( 'prototype.080' ) % [ request . min_targets , request . max_targets ]
		'JUDGMENT_CHOICE' : return Words . text ( 'prototype.081' )
	return Words . text ( 'prototype.082' )
func _build_choices ( parent : Node , request : Dictionary ) -> void :
	match request . kind_token :
		'CHOOSE_ACTION' :
			if selected_card >= 0 or selected_target >= 0 :
				_button ( parent , Words . text ( 'prototype.083' ) , func ( ) : _clear_draft ( ) ; _refresh ( true ) )
			var count := 0
			for action in request . get ( 'actions' , [ ] ) :
				if action . name == 'pass' : continue
				if selected_card >= 0 and int ( action . get ( 'card_id' , -1 ) ) != selected_card : continue
				if selected_target >= 0 and not action . get ( 'targets' , [ ] ) . has ( selected_target ) and int ( action . get ( 'forced_slash_target_seat_id' , -1 ) ) != selected_target : continue
				var value : Dictionary = action . duplicate ( true )
				var title := _action_text ( action )
				if draft . get ( 'action_kind' , '' ) == action . name and draft . get ( 'card_id' , -1 ) == action . get ( 'card_id' , -1 ) and draft . get ( 'targets' , [ ] ) == action . get ( 'targets' , [ ] ) : title = '✓ ' + title
				_button ( parent , title , func ( ) : _choose_action ( value ) )
				count += 1
			if count == 0 : _wrapped ( parent , Words . text ( 'prototype.084' ) )
			if draft . get ( 'action_kind' , '' ) == 'use_vision_slash' : _wrapped ( parent , Words . text ( 'prototype.085' ) )
		'CHOOSE_CARDS' :
			for card_id in request . get ( 'card_candidates' , [ ] ) :
				var id := int ( card_id )
				_button ( parent , ( '✓ ' if draft . get ( 'card_ids' , [ ] ) . has ( id ) else '' ) + _card_text ( id ) , func ( ) : _toggle_card ( id ) )
		'CHOOSE_TARGETS' :
			for seat_id in request . get ( 'target_candidates' , [ ] ) :
				var id := int ( seat_id )
				_button ( parent , ( '✓ ' if draft . get ( 'targets' , [ ] ) . has ( id ) else '' ) + Words . text ( 'prototype.086' ) % _seat_number ( id ) , func ( ) : _toggle_target ( id ) )
		_ :
			for option in request . get ( 'options' , [ ] ) :
				var value : Variant = option
				_button ( parent , ( '✓ ' if draft . get ( 'option' ) == value else '' ) + _option_text ( value ) , func ( ) : draft [ 'option' ] = value ; _refresh ( true ) )
			if request . get ( 'context' , { } ) . get ( 'need_rank' , false ) :
				_label ( parent , Words . text ( 'prototype.087' ) , 14 )
				var rank := SpinBox . new ( )
				rank . min_value = int ( request . context . get ( 'rank_min' , 1 ) )
				rank . max_value = int ( request . context . get ( 'rank_max' , 13 ) )
				rank . value = draft . get ( 'rank' , rank . min_value )
				draft [ 'rank' ] = int ( rank . value )
				rank . value_changed . connect ( func ( value : float ) : draft [ 'rank' ] = int ( value ) )
				parent . add_child ( rank )
func _choose_action ( action : Dictionary ) -> void :
	draft . clear ( )
	draft [ 'action_kind' ] = action . name
	for key in [ 'card_id' , 'targets' , 'effect_scope_id' , 'forced_slash_target_seat_id' ] :
		if action . has ( key ) : draft [ key ] = action [ key ]
	_refresh ( true )
func _seat_number ( seat_id : int ) -> int :
	return obs . get ( 'seat_order' , [ ] ) . find ( seat_id ) + 1
func _relative_seat_index ( seat_id : int ) -> int :
	var order : Array = obs . get ( 'seat_order' , [ ] )
	if order . is_empty ( ) : return 0
	return posmod ( order . find ( seat_id ) - order . find ( int ( obs . get ( 'observer_seat_id' , 1 ) ) ) , order . size ( ) )
func _action_text ( action : Dictionary ) -> String :
	var name := str ( action . name )
	var label : String = { 'use_card' : Words . text ( 'prototype.088' ) , 'recast' : Words . text ( 'prototype.089' ) , 'use_vision_slash' : Words . text ( 'prototype.090' ) , 'pin_dian' : Words . text ( 'prototype.091' ) , 'pass' : Words . text ( 'prototype.092' ) } . get ( name , Words . text ( 'prototype.093' ) )
	var card := _card_text ( int ( action . card_id ) ) if action . has ( 'card_id' ) else ''
	var targets : Array = [ ]
	for seat in action . get ( 'targets' , [ ] ) : targets . append ( Words . text ( 'prototype.094' ) % _seat_number ( int ( seat ) ) )
	var suffix := ' → ' + '/' . join ( targets ) if not targets . is_empty ( ) else ''
	if action . has ( 'forced_slash_target_seat_id' ) : suffix += Words . text ( 'prototype.095' ) % _seat_number ( int ( action . forced_slash_target_seat_id ) )
	return '%s %s%s' % [ label , card , suffix ]
func _option_text ( value : Variant ) -> String :
	return Words . option ( value )
func _payload ( ) -> Dictionary :
	var result := draft . duplicate ( true )
	var kind := str ( obs . get ( 'pending_request' , { } ) . get ( 'kind_token' , '' ) )
	if kind == 'CHOOSE_CARDS' and not result . has ( 'card_ids' ) : result [ 'card_ids' ] = [ ]
	if kind == 'CHOOSE_TARGETS' and not result . has ( 'targets' ) : result [ 'targets' ] = [ ]
	return result
func _can_pass ( request : Dictionary ) -> bool :
	if not request . get ( 'candidates_visible' , false ) : return false
	if request . get ( 'kind_token' ) == 'CHOOSE_ACTION' :
		for action in request . get ( 'actions' , [ ] ) :
			if action . name == 'pass' : return true
	if request . get ( 'kind_token' ) == 'CHOOSE_CARDS' : return request . get ( 'can_pass' , false )
	return request . get ( 'options' , [ ] ) . has ( 'pass' )
func _pass_payload ( request : Dictionary ) -> Dictionary :
	if request . get ( 'kind_token' ) == 'CHOOSE_ACTION' : return { 'action_kind' : 'pass' }
	if request . get ( 'kind_token' ) == 'CHOOSE_CARDS' : return { 'pass' : true }
	if request . get ( 'kind_token' ) == 'CHOOSE_TARGETS' : return { 'targets' : [ ] }
	return { 'option' : 'pass' }
func _card_clicked ( card_id : int ) -> void :
	if not _card_allowed ( card_id ) : return
	if obs . pending_request . kind_token == 'CHOOSE_CARDS' or draft . get ( 'action_kind' , '' ) == 'use_vision_slash' : _toggle_card ( card_id )
	else :
		selected_card = card_id if selected_card != card_id else -1
		draft . clear ( )
		_refresh ( true )
func _toggle_card ( card_id : int ) -> void :
	var values : Array = draft . get ( 'card_ids' , [ ] )
	if values . has ( card_id ) : values . erase ( card_id )
	else : values . append ( card_id )
	draft [ 'card_ids' ] = values
	_refresh ( true )
func _seat_clicked ( seat : int ) -> void :
	if not obs . get ( 'pending_request' , { } ) . get ( 'candidates_visible' , false ) or model . autoplay : return
	if obs . pending_request . kind_token == 'CHOOSE_TARGETS' :
		if obs . pending_request . target_candidates . has ( seat ) : _toggle_target ( seat )
	elif obs . pending_request . kind_token == 'CHOOSE_ACTION' :
		selected_target = seat if selected_target != seat else -1
		draft . clear ( )
		_refresh ( true )
func _toggle_target ( seat : int ) -> void :
	var values : Array = draft . get ( 'targets' , [ ] )
	if values . has ( seat ) : values . erase ( seat )
	else : values . append ( seat )
	draft [ 'targets' ] = values
	_refresh ( true )
func _event_line ( event : Dictionary ) -> String :
	return preload ( 'res://src/presentation/ui/battle_log.gd' ) . new ( obs , text_names ) . line ( event )
func _new_game ( ) -> void :
	var seats := seat_picker . get_selected_id ( )
	var level : String = Model . NEW_GAME_DIFFICULTIES [ level_picker . selected ]
	var seed_value := int ( seed_input . value )
	if model . start ( seed_value , seats , level ) :
		_clear_draft ( )
		_refresh ( true )
func _notification ( what : int ) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST :
		model . save ( )
		model . close ( )
		get_tree ( ) . quit ( )
func _exit_tree ( ) -> void :
	model . close ( )
