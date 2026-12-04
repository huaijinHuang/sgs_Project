import os, sys, struct, zipfile
sys.path.insert(0, '/tmp')
import gdc_compiler
from dump_all_presentation import gdc_to_source

orig_apk = '/working_dir/c_587b768848bb77d2/user_uploaded_files/ttl=63d/user_uploaded/sgs-android-test.apk'

def replace_exact(src, old, new, label=""):
    assert old in src, f"Missing block in {label}:\n{old}"
    return src.replace(old, new, 1)

# Re-extract clean original APK to /tmp/apk and decompile clean base to /tmp/decompiled_ui
with zipfile.ZipFile(orig_apk, 'r') as z:
    z.extractall('/tmp/apk')
    orig_proj = z.read('assets/project.binary')

os.system('python3 /tmp/dump_all_presentation.py > /dev/null')

# 1. Update project.binary to 960x520 (expand + canvas_items + fractional)
count = struct.unpack('<I', orig_proj[4:8])[0]
pos = 8
entries = []
for i in range(count):
    klen = struct.unpack('<I', orig_proj[pos:pos+4])[0]
    pos += 4
    key = orig_proj[pos:pos+klen].decode('utf-8')
    pos += klen
    vlen = struct.unpack('<I', orig_proj[pos:pos+4])[0]
    pos += 4
    val_bytes = orig_proj[pos:pos+vlen]
    pos += vlen
    if key == 'display/window/size/viewport_width':
        val_bytes = gdc_compiler.encode_variant(960)
    elif key == 'display/window/size/viewport_height':
        val_bytes = gdc_compiler.encode_variant(520)
    elif key == 'display/window/size/window_width_override':
        val_bytes = gdc_compiler.encode_variant(0)
    elif key == 'display/window/size/window_height_override':
        val_bytes = gdc_compiler.encode_variant(0)
    elif key == 'display/window/stretch/mode':
        val_bytes = gdc_compiler.encode_variant('canvas_items')
    elif key == 'display/window/stretch/aspect':
        val_bytes = gdc_compiler.encode_variant('expand')
    entries.append((key, val_bytes))
    if key == 'display/window/stretch/aspect':
        entries.append(('display/window/stretch/scale_mode', gdc_compiler.encode_variant('fractional')))

out_proj = bytearray(b'ECFG')
out_proj += struct.pack('<I', len(entries))
for key, val_bytes in entries:
    kb = key.encode('utf-8')
    out_proj += struct.pack('<I', len(kb)) + kb
    out_proj += struct.pack('<I', len(val_bytes)) + val_bytes

with open('/tmp/apk/assets/project.binary', 'wb') as f:
    f.write(out_proj)
print("1. Updated project.binary to 960x520 mobile canvas")

# 2. mobile_layout.gd: DESIGN_SIZE = Vector2i(960, 520) + DisplayServer.get_safe_area() + non-overflowing font_size
mobile_layout_gd = """extends RefCounted
const DESIGN_SIZE : = Vector2i ( 960 , 520 )
static func enabled ( ) -> bool :
	return OS . has_feature ( 'android' ) or OS . get_cmdline_user_args ( ) . has ( '--mobile-preview' )
static func configure ( window : Window ) -> void :
	window . content_scale_size = DESIGN_SIZE
	window . content_scale_mode = Window . CONTENT_SCALE_MODE_CANVAS_ITEMS
	window . content_scale_aspect = Window . CONTENT_SCALE_ASPECT_EXPAND
	if not OS . has_feature ( 'android' ) :
		window . size = Vector2i ( 1144 , 520 )
		for argument in OS . get_cmdline_user_args ( ) :
			if argument . begins_with ( '--preview-size=' ) :
				var dimensions : = argument . trim_prefix ( '--preview-size=' ) . split ( 'x' )
				if dimensions . size ( ) == 2 and dimensions [ 0 ] . to_int ( ) > 0 and dimensions [ 1 ] . to_int ( ) > 0 :
					window . size = Vector2i ( dimensions [ 0 ] . to_int ( ) , dimensions [ 1 ] . to_int ( ) )
static func get_safe_area ( ) -> Rect2i :
	if DisplayServer . has_method ( 'get_safe_area' ) :
		return DisplayServer . call ( 'get_safe_area' )
	return DisplayServer . get_display_safe_area ( )
static func safe_rect ( canvas_size : Vector2 ) -> Rect2 :
	var screen : = Vector2 ( DisplayServer . window_get_size ( ) )
	var safe : = Rect2 ( get_safe_area ( ) )
	var left : float = 12.0
	var top : float = 6.0
	var right : float = 12.0
	var bottom : float = 6.0
	if screen . x > 0.0 and screen . y > 0.0 and safe . size . x > 0.0 and safe . size . y > 0.0 :
		left = maxf ( left , safe . position . x / screen . x * canvas_size . x )
		top = maxf ( top , safe . position . y / screen . y * canvas_size . y )
		right = maxf ( right , ( screen . x - safe . end . x ) / screen . x * canvas_size . x )
		bottom = maxf ( bottom , ( screen . y - safe . end . y ) / screen . y * canvas_size . y )
		for cutout in DisplayServer . get_display_cutouts ( ) :
			var rect : Rect2 = Rect2 ( cutout )
			if rect . position . x <= 8.0 and rect . end . x < screen . x * 0.25 :
				left = maxf ( left , rect . end . x / screen . x * canvas_size . x + 6.0 )
			if rect . end . x >= screen . x - 8.0 and rect . position . x > screen . x * 0.75 :
				right = maxf ( right , ( screen . x - rect . position . x ) / screen . x * canvas_size . x + 6.0 )
			if rect . position . y <= 8.0 and rect . end . y < screen . y * 0.2 :
				top = maxf ( top , rect . end . y / screen . y * canvas_size . y + 4.0 )
	if enabled ( ) :
		var aspect : float = canvas_size . x / maxf ( 1.0 , canvas_size . y )
		var side_pad : float = 24.0 if aspect >= 1.85 else 12.0
		left = maxf ( left , side_pad )
		right = maxf ( right , side_pad )
		top = maxf ( top , 6.0 )
		bottom = maxf ( bottom , 6.0 )
	return Rect2 ( left , top , maxf ( 320.0 , canvas_size . x - left - right ) , maxf ( 240.0 , canvas_size . y - top - bottom ) )
static func font_size ( requested : int ) -> int :
	if requested <= 11 : return 12
	if requested <= 12 : return 13
	return mini ( 64 , requested )
"""

# 3. visual_theme.gd: crisp padding & font sizes that never clip inside compact mobile controls
with open('/tmp/decompiled_ui/ui/visual_theme.gd', 'r', encoding='utf-8') as f:
    visual_theme_gd = f.read()

visual_theme_gd = visual_theme_gd.replace(
    "box . content_margin_left = 12\n\tbox . content_margin_right = 12\n\tbox . content_margin_top = 9\n\tbox . content_margin_bottom = 9",
    "box . content_margin_left = 8\n\tbox . content_margin_right = 8\n\tbox . content_margin_top = 4\n\tbox . content_margin_bottom = 4"
).replace(
    "skin . default_font_size = 16",
    "skin . default_font_size = 15"
).replace(
    "skin . set_font_size ( 'font_size' , 'TooltipLabel' , 15 )",
    "skin . set_font_size ( 'font_size' , 'TooltipLabel' , 15 )\n\tskin . set_font_size ( 'font_size' , 'PopupMenu' , 16 )\n\tskin . set_constant ( 'v_separation' , 'PopupMenu' , 8 )"
).replace(
    "track . content_margin_left = 4\n\t\ttrack . content_margin_right = 4\n\t\ttrack . content_margin_top = 4\n\t\ttrack . content_margin_bottom = 4",
    "track . content_margin_left = 5\n\t\ttrack . content_margin_right = 5\n\t\ttrack . content_margin_top = 5\n\t\ttrack . content_margin_bottom = 5"
)

# 4. hero_art.gd: adapt sidebar & health pip positions for compact mobile seat cards
with open('/tmp/decompiled_ui/ui/hero_art.gd', 'r', encoding='utf-8') as f:
    hero_art_gd = f.read()

old_sidebar = """func _draw_sidebar ( ) -> void :
	var color : = tint if alive else Visuals . TEXT_DISABLED
	draw_rect ( Rect2 ( 6 , 30 , sidebar_width , size . y - 36 ) , Visuals . RECESSED )
	draw_line ( Vector2 ( sidebar_width + 4 , 32 ) , Vector2 ( sidebar_width + 4 , size . y - 7 ) , Color ( color . lightened ( 0.3 ) , 0.35 ) , 1 , True )"""

new_sidebar = """func _draw_sidebar ( ) -> void :
	var color : = tint if alive else Visuals . TEXT_DISABLED
	var compact : bool = size . y < 160
	var top_y : float = 22.0 if compact else 30.0
	draw_rect ( Rect2 ( 4 if compact else 6 , top_y , sidebar_width , size . y - top_y - 4 ) , Visuals . RECESSED )
	draw_line ( Vector2 ( sidebar_width + ( 3 if compact else 4 ) , top_y + 2 ) , Vector2 ( sidebar_width + ( 3 if compact else 4 ) , size . y - 5 ) , Color ( color . lightened ( 0.3 ) , 0.35 ) , 1 , True )"""

hero_art_gd = replace_exact(hero_art_gd, old_sidebar, new_sidebar, "hero_art._draw_sidebar")

old_pips = """	for index in range ( count ) :
		var rect : = Rect2 ( start + index * pitch , 61 , pitch - 2 , 7 )
		draw_rect ( rect , pip_color if alive and index < health else Visuals . HEALTH_EMPTY )
		draw_rect ( rect , Color ( pip_color , 0.35 ) , False , 1 )"""

new_pips = """	var pip_y : float = 47.0 if compact else 61.0
	var pip_h : float = 5.0 if compact else 7.0
	for index in range ( count ) :
		var rect : = Rect2 ( start + index * pitch , pip_y , pitch - 2 , pip_h )
		draw_rect ( rect , pip_color if alive and index < health else Visuals . HEALTH_EMPTY )
		draw_rect ( rect , Color ( pip_color , 0.35 ) , False , 1 )"""

hero_art_gd = replace_exact(hero_art_gd, old_pips, new_pips, "hero_art.pips")

# 5. prototype_table.gd
with open('/tmp/decompiled_ui/prototype/prototype_table.gd', 'r', encoding='utf-8') as f:
    prototype_table_gd = f.read()

prototype_table_gd = prototype_table_gd.replace(
    "skin . default_font_size = 16",
    "skin . default_font_size = 15"
).replace(
    "get_window ( ) . min_size = Vector2i ( 1100 , 800 )",
    "if not OS . has_feature ( 'android' ) : get_window ( ) . min_size = Vector2i ( 960 , 520 )"
).replace(
    "result . content_margin_left = 12\n\tresult . content_margin_right = 12\n\tresult . content_margin_top = 8\n\tresult . content_margin_bottom = 8",
    "result . content_margin_left = 8\n\tresult . content_margin_right = 8\n\tresult . content_margin_top = 4\n\tresult . content_margin_bottom = 4"
)

# 6. game_ui.gd: Refactored Mobile Battle UI
with open('/tmp/decompiled_ui/ui/game_ui.gd', 'r', encoding='utf-8') as f:
    game_ui_gd = f.read()

# 6a. Call deferred _layout in _ready so safe_rect updates after Android viewport initialization
old_ready_end = """	_layout ( )
	_show_page ( 'lobby' )
	_fit_initial_window ( )"""
new_ready_end = """	_layout ( )
	_show_page ( 'lobby' )
	_fit_initial_window ( )"""
game_ui_gd = replace_exact(game_ui_gd, old_ready_end, new_ready_end, "game_ui._ready")

# 6b. _safe_rect and _button (NEVER override explicit min_size.x!)
old_btn = """func _button ( parent : Node , value : String , callback : Callable , min_size : Vector2 = Vector2 ( 0 , 38 ) ) -> Button :
	if mobile_layout and min_size . y >= 34 : min_size . y = maxf ( 44 , min_size . y )
	var button : = super . _button ( parent , value , callback , min_size )
	_wire_button ( button )
	return button"""

new_btn = """func _safe_rect ( ) -> Rect2 :
	return MobileLayout . safe_rect ( size ) if mobile_layout else Rect2 ( 12 , 6 , maxf ( 320.0 , size . x - 24 ) , maxf ( 240.0 , size . y - 12 ) )
func _button ( parent : Node , value : String , callback : Callable , min_size : Vector2 = Vector2 ( 0 , 34 ) ) -> Button :
	var button : = super . _button ( parent , value , callback , min_size )
	_wire_button ( button )
	return button"""
game_ui_gd = replace_exact(game_ui_gd, old_btn, new_btn, "game_ui._button")

# 6c. Compact mobile seat dimensions: 148x114 for 5-player, 136x108 for 8-player
old_seat_dim = """func _seat_dimensions ( ) -> Vector2 :
	return Vector2 ( 144 , 218 ) if size . x < 1320 or size . y < 860 else Vector2 ( 172 , 244 )"""
new_seat_dim = """func _seat_dimensions ( ) -> Vector2 :
	return Vector2 ( 136 , 108 ) if obs . get ( 'players' , [ ] ) . size ( ) > 5 else Vector2 ( 148 , 114 )"""
game_ui_gd = replace_exact(game_ui_gd, old_seat_dim, new_seat_dim, "game_ui._seat_dimensions")

# 6d. Refactored _build_top and _layout with 4 non-overlapping bands and explicit synchronous rects
old_top_layout = """func _build_top ( ) -> void :
	top_root = Control . new ( )
	add_child ( top_root )
	identities_label = _label ( top_root , '' , 18 , GOLD )
	identities_label . position = Vector2 ( 24 , 20 )
	phase_title = _label ( top_root , '' , 22 , GOLD )
	phase_title . name = 'PhaseTitle'
	phase_title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_title . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	phase_note = _label ( top_root , '' , 13 , MUTED )
	phase_note . name = 'PhaseNote'
	phase_note . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_note . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	var tools_row : = HBoxContainer . new ( )
	tools_row . name = 'Tools'
	tools_row . add_theme_constant_override ( 'separation' , 10 )
	top_root . add_child ( tools_row )
	_button ( tools_row , UI . text ( 'tracker' ) , func ( ) : _open_modal ( 'tracker' ) )
	_button ( tools_row , UI . text ( 'settings' ) , func ( ) : _open_modal ( 'settings' ) )
	_button ( tools_row , UI . text ( 'log' ) , func ( ) : _open_modal ( 'log' ) )
	var row : = HBoxContainer . new ( )
	row . position = Vector2 ( 24 , 61 )
	row . add_theme_constant_override ( 'separation' , 8 )
	top_root . add_child ( row )
	_button ( row , UI . text ( 'back' ) , _return_lobby )
	save_button = _button ( row , Words . text ( 'prototype.008' ) , func ( ) : model . save ( ) ; _refresh ( True ) )
	_button ( row , Words . text ( 'prototype.009' ) , _load_game )
	auto_button = _button ( row , Words . text ( 'prototype.010' ) , func ( ) : model . toggle_autoplay ( ) ; _clear_draft ( ) ; _refresh ( True ) )
	_result_button = _button ( top_root , '对局结算' , func ( ) : _show_page ( 'result' ) , Vector2 ( 104 , 34 ) )
	_result_button . name = 'ShowResult'
	_result_button . theme_type_variation = 'AccentButton'
	_result_button . position = Vector2 ( 440 , 62 )
	_result_button . hide ( )
	status_label = _label ( top_root , '' , 13 , MUTED )
	status_label . position = Vector2 ( 558 , 72 )
	status_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
func _layout ( ) -> void :
	if table_root == None : return
	table_root . position = Vector2 ( 24 , 110 )
	table_root . size = Vector2 ( size . x - 48 , size . y - 364 )
	hand_root . position = Vector2 ( 24 , size . y - 238 )
	hand_root . size = Vector2 ( size . x - 400 , 214 )
	side_root . position = Vector2 ( size . x * 0.3 , size . y - 498 )
	side_root . size = Vector2 ( 226 if size . x < 1320 else 300 , 182 )
	_place_center_regions ( )
	top_root . get_node ( 'Tools' ) . position = Vector2 ( size . x - 312 , 14 )
	var compact : bool = size . x < 1320 or size . y < 860
	phase_title . position = Vector2 ( ( size . x - 330 ) * 0.5 , 14 )
	phase_title . size = Vector2 ( 330 , 32 )
	phase_title . add_theme_font_size_override ( 'font_size' , 18 if compact else 22 )
	phase_note . position = Vector2 ( phase_title . position . x , 48 )
	phase_note . size = Vector2 ( 330 , 20 )
	phase_note . add_theme_font_size_override ( 'font_size' , 12 if compact else 13 )
	status_label . size = Vector2 ( size . x - 582 , 24 )
	if own_root != None :
		own_root . size = Vector2 ( 200 , 260 ) if compact else Vector2 ( 220 , 280 )
		own_root . position = size - own_root . size - Vector2 ( 24 , 24 )
		action_root . position = Vector2 ( 24 , size . y - 300 )
		position_recent_cards ( False )
	if page_root != None and page != 'table' : _show_page ( page )
	if modal_root != None and modal_root . visible :
		if modal_kind == 'tracker' : _layout_tracker_dialog ( )
		if modal_kind == 'hero' : _layout_hero_detail ( )
		dialog_box . position = ( size - dialog_box . size ) * 0.5
	_refresh ( True )"""

new_top_layout = """func _build_top ( ) -> void :
	top_root = Control . new ( )
	top_root . name = 'TopRoot'
	add_child ( top_root )
	var row : = HBoxContainer . new ( )
	row . name = 'TopActions'
	row . position = Vector2 ( 0 , 2 )
	row . add_theme_constant_override ( 'separation' , 4 )
	top_root . add_child ( row )
	_button ( row , '返回' , _return_lobby , Vector2 ( 56 , 32 ) )
	auto_button = _button ( row , '托管' , func ( ) : model . toggle_autoplay ( ) ; _clear_draft ( ) ; _refresh ( True ) , Vector2 ( 68 , 32 ) )
	save_button = _button ( row , '存档' , func ( ) : model . save ( ) ; _refresh ( True ) , Vector2 ( 56 , 32 ) )
	_button ( row , '读档' , _load_game , Vector2 ( 56 , 32 ) )
	_result_button = _button ( row , '结算' , func ( ) : _show_page ( 'result' ) , Vector2 ( 60 , 32 ) )
	_result_button . name = 'ShowResult'
	_result_button . theme_type_variation = 'AccentButton'
	_result_button . hide ( )
	phase_title = _label ( top_root , '' , 15 , GOLD )
	phase_title . name = 'PhaseTitle'
	phase_title . horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	phase_title . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	phase_note = _label ( top_root , '' , 12 , MUTED )
	phase_note . name = 'PhaseNote'
	phase_note . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	phase_note . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	identities_label = _label ( top_root , '' , 12 , GOLD )
	identities_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identities_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	status_label = _label ( top_root , '' , 11 , MUTED )
	status_label . visible = False
	var tools_row : = HBoxContainer . new ( )
	tools_row . name = 'Tools'
	tools_row . add_theme_constant_override ( 'separation' , 6 )
	top_root . add_child ( tools_row )
	_button ( tools_row , '记牌' , func ( ) : _open_modal ( 'tracker' ) , Vector2 ( 58 , 32 ) )
	_button ( tools_row , '战况' , func ( ) : _open_modal ( 'log' ) , Vector2 ( 58 , 32 ) )
	_button ( tools_row , '设置' , func ( ) : _open_modal ( 'settings' ) , Vector2 ( 58 , 32 ) )
func _layout ( ) -> void :
	if table_root == None : return
	var safe : = _safe_rect ( )
	var sl : float = safe . position . x
	var st : float = safe . position . y
	var top_h : float = 36.0
	var hand_h : float = 148.0
	var action_h : float = 36.0
	var own_size : = Vector2 ( 182 , 148 )
	top_root . position = Vector2 ( sl , st )
	top_root . size = Vector2 ( safe . size . x , top_h )
	var tools : Control = top_root . get_node ( 'Tools' )
	var tools_w : float = 186.0
	tools . position = Vector2 ( safe . size . x - tools_w , 2.0 )
	tools . size = Vector2 ( tools_w , 32.0 )
	var act_w : float = 314.0 if ( is_instance_valid ( _result_button ) and _result_button . visible ) else 248.0
	var center_x : float = act_w + 8.0
	var center_w : float = maxf ( 160.0 , safe . size . x - act_w - tools_w - 16.0 )
	phase_title . position = Vector2 ( center_x , 0.0 )
	phase_title . size = Vector2 ( center_w * 0.48 , 19.0 )
	phase_note . position = Vector2 ( center_x + center_w * 0.48 , 1.0 )
	phase_note . size = Vector2 ( center_w * 0.52 , 18.0 )
	identities_label . position = Vector2 ( center_x , 19.0 )
	identities_label . size = Vector2 ( center_w , 16.0 )
	status_label . visible = False
	var hand_y : float = safe . end . y - hand_h
	var action_y : float = hand_y - action_h - 4.0
	var table_top : float = st + top_h + 4.0
	var table_h : float = maxf ( 180.0 , action_y - 4.0 - table_top )
	table_root . position = Vector2 ( sl , table_top )
	table_root . size = Vector2 ( safe . size . x , table_h )
	hand_root . position = Vector2 ( sl , hand_y )
	hand_root . size = Vector2 ( safe . size . x - own_size . x - 8.0 , hand_h )
	side_root . size = Vector2 ( 248.0 , 132.0 )
	_place_center_regions ( )
	if own_root != None :
		own_root . size = own_size
		own_root . position = Vector2 ( safe . end . x - own_size . x , safe . end . y - own_size . y )
		action_root . position = Vector2 ( sl + 4.0 , action_y )
		action_root . size = Vector2 ( 440.0 , action_h )
		position_recent_cards ( False )
	if page_root != None and page != 'table' : _show_page ( page )
	if modal_root != None and modal_root . visible :
		if modal_kind == 'tracker' : _layout_tracker_dialog ( )
		if modal_kind == 'hero' : _layout_hero_detail ( )
		dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
	_refresh ( True )"""
game_ui_gd = replace_exact(game_ui_gd, old_top_layout, new_top_layout, "game_ui._build_top/_layout")

# 6e. Shorten auto_button text in _refresh
old_identities_refresh = """	identities_label . text = '  ·  ' . join ( labels )"""
new_identities_refresh = """	identities_label . text = ' · ' . join ( labels )
	auto_button . text = '托管中' if model . autoplay else '托管'"""
game_ui_gd = replace_exact(game_ui_gd, old_identities_refresh, new_identities_refresh, "game_ui._refresh.identities")

# 6f. Keep Lobby, Selection, and Pool pages clean for 520p (user noted "其他界面倒是好多了")
old_pages = r"""	_label ( page_root , '三国杀 · 云庭' , 24 , GOLD ) . position = Vector2 ( 40 , 28 )
	_label ( page_root , UI . text ( 'test_note' ) , 13 , MUTED ) . position = Vector2 ( 40 , size . y - 44 )
	if next == 'lobby' : _build_lobby ( )
	elif next == 'select' : _build_selection ( )
	elif next == 'pool' : _build_pool ( )
	elif next == 'result' : _build_result ( )
	if changed : _animate_entry ( page_root )
func _build_lobby ( ) -> void :
	var content : = VBoxContainer . new ( )
	var width : = minf ( 1400 if mobile_layout else 1040 , size . x - 120 )
	content . position = Vector2 ( ( size . x - width ) * 0.5 , 128 if size . y < 860 else 160 )
	content . size = Vector2 ( width , 580 )
	content . add_theme_constant_override ( 'separation' , 18 )
	page_root . add_child ( content )
	_label ( content , '云 庭  ·  群 英 会' , 17 , GOLD )
	_label ( content , '一席风云，落子天下。' , 44 if size . x < 1320 else 52 , VisualTheme . PAPER )
	_label ( content , '执掌武将，藏锋于心。选择你的战场，开启一场身份与谋略的交锋。' , 17 , MUTED )
	var divider : = HSeparator . new ( )
	divider . modulate = Color ( GOLD , 0.45 )
	content . add_child ( divider )
	var row : = HBoxContainer . new ( )
	row . add_theme_constant_override ( 'separation' , 24 )
	content . add_child ( row )
	for seats in [ 5 , 8 ] :
		var entry : = VBoxContainer . new ( )
		row . add_child ( entry )
		var title : = UI . text ( 'five' ) if seats == 5 else UI . text ( 'eight' )
		var value : int = seats
		var dimensions : = Vector2 ( ( width - 24 ) * 0.5 , 224 )
		var button : = _button ( entry , title , func ( ) : _begin_mode ( value ) , dimensions )
		button . name = 'Mode%d' % seats
		button . tooltip_text = '%s · 抽取身份，选择武将后入席' % title
		for state in [ 'font_color' , 'font_hover_color' , 'font_pressed_color' , 'font_focus_color' , 'font_hover_pressed_color' ] : button . add_theme_color_override ( state , Color . TRANSPARENT )
		var accent : = GOLD if seats == 5 else JADE
		button . add_theme_stylebox_override ( 'normal' , _hero_surface ( VisualTheme . SURFACE , Color ( accent , 0.65 ) ) )
		var number : = _fixed_label ( button , 'ModeNumber' , '0%d' % seats , Rect2 ( dimensions . x - 114 , 20 , 88 , 84 ) , 68 , Color ( accent , 0.2 ) )
		number . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_fixed_label ( button , 'ModeTag' , '快意交锋' if seats == 5 else '群雄逐鹿' , Rect2 ( 26 , 22 , 200 , 26 ) , 14 , accent )
		_fixed_label ( button , 'ModeTitle' , title , Rect2 ( 26 , 60 , 290 , 44 ) , 30 , INK )
		_fixed_label ( button , 'ModeDescription' , '节奏明快，步步争先' if seats == 5 else '八方博弈，谋定后动' , Rect2 ( 26 , 116 , 330 , 30 ) , 17 , MUTED )
		_fixed_label ( button , 'ModeAction' , '选择武将   →' , Rect2 ( 26 , 174 , 250 , 28 ) , 18 , accent )
		_label ( entry , '主公 1 · 忠臣 1 · 反贼 2 · 内奸 1' if seats == 5 else '主公 1 · 忠臣 2 · 反贼 4 · 内奸 1' , 14 , MUTED )
	var links : = HBoxContainer . new ( )
	links . add_theme_constant_override ( 'separation' , 16 )
	content . add_child ( links )
	_button ( links , UI . text ( 'pool' ) , func ( ) : _show_page ( 'pool' ) , Vector2 ( 150 , 48 ) )
	_button ( links , UI . text ( 'continue' ) , _load_game , Vector2 ( 220 , 48 ) )
	_button ( links , UI . text ( 'settings' ) , func ( ) : _open_modal ( 'settings' ) , Vector2 ( 150 , 48 ) )
	_label ( content , 'AI 难度、开局种子可在设置的「对局」中调整。' , 14 , MUTED )
	_label ( content , model . message if model . message != Words . text ( 'prototype.117' ) else '' , 14 , WARN )
func _begin_mode ( seats : int ) -> void :
	setup_seats = seats
	var difficulty : String = UIModel . NEW_GAME_DIFFICULTIES [ setup_level ]
	if model . prepare ( setup_seed , seats , difficulty ) :
		_preview_identity = str ( model . opening . identity )
		_show_page ( 'select' )
	else :
		model . message = '开局准备失败，请检查开发武将池与牌表。'
		_show_page ( 'lobby' )
func _build_selection ( ) -> void :
	var width : float = minf ( 1500 if mobile_layout else 1080 , size . x - 80 )
	var left : float = ( size . x - width ) * 0.5
	var step : = _fixed_label ( page_root , 'SelectionStep' , '01  确认身份     /     02  挑选武将     /     03  入席交锋' , Rect2 ( size . x - 620 , 34 , 580 , 25 ) , 15 , MUTED )
	step . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var identity_panel : = Panel . new ( )
	identity_panel . position = Vector2 ( left , 112 )
	identity_panel . size = Vector2 ( width , 218 )
	identity_panel . add_theme_stylebox_override ( 'panel' , _style ( VisualTheme . SURFACE , GOLD , 14 ) )
	page_root . add_child ( identity_panel )
	_label ( identity_panel , UI . text ( 'your_identity' ) , 16 , MUTED ) . position = Vector2 ( 28 , 22 )
	_label ( identity_panel , str ( IDENTITIES . get ( model . opening . identity , '' ) ) , 46 , GOLD ) . position = Vector2 ( 28 , 58 )
	var descriptions : = { 'lord' : '与忠臣同心，击败反贼与内奸。' , 'loyalist' : '守护主公，协助主公阵营获胜。' , 'rebel' : '与反贼同伴协作，击败主公。' , 'spy' : '隐忍周旋，成为最后的胜者。' }
	_label ( identity_panel , str ( descriptions . get ( model . opening . identity , '' ) ) , 20 , INK ) . position = Vector2 ( 230 , 42 )
	_label ( identity_panel , '%s · 你操作 %d 号位\n主公位：1 号 · 其他身份保持隐藏' % [ UI . text ( 'five' ) if setup_seats == 5 else UI . text ( 'eight' ) , int ( model . opening . seat_number ) ] , 16 , MUTED ) . position = Vector2 ( 230 , 92 )
	_label ( identity_panel , '请选择下方武将，再确认入席。本页不会推进对局。' , 15 , JADE ) . position = Vector2 ( 230 , 161 )
	_label ( page_root , UI . text ( 'candidate' ) , 22 , GOLD ) . position = Vector2 ( left , 356 )
	var row : = HBoxContainer . new ( )
	var compact : bool = size . y < 860
	row . position = Vector2 ( left , 392 if compact else 406 )
	row . add_theme_constant_override ( 'separation' , 18 )
	page_root . add_child ( row )
	var candidate_count : int = maxi ( 1 , model . candidates . size ( ) )
	var card_width : float = ( width - 18 * ( candidate_count - 1 ) ) / candidate_count
	for hero in model . candidates :
		var id : String = hero . hero_id
		var button : = _hero_tile ( row , hero , Vector2 ( card_width , 232 if compact else 252 ) , func ( ) : _select_hero ( id ) )
		hero_buttons [ id ] = button
		if model . selected_hero == id :
			button . add_theme_stylebox_override ( 'normal' , _hero_surface ( VisualTheme . GOLD_SURFACE , GOLD , True ) )
			button . get_node ( 'TestBadge' ) . text = '已选择  ✓'
	selected_label = _label ( page_root , UI . text ( 'select_hint' ) if model . selected_hero == '' else UI . text ( 'selected' ) + '：' + str ( Pool . find ( model . selected_hero ) . label ) , 16 , JADE )
	selected_label . position = Vector2 ( left , 638 if compact else 680 )
	var commands : = HBoxContainer . new ( )
	commands . position = Vector2 ( left , 682 if compact else 724 )
	commands . add_theme_constant_override ( 'separation' , 16 )
	page_root . add_child ( commands )
	confirm_hero_button = _button ( commands , UI . text ( 'confirm_hero' ) , _confirm_hero , Vector2 ( 300 , 48 ) )
	confirm_hero_button . theme_type_variation = 'AccentButton'
	confirm_hero_button . disabled = model . selected_hero == ''
	_button ( commands , UI . text ( 'back' ) , _return_lobby , Vector2 ( 150 , 48 ) )"""

new_pages = r"""	var safe : = _safe_rect ( )
	_label ( page_root , '三国杀 · 云庭' , 22 , GOLD ) . position = safe . position + Vector2 ( 4 , 2 )
	var note_lbl : = _label ( page_root , UI . text ( 'test_note' ) , 11 , MUTED )
	note_lbl . position = Vector2 ( safe . position . x + 4 , safe . end . y - 20 )
	note_lbl . visible = next == 'lobby'
	if next == 'lobby' : _build_lobby ( )
	elif next == 'select' : _build_selection ( )
	elif next == 'pool' : _build_pool ( )
	elif next == 'result' : _build_result ( )
	if changed : _animate_entry ( page_root )
func _build_lobby ( ) -> void :
	var safe : = _safe_rect ( )
	var content : = VBoxContainer . new ( )
	var width : = minf ( 1120 , safe . size . x - 8 )
	content . position = Vector2 ( safe . position . x + ( safe . size . x - width ) * 0.5 , safe . position . y + 34 )
	content . size = Vector2 ( width , safe . size . y - 56 )
	content . add_theme_constant_override ( 'separation' , 8 )
	page_root . add_child ( content )
	var header_row : = HBoxContainer . new ( )
	header_row . add_theme_constant_override ( 'separation' , 16 )
	content . add_child ( header_row )
	_label ( header_row , '一席风云，落子天下。' , 28 , VisualTheme . PAPER )
	_label ( header_row , '执掌武将，藏锋于心 · 选择你的战场' , 15 , MUTED )
	var divider : = HSeparator . new ( )
	divider . modulate = Color ( GOLD , 0.45 )
	content . add_child ( divider )
	var row : = HBoxContainer . new ( )
	row . add_theme_constant_override ( 'separation' , 18 )
	content . add_child ( row )
	var card_h : float = clampf ( safe . size . y - 210 , 188 , 232 )
	for seats in [ 5 , 8 ] :
		var entry : = VBoxContainer . new ( )
		entry . add_theme_constant_override ( 'separation' , 4 )
		row . add_child ( entry )
		var title : = UI . text ( 'five' ) if seats == 5 else UI . text ( 'eight' )
		var value : int = seats
		var dimensions : = Vector2 ( ( width - 18 ) * 0.5 , card_h )
		var button : = _button ( entry , title , func ( ) : _begin_mode ( value ) , dimensions )
		button . name = 'Mode%d' % seats
		button . tooltip_text = '%s · 抽取身份，选择武将后入席' % title
		for state in [ 'font_color' , 'font_hover_color' , 'font_pressed_color' , 'font_focus_color' , 'font_hover_pressed_color' ] : button . add_theme_color_override ( state , Color . TRANSPARENT )
		var accent : = GOLD if seats == 5 else JADE
		button . add_theme_stylebox_override ( 'normal' , _hero_surface ( VisualTheme . SURFACE , Color ( accent , 0.65 ) ) )
		var number : = _fixed_label ( button , 'ModeNumber' , '0%d' % seats , Rect2 ( dimensions . x - 114 , 10 , 92 , 76 ) , 56 , Color ( accent , 0.2 ) )
		number . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_fixed_label ( button , 'ModeTag' , '快意交锋' if seats == 5 else '群雄逐鹿' , Rect2 ( 22 , 12 , 200 , 26 ) , 14 , accent )
		_fixed_label ( button , 'ModeTitle' , title , Rect2 ( 22 , 44 , 320 , 40 ) , 26 , INK )
		_fixed_label ( button , 'ModeDescription' , '节奏明快，步步争先' if seats == 5 else '八方博弈，谋定后动' , Rect2 ( 22 , 92 , dimensions . x - 44 , 28 ) , 16 , MUTED )
		_fixed_label ( button , 'ModeAction' , '选择武将   →' , Rect2 ( 22 , card_h - 42 , 240 , 28 ) , 17 , accent )
		_label ( entry , '主公 1 · 忠臣 1 · 反贼 2 · 内奸 1' if seats == 5 else '主公 1 · 忠臣 2 · 反贼 4 · 内奸 1' , 13 , MUTED )
	var links : = HBoxContainer . new ( )
	links . add_theme_constant_override ( 'separation' , 14 )
	content . add_child ( links )
	_button ( links , UI . text ( 'pool' ) , func ( ) : _show_page ( 'pool' ) , Vector2 ( 156 , 44 ) )
	_button ( links , UI . text ( 'continue' ) , _load_game , Vector2 ( 216 , 44 ) )
	_button ( links , UI . text ( 'settings' ) , func ( ) : _open_modal ( 'settings' ) , Vector2 ( 156 , 44 ) )
	_label ( links , '   AI 难度与种子可在「设置」中调整' , 13 , MUTED )
	if model . message != Words . text ( 'prototype.117' ) and model . message != '' :
		_label ( content , model . message , 13 , WARN )
func _begin_mode ( seats : int ) -> void :
	setup_seats = seats
	var difficulty : String = UIModel . NEW_GAME_DIFFICULTIES [ setup_level ]
	if model . prepare ( setup_seed , seats , difficulty ) :
		_preview_identity = str ( model . opening . identity )
		_show_page ( 'select' )
	else :
		model . message = '开局准备失败，请检查开发武将池与牌表。'
		_show_page ( 'lobby' )
func _build_selection ( ) -> void :
	var safe : = _safe_rect ( )
	var width : float = minf ( 1160 , safe . size . x - 8 )
	var left : float = safe . position . x + ( safe . size . x - width ) * 0.5
	var step : = _fixed_label ( page_root , 'SelectionStep' , '01 确认身份   /   02 挑选武将   /   03 入席交锋' , Rect2 ( safe . end . x - 520 , safe . position . y + 4 , 512 , 26 ) , 14 , MUTED )
	step . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var identity_panel : = Panel . new ( )
	identity_panel . position = Vector2 ( left , safe . position . y + 34 )
	identity_panel . size = Vector2 ( width , 76 )
	identity_panel . add_theme_stylebox_override ( 'panel' , _style ( VisualTheme . SURFACE , GOLD , 12 ) )
	page_root . add_child ( identity_panel )
	_label ( identity_panel , UI . text ( 'your_identity' ) , 13 , MUTED ) . position = Vector2 ( 18 , 6 )
	_label ( identity_panel , str ( IDENTITIES . get ( model . opening . identity , '' ) ) , 30 , GOLD ) . position = Vector2 ( 18 , 28 )
	var descriptions : = { 'lord' : '与忠臣同心，击败反贼与内奸。' , 'loyalist' : '守护主公，协助主公阵营获胜。' , 'rebel' : '与反贼同伴协作，击败主公。' , 'spy' : '隐忍周旋，成为最后的胜者。' }
	_label ( identity_panel , str ( descriptions . get ( model . opening . identity , '' ) ) , 17 , INK ) . position = Vector2 ( 156 , 10 )
	_label ( identity_panel , '%s · 你操作 %d 号位（主公 1 号 · 其他身份隐藏）· 请点击下方武将卡选择' % [ UI . text ( 'five' ) if setup_seats == 5 else UI . text ( 'eight' ) , int ( model . opening . seat_number ) ] , 13 , JADE ) . position = Vector2 ( 156 , 42 )
	var row_y : float = identity_panel . position . y + identity_panel . size . y + 10
	var row : = HBoxContainer . new ( )
	row . position = Vector2 ( left , row_y )
	row . add_theme_constant_override ( 'separation' , 12 )
	page_root . add_child ( row )
	var candidate_count : int = maxi ( 1 , model . candidates . size ( ) )
	var card_width : float = ( width - 12 * ( candidate_count - 1 ) ) / candidate_count
	var card_height : float = clampf ( safe . end . y - row_y - 58 , 240 , 310 )
	for hero in model . candidates :
		var id : String = hero . hero_id
		var button : = _hero_tile ( row , hero , Vector2 ( card_width , card_height ) , func ( ) : _select_hero ( id ) )
		hero_buttons [ id ] = button
		if model . selected_hero == id :
			button . add_theme_stylebox_override ( 'normal' , _hero_surface ( VisualTheme . GOLD_SURFACE , GOLD , True ) )
			button . get_node ( 'TestBadge' ) . text = '已选择  ✓'
	var bottom_y : float = row_y + card_height + 8
	var commands : = HBoxContainer . new ( )
	commands . position = Vector2 ( left , bottom_y )
	commands . add_theme_constant_override ( 'separation' , 14 )
	page_root . add_child ( commands )
	confirm_hero_button = _button ( commands , UI . text ( 'confirm_hero' ) , _confirm_hero , Vector2 ( 260 , 44 ) )
	confirm_hero_button . theme_type_variation = 'AccentButton'
	confirm_hero_button . disabled = model . selected_hero == ''
	_button ( commands , UI . text ( 'back' ) , _return_lobby , Vector2 ( 136 , 44 ) )
	selected_label = _label ( page_root , UI . text ( 'select_hint' ) if model . selected_hero == '' else UI . text ( 'selected' ) + '：' + str ( Pool . find ( model . selected_hero ) . label ) , 15 , JADE )
	selected_label . position = Vector2 ( left + 424 , bottom_y + 8 )"""
game_ui_gd = replace_exact(game_ui_gd, old_pages, new_pages, "game_ui.pages")

# 6g. _build_pool for 520p
old_pool = """func _build_pool ( ) -> void :
	_label ( page_root , '武将录' , 32 , GOLD ) . position = Vector2 ( 40 , 100 )
	_label ( page_root , '循世界而入，随篇章识人' , 15 , MUTED ) . position = Vector2 ( 40 , 147 )
	_button ( page_root , UI . text ( 'back' ) , _return_lobby ) . position = Vector2 ( size . x - 190 , 28 )
	var library : = HeroLibrary . new ( )
	library . position = Vector2 ( 40 , 190 )
	library . size = Vector2 ( size . x - 80 , size . y - 260 )
	library . tile_requested . connect ( _hero_tile )
	library . state = library_filters . duplicate ( True )
	library . hero_selected . connect ( _open_hero_detail )
	library . filters_changed . connect ( func ( value : Dictionary ) : library_filters = value )
	page_root . add_child ( library )"""

new_pool = """func _build_pool ( ) -> void :
	var safe : = _safe_rect ( )
	_label ( page_root , '武将录 · 循世界而入，随篇章识人' , 20 , GOLD ) . position = safe . position + Vector2 ( 200 , 4 )
	_button ( page_root , UI . text ( 'back' ) , _return_lobby , Vector2 ( 136 , 38 ) ) . position = Vector2 ( safe . end . x - 140 , safe . position . y + 2 )
	var library : = HeroLibrary . new ( )
	library . position = safe . position + Vector2 ( 4 , 44 )
	library . size = Vector2 ( safe . size . x - 8 , safe . size . y - 48 )
	library . tile_requested . connect ( _hero_tile )
	library . state = library_filters . duplicate ( True )
	library . hero_selected . connect ( _open_hero_detail )
	library . filters_changed . connect ( func ( value : Dictionary ) : library_filters = value )
	page_root . add_child ( library )"""
game_ui_gd = replace_exact(game_ui_gd, old_pool, new_pool, "game_ui._build_pool")

# 6h. Refactored _render_table (Top 5 + Left 1 + Right 1 in 8p; Top 2 + Left 1 + Right 1 in 5p)
old_render_table_part = """	var centers : Array = [ Vector2 ( 0.93 , 0.58 ) , Vector2 ( 0.74 , 0.29 ) , Vector2 ( 0.26 , 0.29 ) , Vector2 ( 0.07 , 0.58 ) ] if seats == 5 else [ Vector2 ( 0.93 , 0.6 ) , Vector2 ( 0.79 , 0.39 ) , Vector2 ( 0.65 , 0.22 ) , Vector2 ( 0.5 , 0.22 ) , Vector2 ( 0.35 , 0.22 ) , Vector2 ( 0.21 , 0.39 ) , Vector2 ( 0.07 , 0.6 ) ]
	if seats == 5 :
		centers [ 1 ] . y = 0.21
		centers [ 2 ] . y = 0.21
	_place_center_regions ( )
	if _public_anchor ( ) != _last_public_anchor : position_recent_cards ( False )
	for player in obs . players :
		var seat : = int ( player . seat_id )
		if seat == 1 :
			_render_seat ( own_root , player , Vector2 . ZERO , own_root . size )
			seat_centers [ seat ] = own_root . position + own_root . size * 0.5
		else :
			var center : Vector2 = centers [ _relative_seat_index ( seat ) - 1 ] * table_root . size
			center . x = clampf ( center . x , dimensions . x * 0.5 + 4 , table_root . size . x - dimensions . x * 0.5 - 4 )
			center . y = maxf ( center . y , dimensions . y * 0.5 + 4 )
			_render_seat ( table_root , player , center - dimensions * 0.5 , dimensions )
			seat_centers [ seat ] = table_root . position + center
	var phase_names : = [ '准备' , '判定' , '摸牌' , '出牌' , '弃牌' , '结束' ]
	var turn : Dictionary = obs . get ( 'turn' , { } )
	var phase : = int ( turn . get ( 'phase' , -1 ) )
	var heading : = '%d 号位 · %s阶段' % [ _seat_number ( int ( turn . get ( 'turn_seat_id' , 0 ) ) ) , phase_names [ phase ] if phase >= 0 and phase < 6 else '准备' ]
	if int ( turn . get ( 'turn_number' , 0 ) ) == 0 : heading = '开局准备'
	if obs . get ( 'victory' , { } ) . get ( 'finished' , False ) :
		var camps : = { 'camp_lord' : '主公阵营获胜' , 'camp_rebel' : '反贼阵营获胜' , 'camp_spy' : '内奸获胜' }
		heading = str ( camps . get ( obs . victory . get ( 'winning_camp' , '' ) , '本局结束' ) )
	phase_title . text = heading
	phase_note . text = '第 %d 轮 · 摸牌堆 %d · 弃牌堆 %d' % [ int ( obs . get ( 'round' , 0 ) ) , int ( obs . get ( 'main_deck_count' , 0 ) ) , int ( obs . get ( 'discard_pile_count' , 0 ) ) ]
	var public_label : = _fixed_label ( table_root , 'PublicAreaLabel' , UI . text ( 'public_area' ) + ' · ' + UI . text ( 'recent' ) , Rect2 ( _public_anchor ( ) - table_root . position - Vector2 ( 0 , 28 ) , Vector2 ( 238 , 24 ) ) , 12 , MUTED )"""

new_render_table_part = """	var centers : Array = [ Vector2 ( 0.91 , 0.72 ) , Vector2 ( 0.67 , 0.21 ) , Vector2 ( 0.33 , 0.21 ) , Vector2 ( 0.09 , 0.72 ) ] if seats == 5 else [ Vector2 ( 0.92 , 0.73 ) , Vector2 ( 0.84 , 0.20 ) , Vector2 ( 0.67 , 0.20 ) , Vector2 ( 0.50 , 0.20 ) , Vector2 ( 0.33 , 0.20 ) , Vector2 ( 0.16 , 0.20 ) , Vector2 ( 0.08 , 0.73 ) ]
	_place_center_regions ( )
	if _public_anchor ( ) != _last_public_anchor : position_recent_cards ( False )
	for player in obs . players :
		var seat : = int ( player . seat_id )
		if seat == 1 :
			_render_seat ( own_root , player , Vector2 . ZERO , own_root . size )
			seat_centers [ seat ] = own_root . position + own_root . size * 0.5
		else :
			var center : Vector2 = centers [ _relative_seat_index ( seat ) - 1 ] * table_root . size
			center . x = clampf ( center . x , dimensions . x * 0.5 + 2.0 , table_root . size . x - dimensions . x * 0.5 - 2.0 )
			center . y = clampf ( center . y , dimensions . y * 0.5 + 2.0 , table_root . size . y - dimensions . y * 0.5 - 2.0 )
			_render_seat ( table_root , player , center - dimensions * 0.5 , dimensions )
			seat_centers [ seat ] = table_root . position + center
	var phase_names : = [ '准备' , '判定' , '摸牌' , '出牌' , '弃牌' , '结束' ]
	var turn : Dictionary = obs . get ( 'turn' , { } )
	var phase : = int ( turn . get ( 'phase' , -1 ) )
	var heading : = '%d号位 · %s阶段' % [ _seat_number ( int ( turn . get ( 'turn_seat_id' , 0 ) ) ) , phase_names [ phase ] if phase >= 0 and phase < 6 else '准备' ]
	if int ( turn . get ( 'turn_number' , 0 ) ) == 0 : heading = '开局准备'
	if obs . get ( 'victory' , { } ) . get ( 'finished' , False ) :
		var camps : = { 'camp_lord' : '主公阵营获胜' , 'camp_rebel' : '反贼阵营获胜' , 'camp_spy' : '内奸获胜' }
		heading = str ( camps . get ( obs . victory . get ( 'winning_camp' , '' ) , '本局结束' ) )
	phase_title . text = heading
	phase_note . text = '第 %d 轮 · 牌堆 %d · 弃牌 %d' % [ int ( obs . get ( 'round' , 0 ) ) , int ( obs . get ( 'main_deck_count' , 0 ) ) , int ( obs . get ( 'discard_pile_count' , 0 ) ) ]
	var public_label : = _fixed_label ( table_root , 'PublicAreaLabel' , UI . text ( 'public_area' ) + ' · ' + UI . text ( 'recent' ) , Rect2 ( _public_anchor ( ) - table_root . position - Vector2 ( 0 , 18 ) , Vector2 ( 182 , 16 ) ) , 11 , MUTED )"""
game_ui_gd = replace_exact(game_ui_gd, old_render_table_part, new_render_table_part, "game_ui._render_table")

# 6i. Refactored _render_seat and _render_public_card_rows for uncluttered mobile seat cards
old_render_seat = r"""	var column : float = 44 if dimensions . x < 160 else 48 if dimensions . x < 200 else 52
	var body_x : float = column + 8
	var body_width : float = dimensions . x - body_x - 8
	var rows : = _public_card_rows ( player )
	var runtime : Dictionary = player . get ( 'hero_runtime' , { } )
	var body_height : float = dimensions . y - 65
	var portrait_height : float = clampf ( body_height - maxf ( 24 , rows . size ( ) * 25 ) - 8 , 0 , 96 )
	if runtime . has ( 'shang_count' ) : portrait_height = maxf ( 76 , portrait_height )
	if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) : portrait_height = maxf ( 26 , portrait_height )
	art . sidebar_width = column
	art . portrait_rect = Rect2 ( body_x , 32 , body_width , portrait_height )
	art . health = int ( player . health )
	art . max_health = int ( player . max_health )
	art . alive = bool ( player . alive )
	art . queue_redraw ( )
	_hero_label ( card , 'SeatLabel' , '%d 号 · %s' % [ _seat_number ( seat ) , '你' if seat == 1 else 'AI' ] , Rect2 ( 12 , 7 , dimensions . x - 68 , 22 ) , 14 , JADE if seat == 1 else INK )
	var count : = _hero_label ( card , 'HandCount' , '%d张' % int ( player . hand_count ) , Rect2 ( dimensions . x - 54 , 7 , 42 , 22 ) , 14 , MUTED )
	count . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var glyph_size : int = 42 if portrait_height >= 64 else 28 if portrait_height >= 40 else 16
	var glyph_rect : Rect2 = art . portrait_rect
	if runtime . has ( 'shang_count' ) : glyph_rect . size . y -= 28
	if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) :
		glyph_rect . size . y = maxf ( 0 , glyph_rect . size . y - 11 )
	if runtime . has ( 'shang_count' ) : glyph_size = 42 if glyph_rect . size . y >= 64 else 28 if glyph_rect . size . y >= 40 else 16
	var glyph : = _fixed_label ( card , 'HeroEmblem' , emblem , glyph_rect , glyph_size , tint . darkened ( 0.28 ) if player . alive else MUTED )
	glyph . visible = portrait_height >= 24
	glyph . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var shang : Label = card . get_node_or_null ( 'ShangMark' )
	if runtime . has ( 'shang_count' ) :
		shang = _fixed_label ( card , 'ShangMark' , '殇 %d' % int ( runtime . shang_count ) , Rect2 ( art . portrait_rect . get_center ( ) . x - 30 , art . portrait_rect . end . y - 28 , 60 , 26 ) , 13 , Color ( 'f4d5a2' ) if player . alive else MUTED )
		var badge_style : = _style ( Color ( '542b31' ) , Color ( 'bd856b' ) , 5 )
		badge_style . content_margin_top = 2
		badge_style . content_margin_bottom = 2
		badge_style . content_margin_left = 4
		badge_style . content_margin_right = 4
		shang . add_theme_stylebox_override ( 'normal' , badge_style )
		shang . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shang . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		shang . tooltip_text = '殇标记：伤害+%d；达到13时阵亡' % int ( runtime . shang_count )
		shang . show ( )
	elif shang != None : shang . hide ( )
	if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) and not card . has_node ( 'ChainOverlay' ) :
		var chains : = ChainOverlay . new ( )
		chains . name = 'ChainOverlay'
		chains . size = dimensions
		card . add_child ( chains )
	if card . has_node ( 'ChainOverlay' ) :
		var chains : Control = card . get_node ( 'ChainOverlay' )
		if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) :
			chains . size = dimensions
			chains . portrait_rect = art . portrait_rect
			chains . queue_redraw ( )
		else :
			card . remove_child ( chains )
			chains . queue_free ( )
	var vertical_name : = ''
	var name_chars : = str ( player . label ) . replace ( '·' , '' ) . replace ( ' ' , '' )
	for index in range ( name_chars . length ( ) ) :
		if index > 0 : vertical_name += '\n'
		vertical_name += name_chars [ index ]
	var name_size : int = 18 if dimensions . y < 230 else 20
	var name_height : float = dimensions . y - 110
	if name_chars . length ( ) > 4 : name_size = mini ( name_size , int ( name_height / name_chars . length ( ) / 1.4 ) )
	var name_label : = _hero_label ( card , 'HeroName' , vertical_name , Rect2 ( 8 , 76 , column - 8 , name_height ) , name_size , INK )
	name_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label . tooltip_text = str ( player . label )
	var identity_colors : = { 'lord' : GOLD , 'loyalist' : JADE , 'rebel' : WARN , 'spy' : VisualTheme . SPECIAL }
	var identity_label : = _hero_label ( card , 'Identity' , str ( IDENTITIES . get ( player . identity_id , '未知' ) ) , Rect2 ( 8 , dimensions . y - 29 , column - 8 , 23 ) , 14 if column < 48 else 16 , identity_colors . get ( str ( player . identity_id ) , MUTED ) )
	identity_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_render_identity_note ( card , player , Rect2 ( 6 , dimensions . y - 30 , column - 4 , 25 ) , identity_colors )
	var health_label : = _hero_label ( card , 'Health' , '%d/%d' % [ player . health , player . max_health ] , Rect2 ( 8 , 33 , column - 8 , 23 ) , 14 if column < 48 else 16 , WARN if int ( player . health ) <= 1 else JADE )
	health_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var extras : Array = [ ]
	for zone in [ 'equipment' , 'judgment' , 'treasure' ] :
		for face in player . get ( zone , [ ] ) : extras . append ( _card_name ( face ) )
	_render_public_card_rows ( card , rows , Rect2 ( body_x , 32 + portrait_height + ( 8 if portrait_height > 0 else 0 ) , body_width , body_height - portrait_height - ( 8 if portrait_height > 0 else 0 ) ) )
	var states : = { 'CHAINED' : '横置' , 'FLIPPED' : '翻面' , 'DYING' : '濒死' , 'JIU_BOOST_READY' : '酒' }
	var flags : Array = [ ]
	for flag in player . flags :
		if states . has ( str ( flag ) ) : flags . append ( states [ str ( flag ) ] )
	var state_text : = '阵亡' if not player . alive else ' · ' . join ( flags ) if not flags . is_empty ( ) else '已选目标' if selected else '当前回合' if active else '无技能测试将'"""

new_render_seat = """	var column : float = 42.0 if dimensions . x < 160 else 46.0
	var body_x : float = column + 5.0
	var body_width : float = dimensions . x - body_x - 4.0
	var rows : = _public_card_rows ( player )
	var runtime : Dictionary = player . get ( 'hero_runtime' , { } )
	var portrait_height : float = maxf ( 36.0 , dimensions . y - 43.0 )
	art . sidebar_width = column
	art . portrait_rect = Rect2 ( body_x , 22 , body_width , portrait_height )
	art . health = int ( player . health )
	art . max_health = int ( player . max_health )
	art . alive = bool ( player . alive )
	art . queue_redraw ( )
	_hero_label ( card , 'SeatLabel' , ( '%d号·你' if seat == 1 else '%d号' ) % _seat_number ( seat ) , Rect2 ( 5 , 3 , column , 18 ) , 11 , JADE if seat == 1 else MUTED )
	var count : = _hero_label ( card , 'HandCount' , '%d张' % int ( player . hand_count ) , Rect2 ( dimensions . x - 38 , 3 , 34 , 18 ) , 11 , MUTED )
	count . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var glyph_size : int = 24 if dimensions . y < 130 else 30
	var glyph_rect : Rect2 = art . portrait_rect
	var glyph : = _fixed_label ( card , 'HeroEmblem' , emblem , glyph_rect , glyph_size , tint . darkened ( 0.28 ) if player . alive else MUTED )
	glyph . visible = rows . is_empty ( ) and portrait_height >= 24
	glyph . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var shang : Label = card . get_node_or_null ( 'ShangMark' )
	if runtime . has ( 'shang_count' ) or runtime . has ( 'energy' ) or runtime . has ( 'qibing_awakened' ) :
		var badge_txt : = '殇 %d' % int ( runtime . get ( 'shang_count' , 0 ) ) if runtime . has ( 'shang_count' ) else ( '仙气 %d/%d' % [ int ( runtime . get ( 'energy' , 0 ) ) , int ( runtime . get ( 'energy_max' , 5 ) ) ] if runtime . has ( 'energy' ) else '忍 %d' % int ( player . get ( 'ren_count' , 0 ) ) )
		var badge_w : float = 64.0 if runtime . has ( 'energy' ) else 46.0
		shang = _fixed_label ( card , 'ShangMark' , badge_txt , Rect2 ( art . portrait_rect . end . x - badge_w - 2.0 , art . portrait_rect . end . y - 20.0 , badge_w , 18.0 ) , 11 , Color ( 'f4d5a2' ) if player . alive else MUTED )
		var badge_bg : = Color ( '26463f' ) if runtime . has ( 'energy' ) else Color ( '542b31' )
		var badge_edge : = JADE if runtime . has ( 'energy' ) else Color ( 'bd856b' )
		var badge_style : = _style ( badge_bg , badge_edge , 4 )
		badge_style . content_margin_top = 1
		badge_style . content_margin_bottom = 1
		badge_style . content_margin_left = 3
		badge_style . content_margin_right = 3
		shang . add_theme_stylebox_override ( 'normal' , badge_style )
		shang . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shang . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		shang . show ( )
	elif shang != None : shang . hide ( )
	if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) and not card . has_node ( 'ChainOverlay' ) :
		var chains : = ChainOverlay . new ( )
		chains . name = 'ChainOverlay'
		chains . size = dimensions
		card . add_child ( chains )
	if card . has_node ( 'ChainOverlay' ) :
		var chains : Control = card . get_node ( 'ChainOverlay' )
		if player . get ( 'flags' , [ ] ) . has ( 'CHAINED' ) :
			chains . size = dimensions
			chains . portrait_rect = art . portrait_rect
			chains . queue_redraw ( )
		else :
			card . remove_child ( chains )
			chains . queue_free ( )
	var clean_name : = str ( player . label ) . replace ( '·' , '' ) . replace ( ' ' , '' )
	var name_label : = _hero_label ( card , 'HeroName' , clean_name , Rect2 ( body_x , 3 , body_width - 32 , 18 ) , 12 if dimensions . x < 160 else 13 , INK )
	name_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label . tooltip_text = str ( player . label )
	var identity_colors : = { 'lord' : GOLD , 'loyalist' : JADE , 'rebel' : WARN , 'spy' : VisualTheme . SPECIAL }
	var identity_label : = _hero_label ( card , 'Identity' , str ( IDENTITIES . get ( player . identity_id , '未知' ) ) , Rect2 ( 5 , dimensions . y - 22 , column - 2 , 18 ) , 11 , identity_colors . get ( str ( player . identity_id ) , MUTED ) )
	identity_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_render_identity_note ( card , player , Rect2 ( 4 , dimensions . y - 23 , column - 1 , 19 ) , identity_colors )
	var health_label : = _hero_label ( card , 'Health' , '%d/%d' % [ player . health , player . max_health ] , Rect2 ( 5 , 26 , column - 2 , 18 ) , 12 , WARN if int ( player . health ) <= 1 else JADE )
	health_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var extras : Array = [ ]
	for zone in [ 'equipment' , 'judgment' , 'treasure' ] :
		for face in player . get ( zone , [ ] ) : extras . append ( _card_name ( face ) )
	_render_public_card_rows ( card , rows , Rect2 ( body_x + 2 , 24 , body_width - 4 , portrait_height - 4 ) )
	var states : = { 'CHAINED' : '横置' , 'FLIPPED' : '翻面' , 'DYING' : '濒死' , 'JIU_BOOST_READY' : '酒' }
	var flags : Array = [ ]
	for flag in player . flags :
		if states . has ( str ( flag ) ) : flags . append ( states [ str ( flag ) ] )
	var state_text : = '阵亡' if not player . alive else ' · ' . join ( flags ) if not flags . is_empty ( ) else '已选目标' if selected else '当前回合' if active else ''"""
game_ui_gd = replace_exact(game_ui_gd, old_render_seat, new_render_seat, "game_ui._render_seat")

old_seat_state_lbl = """	if runtime . has ( 'energy' ) and player . alive :
		state_text = '仙气%d/%d · 仙灵%d' % [ runtime . energy , runtime . energy_max , runtime . xianling_level ]
		if int ( runtime . get ( 'zunya_round' , 0 ) ) == int ( obs . get ( 'round' , 0 ) ) and int ( obs . get ( 'round' , 0 ) ) > 0 : state_text = '尊雅 · 本轮守护'
		elif int ( obs . get ( 'round' , 0 ) ) == 1 : state_text = '清贵光环 · 首轮'
	if _is_collateral_selection ( ) and selected :
		state_text = '① 出杀者' if selected_target == seat else '② 被杀者'
	_fixed_label ( card , 'SeatState' , state_text , Rect2 ( body_x , dimensions . y - 26 , body_width , 20 ) , 11 if dimensions . x < 160 else 12 , WARN if not player . alive or not flags . is_empty ( ) else GOLD if selected or active else MUTED )"""
new_seat_state_lbl = """	if runtime . has ( 'energy' ) and player . alive :
		state_text = '仙气%d/%d · 仙灵%s' % [ runtime . energy , runtime . energy_max , '二' if int ( runtime . xianling_level ) >= 2 else '一' ]
		if int ( runtime . get ( 'zunya_round' , 0 ) ) == int ( obs . get ( 'round' , 0 ) ) and int ( obs . get ( 'round' , 0 ) ) > 0 : state_text += ' · 尊雅'
		elif int ( obs . get ( 'round' , 0 ) ) == 1 : state_text += ' · 首轮'
	if _is_collateral_selection ( ) and selected :
		state_text = '① 出杀者' if selected_target == seat else '② 被杀者'
	_fixed_label ( card , 'SeatState' , state_text , Rect2 ( body_x , dimensions . y - 19 , body_width , 17 ) , 11 , WARN if not player . alive or not flags . is_empty ( ) else GOLD if selected or active else MUTED )"""
game_ui_gd = replace_exact(game_ui_gd, old_seat_state_lbl, new_seat_state_lbl, "game_ui._render_seat.SeatState")

# 6j. Clean up _render_public_card_rows (no "未装备" clutter over emblem, crisp 11pt equipment badges)
old_pub_rows = """		if rows . is_empty ( ) :
			var empty : = _label ( list , '未装备' , 12 , MUTED )
			empty . name = 'Empty'
			empty . mouse_filter = Control . MOUSE_FILTER_PASS
		else :
			for index in range ( rows . size ( ) ) :
				var row : Dictionary = rows [ index ]
				var panel : = PanelContainer . new ( )
				panel . name = 'PublicCard%d' % index
				panel . mouse_filter = Control . MOUSE_FILTER_PASS
				var surface : = _style ( VisualTheme . RECESSED , Color ( row . color , 0.35 ) , 3 )
				surface . content_margin_left = 4
				surface . content_margin_right = 4
				surface . content_margin_top = 1
				surface . content_margin_bottom = 1
				panel . add_theme_stylebox_override ( 'panel' , surface )
				list . add_child ( panel )
				var label : = _label ( panel , row . name , 14 , row . color )"""

new_pub_rows = """		if rows . is_empty ( ) :
			var empty : = _label ( list , '' , 11 , MUTED )
			empty . name = 'Empty'
			empty . mouse_filter = Control . MOUSE_FILTER_PASS
		else :
			for index in range ( rows . size ( ) ) :
				var row : Dictionary = rows [ index ]
				var panel : = PanelContainer . new ( )
				panel . name = 'PublicCard%d' % index
				panel . mouse_filter = Control . MOUSE_FILTER_PASS
				var surface : = _style ( VisualTheme . RECESSED , Color ( row . color , 0.45 ) , 3 )
				surface . content_margin_left = 4
				surface . content_margin_right = 4
				surface . content_margin_top = 0
				surface . content_margin_bottom = 0
				panel . add_theme_stylebox_override ( 'panel' , surface )
				list . add_child ( panel )
				var label : = _label ( panel , row . name , 11 , row . color )"""
game_ui_gd = replace_exact(game_ui_gd, old_pub_rows, new_pub_rows, "game_ui._render_public_card_rows")

# 6k. Refactored _render_skill_strip: Horizontal bar on the right half of the Action Bar band (y = action_y)
old_skill_strip = """func _render_skill_strip ( ) -> void :
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	var key : = str ( [ request . get ( 'actions' , [ ] ) , request . get ( 'candidates_visible' , False ) , obs . get ( 'players' , [ ] ) , obs . get ( 'round' , 0 ) , model . autoplay , size ] )
	var strip : VBoxContainer = own_root . get_node_or_null ( 'SkillStrip' )
	if strip == None :
		strip = VBoxContainer . new ( )
		strip . name = 'SkillStrip'
		own_root . add_child ( strip )
	elif strip . get_meta ( 'visual_key' , '' ) == key : return
	strip . set_meta ( 'visual_key' , key )
	_clear ( strip )
	var xianling_level : = 1
	for player in obs . get ( 'players' , [ ] ) :
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'energy' ) :
			var runtime : Dictionary = player . hero_runtime
			xianling_level = int ( runtime . xianling_level )
			_label ( strip , '仙气 %d/%d · 仙灵%s级' % [ runtime . energy , runtime . energy_max , '二' if xianling_level >= 2 else '一' ] , 13 , JADE )
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'qibing_awakened' ) :
			_label ( strip , '忍 %d · 起兵%s' % [ player . get ( 'ren_count' , 0 ) , '已觉醒' if player . hero_runtime . qibing_awakened else '未觉醒' ] , 13 , JADE )
			_label ( strip , '无限风 %s' % ( '剩余%d回合' % int ( player . hero_runtime . wuxianfeng_remaining ) if int ( player . hero_runtime . wuxianfeng_remaining ) > 0 else '已用' if player . hero_runtime . wuxianfeng_used else '未用' ) , 13 , JADE )
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'shang_count' ) :
			_label ( strip , '殇 %d/13 · 三气归来%s' % [ player . hero_runtime . shang_count , '本轮失效' if int ( player . hero_runtime . sanqi_disabled_round ) == int ( obs . get ( 'round' , 0 ) ) else '可用' ] , 13 , JADE )
	strip . position = Vector2 ( -144 , 44 if size . x < 1320 or size . y < 860 else 6 )
	strip . size . x = 136
	var found : = False
	var vision_added : = False
	if request . get ( 'candidates_visible' , False ) and not model . autoplay :
		for action in request . get ( 'actions' , [ ] ) :
			if action . get ( 'name' , '' ) == 'use_vision_slash' and not vision_added :
				var button : = _button ( strip , '丈八蛇矛' , _begin_vision_slash , Vector2 ( 136 , 38 ) )
				button . name = 'VisionSlash'
				button . tooltip_text = '选择两张手牌，再点击一名合法目标，当杀使用。'
				vision_added = True
				found = True
			if not action . has ( 'skill_id' ) : continue
			var value : Dictionary = action . duplicate ( True )
			var skill_button : = _button ( strip , str ( action . get ( 'skill_label' , action . skill_id ) ) , func ( ) : _choose_action ( value ) , Vector2 ( 136 , 38 ) )
			skill_button . add_theme_font_size_override ( 'font_size' , 14 )
			if action . skill_id == 'xianling' :
				skill_button . custom_minimum_size . y = 48
				if xianling_level < 2 :
					skill_button . tooltip_text = '一级仙灵：视为使用对应锦囊，没有结束阶段追加摸牌。芳华出现四种花色才会升级至二级。'
				elif action . name == 'xianling_1' :
					skill_button . tooltip_text = '二级仙灵：无中生有效果不变，没有结束阶段追加摸牌。'
				else :
					skill_button . tooltip_text = '二级仙灵：本次桃园实际回复的体力，或本次五谷实际获得的牌，都会计入你自己的结束阶段追加摸牌。'
			found = True
	if not found : _label ( strip , UI . text ( 'no_skill' ) , 12 , MUTED )"""

new_skill_strip = r"""func _render_skill_strip ( ) -> void :
	var request : Dictionary = obs . get ( 'pending_request' , { } )
	var key : = str ( [ request . get ( 'actions' , [ ] ) , request . get ( 'candidates_visible' , False ) , obs . get ( 'players' , [ ] ) , obs . get ( 'round' , 0 ) , model . autoplay , size ] )
	var strip : HBoxContainer = own_root . get_node_or_null ( 'SkillStrip' )
	if strip == None :
		strip = HBoxContainer . new ( )
		strip . name = 'SkillStrip'
		strip . alignment = BoxContainer . ALIGNMENT_END
		strip . add_theme_constant_override ( 'separation' , 6 )
		own_root . add_child ( strip )
	elif strip . get_meta ( 'visual_key' , '' ) == key : return
	strip . set_meta ( 'visual_key' , key )
	_clear ( strip )
	var xianling_level : = 1
	var found : = False
	for player in obs . get ( 'players' , [ ] ) :
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'energy' ) :
			var runtime : Dictionary = player . hero_runtime
			xianling_level = int ( runtime . xianling_level )
			_label ( strip , '仙气 %d/%d · 仙灵%s级' % [ runtime . energy , runtime . energy_max , '二' if xianling_level >= 2 else '一' ] , 13 , JADE )
			found = True
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'qibing_awakened' ) :
			_label ( strip , '忍 %d · 起兵%s' % [ player . get ( 'ren_count' , 0 ) , '已觉醒' if player . hero_runtime . qibing_awakened else '未觉醒' ] , 13 , JADE )
			found = True
		if int ( player . seat_id ) == 1 and player . get ( 'hero_runtime' , { } ) . has ( 'shang_count' ) :
			_label ( strip , '殇 %d/13 · 三气%s' % [ player . hero_runtime . shang_count , '失效' if int ( player . hero_runtime . sanqi_disabled_round ) == int ( obs . get ( 'round' , 0 ) ) else '可用' ] , 13 , JADE )
			found = True
	strip . position = Vector2 ( own_root . size . x - 520 , -38 )
	strip . size = Vector2 ( 520 , 34 )
	var vision_added : = False
	if request . get ( 'candidates_visible' , False ) and not model . autoplay :
		for action in request . get ( 'actions' , [ ] ) :
			if action . get ( 'name' , '' ) == 'use_vision_slash' and not vision_added :
				var button : = _button ( strip , '丈八蛇矛' , _begin_vision_slash , Vector2 ( 96 , 34 ) )
				button . name = 'VisionSlash'
				button . tooltip_text = '选择两张手牌，再点击一名合法目标，当杀使用。'
				vision_added = True
				found = True
			if not action . has ( 'skill_id' ) : continue
			var value : Dictionary = action . duplicate ( True )
			var short_lbl : String = str ( action . get ( 'skill_label' , action . skill_id ) ) . split ( '\n' ) [ 0 ]
			var skill_button : = _button ( strip , short_lbl , func ( ) : _choose_action ( value ) , Vector2 ( 112 , 34 ) )
			skill_button . add_theme_font_size_override ( 'font_size' , 12 )
			if action . skill_id == 'xianling' :
				if xianling_level < 2 :
					skill_button . tooltip_text = '一级仙灵：视为使用对应锦囊，没有结束阶段追加摸牌。芳华出现四种花色才会升级至二级。'
				elif action . name == 'xianling_1' :
					skill_button . tooltip_text = '二级仙灵：无中生有效果不变，没有结束阶段追加摸牌。'
				else :
					skill_button . tooltip_text = '二级仙灵：本次桃园实际回复的体力，或本次五谷实际获得的牌，都会计入你自己的结束阶段追加摸牌。'
			found = True
	strip . visible = found"""
game_ui_gd = replace_exact(game_ui_gd, old_skill_strip, new_skill_strip, "game_ui._render_skill_strip")

# 6l. Refactored _render_hand for 148px Bottom Dock (label INSIDE hand_root, 96x116 hand cards)
old_hand = """	_label ( hand_root , '你的手牌 · %d' % obs . get ( 'own_hand' , [ ] ) . size ( ) , 17 , JADE ) . position = Vector2 ( 18 , 9 )
	var hand_hint : = _hand_action_hint ( )
	var hint : = _label ( hand_root , hand_hint , 13 , MUTED )
	hint . name = 'HandHint'
	hint . position = Vector2 ( 170 , 13 )
	hand_scroll = ScrollContainer . new ( )
	hand_scroll . position = Vector2 ( 16 , 43 )
	hand_scroll . size = Vector2 ( hand_root . size . x - 32 , 157 )
	hand_scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	hand_root . add_child ( hand_scroll )
	var row : = HBoxContainer . new ( )
	var narrow : bool = size . x < 1320 and obs . get ( 'own_hand' , [ ] ) . size ( ) >= 6
	row . add_theme_constant_override ( 'separation' , 8 if narrow else 12 )
	hand_scroll . add_child ( row )
	for face in obs . get ( 'own_hand' , [ ] ) :
		var card_id : = int ( face . card_id )
		var selected : bool = selected_card == card_id or draft . get ( 'card_ids' , [ ] ) . has ( card_id )
		var width : float = 104 if narrow else 112
		var button : = _button ( row , _card_text ( card_id ) . replace ( ' ' , '\\n\\n' ) , func ( ) : _card_clicked ( card_id ) , Vector2 ( width , 148 ) )
		button . set_meta ( 'card_id' , card_id )
		for state in [ 'font_color' , 'font_hover_color' , 'font_pressed_color' , 'font_disabled_color' , 'font_focus_color' ] :
			button . add_theme_color_override ( state , Color ( 0 , 0 , 0 , 0 ) )
		button . disabled = not _card_allowed ( card_id )
		_hand_card_styles ( button , button . disabled , selected )
		var ink : = VisualTheme . CARD_RED if int ( face . suit ) in [ 1 , 3 ] else VisualTheme . CARD_INK
		_add_card_ornament ( button , Vector2 ( width , 148 ) , face )
		var suits : = [ '♠' , '♥' , '♣' , '♦' ]
		var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
		_fixed_label ( button , 'SuitRank' , '专属牌' if int ( face . suit ) < 0 else '%s %s' % [ suits [ int ( face . suit ) ] , ranks [ int ( face . rank ) ] ] , Rect2 ( 12 , 9 , width - 24 , 28 ) , 20 , ink )
		var card_name : = _card_name ( face )
		var title : = _fixed_label ( button , 'CardName' , card_name , Rect2 ( 10 , 49 , width - 20 , 60 ) , 26 if card_name . length ( ) <= 2 else 20 if card_name . length ( ) <= 4 else 18 , ink )
		title . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
		title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var note : = _fixed_label ( button , 'CardState' , _hand_card_state ( card_id , button . disabled , selected ) , Rect2 ( 12 , 120 , width - 24 , 20 ) , 13 , VisualTheme . CARD_GREEN if selected else VisualTheme . CARD_MUTED )
		note . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button . tooltip_text = _hand_card_tooltip ( card_id , button . disabled )
		button . set_meta ( 'visual_state' , [ button . disabled , selected , note . text , button . tooltip_text ] )
	hand_scroll . set_deferred ( 'scroll_horizontal' , previous_scroll )
	hand_previous = _button ( hand_root , '‹' , func ( ) : _scroll_hand ( -1 ) , Vector2 ( 32 , 28 ) )
	hand_previous . name = 'HandPrevious'
	hand_previous . position = Vector2 ( hand_root . size . x - 90 , 2 )
	hand_previous . tooltip_text = '向左查看手牌'
	hand_next = _button ( hand_root , '›' , func ( ) : _scroll_hand ( 1 ) , Vector2 ( 32 , 28 ) )
	hand_next . name = 'HandNext'
	hand_next . position = Vector2 ( hand_root . size . x - 48 , 2 )"""

new_hand = """	_label ( hand_root , '手牌 · %d' % obs . get ( 'own_hand' , [ ] ) . size ( ) , 13 , JADE ) . position = Vector2 ( 12 , 3 )
	var hand_hint : = _hand_action_hint ( )
	var hint : = _label ( hand_root , hand_hint , 12 , MUTED )
	hint . name = 'HandHint'
	hint . position = Vector2 ( 88 , 4 )
	hand_scroll = ScrollContainer . new ( )
	hand_scroll . position = Vector2 ( 8 , 24 )
	hand_scroll . size = Vector2 ( hand_root . size . x - 16 , 120 )
	hand_scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
	hand_root . add_child ( hand_scroll )
	var row : = HBoxContainer . new ( )
	row . add_theme_constant_override ( 'separation' , 6 )
	hand_scroll . add_child ( row )
	for face in obs . get ( 'own_hand' , [ ] ) :
		var card_id : = int ( face . card_id )
		var selected : bool = selected_card == card_id or draft . get ( 'card_ids' , [ ] ) . has ( card_id )
		var width : float = 96.0
		var height : float = 114.0
		var button : = _button ( row , _card_text ( card_id ) . replace ( ' ' , '\\n\\n' ) , func ( ) : _card_clicked ( card_id ) , Vector2 ( width , height ) )
		button . set_meta ( 'card_id' , card_id )
		for state in [ 'font_color' , 'font_hover_color' , 'font_pressed_color' , 'font_disabled_color' , 'font_focus_color' ] :
			button . add_theme_color_override ( state , Color ( 0 , 0 , 0 , 0 ) )
		button . disabled = not _card_allowed ( card_id )
		_hand_card_styles ( button , button . disabled , selected )
		var ink : = VisualTheme . CARD_RED if int ( face . suit ) in [ 1 , 3 ] else VisualTheme . CARD_INK
		_add_card_ornament ( button , Vector2 ( width , height ) , face )
		var suits : = [ '♠' , '♥' , '♣' , '♦' ]
		var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
		_fixed_label ( button , 'SuitRank' , '专属牌' if int ( face . suit ) < 0 else '%s %s' % [ suits [ int ( face . suit ) ] , ranks [ int ( face . rank ) ] ] , Rect2 ( 8 , 4 , width - 16 , 20 ) , 14 , ink )
		var card_name : = _card_name ( face )
		var title : = _fixed_label ( button , 'CardName' , card_name , Rect2 ( 6 , 26 , width - 12 , 60 ) , 20 if card_name . length ( ) <= 2 else 16 if card_name . length ( ) <= 4 else 14 , ink )
		title . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
		title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var note : = _fixed_label ( button , 'CardState' , _hand_card_state ( card_id , button . disabled , selected ) , Rect2 ( 6 , 90 , width - 12 , 18 ) , 11 , VisualTheme . CARD_GREEN if selected else VisualTheme . CARD_MUTED )
		note . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button . tooltip_text = _hand_card_tooltip ( card_id , button . disabled )
		button . set_meta ( 'visual_state' , [ button . disabled , selected , note . text , button . tooltip_text ] )
	hand_scroll . set_deferred ( 'scroll_horizontal' , previous_scroll )
	hand_previous = _button ( hand_root , '‹' , func ( ) : _scroll_hand ( -1 ) , Vector2 ( 32 , 20 ) )
	hand_previous . name = 'HandPrevious'
	hand_previous . position = Vector2 ( hand_root . size . x - 74 , 2 )
	hand_previous . tooltip_text = '向左查看手牌'
	hand_next = _button ( hand_root , '›' , func ( ) : _scroll_hand ( 1 ) , Vector2 ( 32 , 20 ) )
	hand_next . name = 'HandNext'
	hand_next . position = Vector2 ( hand_root . size . x - 38 , 2 )"""
game_ui_gd = replace_exact(game_ui_gd, old_hand, new_hand, "game_ui._render_hand")

# 6m. Refactored _render_side & action_root buttons
old_side = """	choices_root = VBoxContainer . new ( )
	choices_root . position = Vector2 ( 12 , 9 )
	var content_width : float = side_root . size . x - 24
	choices_root . size = Vector2 ( content_width , 164 )
	side_root . add_child ( choices_root )
	var waiting : bool = _choices_visible ( ) and not _is_target_pick ( request ) and not _is_baguazhen ( request ) and not _result_holding ( )
	var nullifying : = _is_nullify ( request )
	var choosing_action : bool = request . get ( 'kind_token' , '' ) == 'CHOOSE_ACTION'
	side_root . visible = waiting and not nullifying and not choosing_action and request . get ( 'context' , { } ) . get ( 'private_faces' , [ ] ) . is_empty ( ) and not request . get ( 'context' , { } ) . has ( 'private_view' )
	choice_scroll = None
	if side_root . visible :
		var hint : = _label ( choices_root , _request_hint ( request ) , 13 , JADE )
		hint . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
		hint . custom_minimum_size . x = content_width
		choice_scroll = ScrollContainer . new ( )
		choice_scroll . custom_minimum_size = Vector2 ( content_width , 108 )"""

new_side = """	choices_root = VBoxContainer . new ( )
	choices_root . position = Vector2 ( 10 , 6 )
	var content_width : float = side_root . size . x - 20
	choices_root . size = Vector2 ( content_width , 120 )
	choices_root . add_theme_constant_override ( 'separation' , 4 )
	side_root . add_child ( choices_root )
	var waiting : bool = _choices_visible ( ) and not _is_target_pick ( request ) and not _is_baguazhen ( request ) and not _result_holding ( )
	var nullifying : = _is_nullify ( request )
	var choosing_action : bool = request . get ( 'kind_token' , '' ) == 'CHOOSE_ACTION'
	side_root . visible = waiting and not nullifying and not choosing_action and request . get ( 'context' , { } ) . get ( 'private_faces' , [ ] ) . is_empty ( ) and not request . get ( 'context' , { } ) . has ( 'private_view' )
	choice_scroll = None
	if side_root . visible :
		var hint : = _label ( choices_root , _request_hint ( request ) , 12 , JADE )
		hint . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
		hint . custom_minimum_size . x = content_width
		choice_scroll = ScrollContainer . new ( )
		choice_scroll . custom_minimum_size = Vector2 ( content_width , 86 )"""
game_ui_gd = replace_exact(game_ui_gd, old_side, new_side, "game_ui._render_side")

old_act_btns = """	var compact : bool = size . x < 1320 or size . y < 860
	confirm . custom_minimum_size . x = 130 if compact else 170
	pass_button . custom_minimum_size . x = 140 if compact else 190
	cancel . custom_minimum_size . x = 110 if compact else 130
	var recast : Button = action_root . get_node_or_null ( 'Recast' )
	var recast_action : = _selected_recast_action ( )
	if recast == None :
		recast = _button ( action_root , '重铸' , func ( ) :
			var action : = _selected_recast_action ( )
			if not action . is_empty ( ) : _choose_action ( action ) , Vector2 ( 96 , 44 ) )"""

new_act_btns = """	confirm . custom_minimum_size = Vector2 ( 108 , 34 )
	pass_button . custom_minimum_size = Vector2 ( 114 , 34 )
	cancel . custom_minimum_size = Vector2 ( 80 , 34 )
	var recast : Button = action_root . get_node_or_null ( 'Recast' )
	var recast_action : = _selected_recast_action ( )
	if recast == None :
		recast = _button ( action_root , '重铸' , func ( ) :
			var action : = _selected_recast_action ( )
			if not action . is_empty ( ) : _choose_action ( action ) , Vector2 ( 80 , 34 ) )"""
game_ui_gd = replace_exact(game_ui_gd, old_act_btns, new_act_btns, "game_ui.action_buttons")

# 6n. Refactored _show_play, _public_anchor, _place_center_regions, and position_recent_cards
old_play_and_anchor = """	var panel : = Panel . new ( )
	panel . size = Vector2 ( 106 , 158 )
	panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
	panel . add_theme_stylebox_override ( 'panel' , _style ( VisualTheme . CARD , GOLD , 8 ) )
	recent_root . add_child ( panel )
	var face : Dictionary = play . face
	if audible and int ( play . get ( 'seat' , -1 ) ) == 1 and not play . get ( 'reveal' , False ) and not play . get ( 'discarded' , False ) :
		_play_sound ( BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , face ) ) )
	_add_card_ornament ( panel , panel . size , face )
	var suits : = [ '♠' , '♥' , '♣' , '♦' ]
	var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
	var ink : = VisualTheme . CARD_RED if int ( face . suit ) in [ 1 , 3 ] else VisualTheme . CARD_INK
	var caption : = '视为牌' if face . get ( 'virtual' , False ) else '专属牌' if int ( face . suit ) < 0 else '%s %s' % [ suits [ int ( face . suit ) ] , ranks [ int ( face . rank ) ] ]
	_label ( panel , caption , 18 , ink ) . position = Vector2 ( 12 , 10 )
	var title : = _label ( panel , _card_name ( face ) , 18 , ink )
	title . position = Vector2 ( 12 , 50 )
	title . size . x = 82
	title . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	var divider : = ColorRect . new ( )
	divider . name = 'UsageDivider'
	divider . position = Vector2 ( 8 , 98 )
	divider . size = Vector2 ( 90 , 1 )
	divider . color = Color ( VisualTheme . CARD_INK , 0.18 )
	divider . mouse_filter = Control . MOUSE_FILTER_IGNORE
	panel . add_child ( divider )
	var usage : = _label ( panel , '' , 11 , VisualTheme . CARD_MUTED )
	usage . name = 'UsageLabel'
	usage . position = Vector2 ( 8 , 104 )
	usage . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
	usage . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	usage . vertical_alignment = VERTICAL_ALIGNMENT_TOP
	usage . size = Vector2 ( 90 , 48 )
	var description : = _played_caption ( play )
	usage . text = description . replace ( ' 对 ' , '\\n对 ' ) . replace ( ' 使用' , '\\n使用' )
	if mobile_layout :
		usage . add_theme_font_size_override ( 'font_size' , 14 )
		usage . text = usage . text . replace ( '对 ' , '对' )
		usage . autowrap_mode = TextServer . AUTOWRAP_OFF
		usage . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
		usage . max_lines_visible = 2
		usage . clip_text = True
	usage . mouse_filter = Control . MOUSE_FILTER_PASS
	usage . tooltip_text = description
	var origin : Vector2 = hand_root . position + Vector2 ( hand_root . size . x * 0.5 , 70 ) if int ( play . seat ) == 1 else seat_centers . get ( int ( play . seat ) , hand_root . position )
	panel . position = origin - panel . size * 0.5
	recent_cards . append ( { 'node' : panel , 'face' : face , 'seq' : play . seq , 'seat' : play . seat , 'reveal' : play . get ( 'reveal' , False ) , 'discarded' : play . get ( 'discarded' , False ) } )
	position_recent_cards ( True )
	var target_points : Array = [ ]
	for seat in play . get ( 'targets' , [ ] ) :
		if seat_centers . has ( int ( seat ) ) : target_points . append ( seat_centers [ int ( seat ) ] )
	var landing : = _public_anchor ( ) + Vector2 ( ( recent_cards . size ( ) - 1 ) * 60 , 0 ) + panel . size * 0.5
	battle_effects . play_card ( BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , { } ) ) , origin , landing , target_points , play . get ( 'reveal' , False ) )
	display_hold = model . delay_ms / 1000.0
func _add_card_ornament ( parent : Control , dimensions : Vector2 , face : Dictionary ) -> void :
	var ornament : = CardOrnament . new ( )
	ornament . name = 'CardOrnament'
	ornament . size = dimensions
	ornament . style = BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , { } ) )
	parent . add_child ( ornament )
func _public_anchor ( ) -> Vector2 :
	if obs . get ( 'players' , [ ] ) . size ( ) == 5 :
		var dimensions : = _seat_dimensions ( )
		var top_bottom : float = table_root . position . y + maxf ( table_root . size . y * 0.21 , dimensions . y * 0.5 + 4 ) + dimensions . y * 0.5
		var y : float = maxf ( size . y - 516 , top_bottom + 34 )
		var x : float = ( size . x - 226 ) * 0.5
		if _choices_visible ( ) and obs . get ( 'pending_request' , { } ) . get ( 'kind_token' , '' ) != 'CHOOSE_ACTION' and obs . get ( 'nullify_window' , { } ) . is_empty ( ) and not _is_nullify ( obs . get ( 'pending_request' , { } ) ) : x = ( size . x - side_root . size . x - 24 - 226 ) * 0.5 + side_root . size . x + 24
		elif not _selected_recast_action ( ) . is_empty ( ) and ( size . x < 1320 or size . y < 860 ) : x = maxf ( x , 546 )
		return Vector2 ( x , y )
	var dimensions : = _seat_dimensions ( )
	var top_bottom : float = table_root . position . y + maxf ( table_root . size . y * 0.22 , dimensions . y * 0.5 + 4 ) + dimensions . y * 0.5
	var right_seat_left : float = table_root . position . x + table_root . size . x * 0.79 - dimensions . x * 0.5
	var x : float = minf ( size . x * 0.59 - 88 , right_seat_left - 226 - 8 )
	return Vector2 ( x , maxf ( size . y - 476 , top_bottom + 34 ) )
func _choices_visible ( ) -> bool :
	return obs . get ( 'pending_request' , { } ) . get ( 'candidates_visible' , False ) and not model . autoplay and not obs . get ( 'victory' , { } ) . get ( 'finished' , False )
func _place_center_regions ( ) -> void :
	if obs . get ( 'players' , [ ] ) . size ( ) == 5 :
		side_root . position = _public_anchor ( ) - Vector2 ( side_root . size . x + 24 , 22 )
	else : side_root . position = Vector2 ( minf ( size . x * 0.3 , _public_anchor ( ) . x - side_root . size . x - 12 ) , size . y - 498 )
func position_recent_cards ( animated : bool ) -> void :
	if motion != None and motion . is_running ( ) : motion . kill ( )
	if animated :
		motion = create_tween ( )
		motion . set_parallel ( True ) . set_trans ( Tween . TRANS_CUBIC ) . set_ease ( Tween . EASE_OUT )
	var anchor : = _public_anchor ( )
	_last_public_anchor = anchor
	for index in range ( recent_cards . size ( ) ) :
		var card : Control = recent_cards [ index ] . node
		var exposed_width : = 44.0 if index < recent_cards . size ( ) - 1 else 90.0
		card . get_node ( 'UsageLabel' ) . size . x = exposed_width
		card . get_node ( 'UsageDivider' ) . size . x = exposed_width
		var target : = anchor + Vector2 ( index * 60 , ( recent_cards . size ( ) - index - 1 ) * 6 )"""

new_play_and_anchor = """	var panel : = Panel . new ( )
	panel . size = Vector2 ( 86 , 114 )
	panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
	panel . add_theme_stylebox_override ( 'panel' , _style ( VisualTheme . CARD , GOLD , 6 ) )
	recent_root . add_child ( panel )
	var face : Dictionary = play . face
	if audible and int ( play . get ( 'seat' , -1 ) ) == 1 and not play . get ( 'reveal' , False ) and not play . get ( 'discarded' , False ) :
		_play_sound ( BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , face ) ) )
	_add_card_ornament ( panel , panel . size , face )
	var suits : = [ '♠' , '♥' , '♣' , '♦' ]
	var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
	var ink : = VisualTheme . CARD_RED if int ( face . suit ) in [ 1 , 3 ] else VisualTheme . CARD_INK
	var caption : = '视为牌' if face . get ( 'virtual' , False ) else '专属牌' if int ( face . suit ) < 0 else '%s %s' % [ suits [ int ( face . suit ) ] , ranks [ int ( face . rank ) ] ]
	_label ( panel , caption , 13 , ink ) . position = Vector2 ( 6 , 4 )
	var title : = _label ( panel , _card_name ( face ) , 15 , ink )
	title . position = Vector2 ( 6 , 28 )
	title . size = Vector2 ( 74 , 42 )
	title . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	var divider : = ColorRect . new ( )
	divider . name = 'UsageDivider'
	divider . position = Vector2 ( 6 , 72 )
	divider . size = Vector2 ( 74 , 1 )
	divider . color = Color ( VisualTheme . CARD_INK , 0.18 )
	divider . mouse_filter = Control . MOUSE_FILTER_IGNORE
	panel . add_child ( divider )
	var usage : = _label ( panel , '' , 11 , VisualTheme . CARD_MUTED )
	usage . name = 'UsageLabel'
	usage . position = Vector2 ( 6 , 75 )
	usage . autowrap_mode = TextServer . AUTOWRAP_OFF
	usage . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	usage . vertical_alignment = VERTICAL_ALIGNMENT_TOP
	usage . size = Vector2 ( 74 , 34 )
	var description : = _played_caption ( play )
	usage . text = description . replace ( ' 对 ' , '\\n对' ) . replace ( ' 使用' , '\\n使用' )
	usage . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
	usage . max_lines_visible = 2
	usage . clip_text = True
	usage . mouse_filter = Control . MOUSE_FILTER_PASS
	usage . tooltip_text = description
	var origin : Vector2 = hand_root . position + Vector2 ( hand_root . size . x * 0.5 , 60 ) if int ( play . seat ) == 1 else seat_centers . get ( int ( play . seat ) , hand_root . position )
	panel . position = origin - panel . size * 0.5
	recent_cards . append ( { 'node' : panel , 'face' : face , 'seq' : play . seq , 'seat' : play . seat , 'reveal' : play . get ( 'reveal' , False ) , 'discarded' : play . get ( 'discarded' , False ) } )
	position_recent_cards ( True )
	var target_points : Array = [ ]
	for seat in play . get ( 'targets' , [ ] ) :
		if seat_centers . has ( int ( seat ) ) : target_points . append ( seat_centers [ int ( seat ) ] )
	var landing : = _public_anchor ( ) + Vector2 ( ( recent_cards . size ( ) - 1 ) * 48 , 0 ) + panel . size * 0.5
	battle_effects . play_card ( BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , { } ) ) , origin , landing , target_points , play . get ( 'reveal' , False ) )
	display_hold = model . delay_ms / 1000.0
func _add_card_ornament ( parent : Control , dimensions : Vector2 , face : Dictionary ) -> void :
	var ornament : = CardOrnament . new ( )
	ornament . name = 'CardOrnament'
	ornament . size = dimensions
	ornament . style = BattleEffects . style_for ( card_rules . get ( str ( face . get ( 'definition_id' , '' ) ) , { } ) )
	parent . add_child ( ornament )
func _public_anchor ( ) -> Vector2 :
	var dimensions : = _seat_dimensions ( )
	var arena_top : float = table_root . position . y + dimensions . y + 8.0
	var arena_h : float = maxf ( 120.0 , table_root . size . y - dimensions . y - 8.0 )
	var y : float = arena_top + maxf ( 18.0 , ( arena_h - 114.0 ) * 0.5 + 6.0 )
	var x : float = ( size . x - 182.0 ) * 0.5
	if _choices_visible ( ) and obs . get ( 'pending_request' , { } ) . get ( 'kind_token' , '' ) != 'CHOOSE_ACTION' and obs . get ( 'nullify_window' , { } ) . is_empty ( ) and not _is_nullify ( obs . get ( 'pending_request' , { } ) ) :
		var total_w : float = side_root . size . x + 14.0 + 182.0
		x = ( size . x - total_w ) * 0.5 + side_root . size . x + 14.0
	return Vector2 ( x , y )
func _choices_visible ( ) -> bool :
	return obs . get ( 'pending_request' , { } ) . get ( 'candidates_visible' , False ) and not model . autoplay and not obs . get ( 'victory' , { } ) . get ( 'finished' , False )
func _place_center_regions ( ) -> void :
	var anchor : = _public_anchor ( )
	var min_x : float = table_root . position . x + _seat_dimensions ( ) . x + 10.0
	side_root . position = Vector2 ( maxf ( min_x , anchor . x - side_root . size . x - 14.0 ) , maxf ( table_root . position . y + _seat_dimensions ( ) . y + 6.0 , anchor . y - 10.0 ) )
func position_recent_cards ( animated : bool ) -> void :
	if motion != None and motion . is_running ( ) : motion . kill ( )
	if animated :
		motion = create_tween ( )
		motion . set_parallel ( True ) . set_trans ( Tween . TRANS_CUBIC ) . set_ease ( Tween . EASE_OUT )
	var anchor : = _public_anchor ( )
	_last_public_anchor = anchor
	for index in range ( recent_cards . size ( ) ) :
		var card : Control = recent_cards [ index ] . node
		var exposed_width : = 40.0 if index < recent_cards . size ( ) - 1 else 74.0
		card . get_node ( 'UsageLabel' ) . size . x = exposed_width
		card . get_node ( 'UsageDivider' ) . size . x = exposed_width
		var target : = anchor + Vector2 ( index * 48 , ( recent_cards . size ( ) - index - 1 ) * 4 )"""
game_ui_gd = replace_exact(game_ui_gd, old_play_and_anchor, new_play_and_anchor, "game_ui._show_play/_public_anchor")

# 6o. Compact floating battle windows (judgment, nullify, fairy, longgong, harvest, target_pick) that stay above action_root (y <= 320)!
old_clamp_win = """func _clamp_window_position ( panel : Panel , pos : Vector2 ) -> Vector2 :
	return pos . clamp ( Vector2 ( 12 , 12 ) , ( size - panel . size - Vector2 ( 12 , 12 ) ) . max ( Vector2 ( 12 , 12 ) ) )"""
new_clamp_win = """func _clamp_window_position ( panel : Panel , pos : Vector2 ) -> Vector2 :
	var safe : = _safe_rect ( )
	return pos . clamp ( safe . position + Vector2 ( 4 , 4 ) , ( safe . end - panel . size - Vector2 ( 4 , 4 ) ) . max ( safe . position + Vector2 ( 4 , 4 ) ) )"""
game_ui_gd = replace_exact(game_ui_gd, old_clamp_win, new_clamp_win, "game_ui._clamp_window_position")

old_nullify_fold = """	judgment_panel . size . y = 206 if _nullify_collapsed else 330
	_layout_window_drag ( judgment_panel , 'nullify' , True )
	var intent : Label = judgment_panel . get_node ( 'UseEffect' )
	intent . position . y = 116 if _nullify_collapsed else 248
	intent . add_theme_font_size_override ( 'font_size' , 14 )
	var responses : Control = judgment_panel . get_node_or_null ( 'Responses' )
	if responses != None : responses . position . y = 158 if _nullify_collapsed else 278"""

new_nullify_fold = """	judgment_panel . size . y = 164 if _nullify_collapsed else 272
	_layout_window_drag ( judgment_panel , 'nullify' , True )
	var intent : Label = judgment_panel . get_node ( 'UseEffect' )
	intent . position . y = 94 if _nullify_collapsed else 208
	intent . add_theme_font_size_override ( 'font_size' , 13 )
	var responses : Control = judgment_panel . get_node_or_null ( 'Responses' )
	if responses != None : responses . position . y = 122 if _nullify_collapsed else 232"""
game_ui_gd = replace_exact(game_ui_gd, old_nullify_fold, new_nullify_fold, "game_ui._layout_nullify_fold")

old_judgment_card = """	card . position = pos
	card . size = Vector2 ( 112 , 156 )
	card . show ( )
	var suit : = int ( face . get ( 'suit' , -1 ) )
	var rank : = int ( face . get ( 'rank' , -1 ) )
	var ink : = VisualTheme . CARD_RED if suit in [ 1 , 3 ] else VisualTheme . CARD_INK
	var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
	var mark : String = ( [ '♠' , '♥' , '♣' , '♦' ] [ suit ] if suit in range ( 4 ) else '无花色' ) + ' ' + ( ranks [ rank ] if rank in range ( 1 , 14 ) else '无点数' )
	_fixed_label ( card , 'SuitRank' , mark , Rect2 ( 10 , 8 , 92 , 26 ) , 18 , ink )
	var title : = _fixed_label ( card , 'CardName' , _card_name ( face ) , Rect2 ( 8 , 44 , 96 , 66 ) , 22 , ink )
	title . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
	title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if owner > 0 :
		var owner_label : = _fixed_label ( card , 'Owner' , _settlement_player ( owner ) , Rect2 ( 6 , 109 , 100 , 16 ) , 11 , ink )
		owner_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		owner_label . show ( )
	elif card . has_node ( 'Owner' ) : card . get_node ( 'Owner' ) . hide ( )
	_fixed_label ( card , 'Caption' , caption , Rect2 ( 8 , 126 , 96 , 20 ) , 13 , VisualTheme . CARD_MUTED ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER"""

new_judgment_card = """	card . position = pos
	card . size = Vector2 ( 102 , 134 )
	card . show ( )
	var suit : = int ( face . get ( 'suit' , -1 ) )
	var rank : = int ( face . get ( 'rank' , -1 ) )
	var ink : = VisualTheme . CARD_RED if suit in [ 1 , 3 ] else VisualTheme . CARD_INK
	var ranks : = [ '' , 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
	var mark : String = ( [ '♠' , '♥' , '♣' , '♦' ] [ suit ] if suit in range ( 4 ) else '无花色' ) + ' ' + ( ranks [ rank ] if rank in range ( 1 , 14 ) else '无点数' )
	_fixed_label ( card , 'SuitRank' , mark , Rect2 ( 8 , 5 , 86 , 22 ) , 15 , ink )
	var title : = _fixed_label ( card , 'CardName' , _card_name ( face ) , Rect2 ( 6 , 32 , 90 , 56 ) , 19 , ink )
	title . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
	title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if owner > 0 :
		var owner_label : = _fixed_label ( card , 'Owner' , _settlement_player ( owner ) , Rect2 ( 4 , 90 , 94 , 16 ) , 11 , ink )
		owner_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		owner_label . show ( )
	elif card . has_node ( 'Owner' ) : card . get_node ( 'Owner' ) . hide ( )
	_fixed_label ( card , 'Caption' , caption , Rect2 ( 6 , 108 , 90 , 18 ) , 12 , VisualTheme . CARD_MUTED ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER"""
game_ui_gd = replace_exact(game_ui_gd, old_judgment_card, new_judgment_card, "game_ui._judgment_card")

old_nullify_hist = """	_fixed_label ( judgment_panel , 'HistoryTitle' , '无懈结算记录 · %d 张' % window . get ( 'history' , [ ] ) . size ( ) , Rect2 ( 18 , 154 , width - 36 , 18 ) , 13 , GOLD )
	var scroll : ScrollContainer = judgment_panel . get_node_or_null ( 'NullifyHistory' )
	if scroll == None :
		scroll = ScrollContainer . new ( )
		scroll . name = 'NullifyHistory'
		scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
		judgment_panel . add_child ( scroll )
		var content : = VBoxContainer . new ( )
		content . name = 'Entries'
		content . size_flags_horizontal = Control . SIZE_EXPAND_FILL
		scroll . add_child ( content )
	scroll . position = Vector2 ( 18 , 174 )
	scroll . size = Vector2 ( width - 36 , 44 )"""

new_nullify_hist = """	_fixed_label ( judgment_panel , 'HistoryTitle' , '无懈结算记录 · %d 张' % window . get ( 'history' , [ ] ) . size ( ) , Rect2 ( 18 , 128 , width - 36 , 16 ) , 12 , GOLD )
	var scroll : ScrollContainer = judgment_panel . get_node_or_null ( 'NullifyHistory' )
	if scroll == None :
		scroll = ScrollContainer . new ( )
		scroll . name = 'NullifyHistory'
		scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
		judgment_panel . add_child ( scroll )
		var content : = VBoxContainer . new ( )
		content . name = 'Entries'
		content . size_flags_horizontal = Control . SIZE_EXPAND_FILL
		scroll . add_child ( content )
	scroll . position = Vector2 ( 18 , 146 )
	scroll . size = Vector2 ( width - 36 , 38 )"""
game_ui_gd = replace_exact(game_ui_gd, old_nullify_hist, new_nullify_hist, "game_ui._render_nullify_history")

old_judgment_body = """	judgment_panel . size = Vector2 ( minf ( 640 if not window . is_empty ( ) else 560 , size . x - 48 ) , 330 if not window . is_empty ( ) else 318 )
	judgment_panel . position = Vector2 ( ( size . x - judgment_panel . size . x ) * 0.5 , maxf ( 116 , size . y - ( 630 if not window . is_empty ( ) else 628 ) ) )
	if window . is_empty ( ) and state . is_empty ( ) :
		judgment_panel . size = Vector2 ( minf ( 820 , size . x - 48 ) , 48 )
		judgment_panel . position = Vector2 ( ( size . x - judgment_panel . size . x ) * 0.5 , 112 )
		_fixed_label ( judgment_panel , 'SuspendedNotice' , suspended , Rect2 ( 12 , 8 , judgment_panel . size . x - 24 , 32 ) , 13 , GOLD )
		return
	var width : = judgment_panel . size . x
	var title : = '判定结果'
	var note : = _judgment_note ( state )
	var intent : = ''
	if not window . is_empty ( ) :
		var counter : = int ( window . depth ) > 0
		title = '无懈响应 · %s' % _card_name ( window . trick_face )
		note = '%s询问 · 本次只影响当前目标。' % ( '反无懈' if counter else '无懈' )
		_fixed_label ( judgment_panel , 'EffectContext' , _nullify_context ( window ) , Rect2 ( 18 , 66 , width - 36 , 44 ) , 14 , JADE )
		var condition : = _judgment_condition ( window . trick_face )
		_fixed_label ( judgment_panel , 'Condition' , condition if condition != '' else '无懈只抵消原锦囊对当前目标的效果。' , Rect2 ( 18 , 110 , width - 36 , 20 ) , 12 , MUTED )
		var against : = '%s 的无懈可击' % _settlement_player ( int ( window . source_seat_id ) ) if counter else '%s 的 %s' % [ _settlement_player ( int ( window . trick_source_seat_id ) ) , _card_name ( window . trick_face ) ]
		_fixed_label ( judgment_panel , 'RespondingTo' , '正在响应：' + against if not settled else '本目标的无懈窗口已结束。' , Rect2 ( 18 , 132 , width - 36 , 20 ) , 13 , GOLD )
		_render_nullify_history ( window , settled , history_scroll )
		var expected : = '后续无人再出无懈：原锦囊%s。' % ( '生效，继续判定' if window . expected_effective and window . delayed else '生效' if window . expected_effective else '失效' )
		intent = '你的无懈若生效：%s原锦囊效果。' % ( '恢复' if window . use_effective else '抵消' )
		if settled :
			title = '无懈结算 · ' + ( '锦囊已失效' if window . trick_nullified else '锦囊未被抵消' )
			expected = '结算结果：原锦囊%s。' % ( '失效' if window . trick_nullified else '未被抵消，继续判定' if window . delayed else '未被抵消，继续结算' )
			intent = '本目标无懈链已结算；其他目标继续各自询问。'
			var next_window : Dictionary = obs . get ( 'nullify_window' , { } )
			if not next_window . is_empty ( ) and int ( next_window . root_scope_id ) != int ( window . root_scope_id ) :
				intent = '接下来：%s → %s，继续无懈询问。' % [ _card_name ( next_window . trick_face ) , _settlement_player ( int ( next_window . target_seat_id ) ) ]
		elif window . get ( 'resolving' , False ) :
			expected = '响应已提交，原锦囊效果等待后续结算。'
			intent = '正在结算已提交的响应，随后继续询问。'
		elif not _choices_visible ( ) :
			intent = '等待 %s 决定是否%s。' % [ _settlement_player ( int ( window . responding_seat_id ) ) , '让原锦囊生效' if window . use_effective else '让原锦囊失效' ]
		_fixed_label ( judgment_panel , 'ExpectedEffect' , expected , Rect2 ( 18 , 224 , width - 36 , 20 ) , 13 , JADE )
		_fixed_label ( judgment_panel , 'UseEffect' , intent , Rect2 ( 18 , 248 , width - 36 , 24 ) , 14 , GOLD )
		if suspended != '' : judgment_panel . get_node ( 'Condition' ) . text = suspended
	else :
		var bagua : bool = state . get ( 'reason' , '' ) == 'baguazhen'
		title = '%d号 · %s' % [ _seat_number ( int ( state . get ( 'seat' , 1 ) ) ) , '八卦阵判定' if bagua else '判定结果' ]
		var trick : Dictionary = state . get ( 'trick_face' , { } )
		_judgment_card ( judgment_panel , trick , Vector2 ( width * 0.5 - ( 56 if state . get ( 'confirming' , False ) else 132 ) , 76 ) , '判定防具' if bagua else '判定锦囊' )
		_judgment_card ( judgment_panel , state . get ( 'face' , { } ) , Vector2 ( width * 0.5 + ( 20 if not trick . is_empty ( ) else -56 ) , 76 ) , '判定牌' )
		_fixed_label ( judgment_panel , 'Condition' , _judgment_condition ( trick , str ( state . get ( 'reason' , '' ) ) ) , Rect2 ( 16 , 238 , width - 32 , 24 ) , 12 , MUTED ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if suspended != '' : _fixed_label ( judgment_panel , 'SuspendedNotice' , suspended , Rect2 ( 16 , 275 , width - 32 , 22 ) , 12 , GOLD )
		elif judgment_panel . has_node ( 'SuspendedNotice' ) : judgment_panel . get_node ( 'SuspendedNotice' ) . hide ( )
	_fixed_label ( judgment_panel , 'Title' , title , Rect2 ( 18 , 12 , width - 36 , 28 ) , 21 , GOLD ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fixed_label ( judgment_panel , 'Prompt' , note , Rect2 ( 16 , 45 , width - 32 , 25 ) , 14 , JADE ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if window . is_empty ( ) :
		_layout_window_drag ( judgment_panel , 'baguazhen' if state . get ( 'reason' , '' ) == 'baguazhen' else 'judgment' )
		if state . get ( 'choosing' , False ) : _place_judgment_choices ( )
	var row : HBoxContainer = judgment_panel . get_node_or_null ( 'Responses' )
	if state . get ( 'confirming' , False ) and _choices_visible ( ) and _is_baguazhen ( request ) :
		if row == None :
			row = HBoxContainer . new ( )
			row . name = 'Responses'
			row . position = Vector2 ( 24 , 272 )
			row . add_theme_constant_override ( 'separation' , 12 )
			judgment_panel . add_child ( row )
		row . set_meta ( 'request_id' , str ( request . get ( 'request_id' , '' ) ) )
		if not row . has_node ( 'BaguaYes' ) :
			var yes : = _button ( row , '发动八卦阵' , func ( ) : _baguazhen_reply ( str ( row . get_meta ( 'request_id' , '' ) ) , True ) , Vector2 ( 244 , 34 ) )
			yes . name = 'BaguaYes'
			var no : = _button ( row , '不发动 · 自行出闪' , func ( ) : _baguazhen_reply ( str ( row . get_meta ( 'request_id' , '' ) ) , False ) , Vector2 ( 244 , 34 ) )
			no . name = 'BaguaNo'
		return
	if window . is_empty ( ) or settled or not _choices_visible ( ) or not _is_nullify ( request ) :
		if row != None :
			row . set_meta ( 'request_id' , '' )
			judgment_panel . remove_child ( row )
			row . queue_free ( )
		if not window . is_empty ( ) : _layout_nullify_fold ( window )
		return
	if row == None :
		row = HBoxContainer . new ( )
		row . name = 'Responses'
		row . position = Vector2 ( 24 , 278 )"""

new_judgment_body = """	judgment_panel . size = Vector2 ( minf ( 580 if not window . is_empty ( ) else 520 , size . x - 48 ) , 272 if not window . is_empty ( ) else 268 )
	judgment_panel . position = Vector2 ( ( size . x - judgment_panel . size . x ) * 0.5 , 46 )
	if window . is_empty ( ) and state . is_empty ( ) :
		judgment_panel . size = Vector2 ( minf ( 760 , size . x - 48 ) , 42 )
		judgment_panel . position = Vector2 ( ( size . x - judgment_panel . size . x ) * 0.5 , 46 )
		_fixed_label ( judgment_panel , 'SuspendedNotice' , suspended , Rect2 ( 12 , 6 , judgment_panel . size . x - 24 , 30 ) , 12 , GOLD )
		return
	var width : = judgment_panel . size . x
	var title : = '判定结果'
	var note : = _judgment_note ( state )
	var intent : = ''
	if not window . is_empty ( ) :
		var counter : = int ( window . depth ) > 0
		title = '无懈响应 · %s' % _card_name ( window . trick_face )
		note = '%s询问 · 本次只影响当前目标。' % ( '反无懈' if counter else '无懈' )
		_fixed_label ( judgment_panel , 'EffectContext' , _nullify_context ( window ) , Rect2 ( 18 , 54 , width - 36 , 36 ) , 13 , JADE )
		var condition : = _judgment_condition ( window . trick_face )
		_fixed_label ( judgment_panel , 'Condition' , condition if condition != '' else '无懈只抵消原锦囊对当前目标的效果。' , Rect2 ( 18 , 92 , width - 36 , 18 ) , 12 , MUTED )
		var against : = '%s 的无懈可击' % _settlement_player ( int ( window . source_seat_id ) ) if counter else '%s 的 %s' % [ _settlement_player ( int ( window . trick_source_seat_id ) ) , _card_name ( window . trick_face ) ]
		_fixed_label ( judgment_panel , 'RespondingTo' , '正在响应：' + against if not settled else '本目标的无懈窗口已结束。' , Rect2 ( 18 , 110 , width - 36 , 18 ) , 12 , GOLD )
		_render_nullify_history ( window , settled , history_scroll )
		var expected : = '后续无人再出无懈：原锦囊%s。' % ( '生效，继续判定' if window . expected_effective and window . delayed else '生效' if window . expected_effective else '失效' )
		intent = '你的无懈若生效：%s原锦囊效果。' % ( '恢复' if window . use_effective else '抵消' )
		if settled :
			title = '无懈结算 · ' + ( '锦囊已失效' if window . trick_nullified else '锦囊未被抵消' )
			expected = '结算结果：原锦囊%s。' % ( '失效' if window . trick_nullified else '未被抵消，继续判定' if window . delayed else '未被抵消，继续结算' )
			intent = '本目标无懈链已结算；其他目标继续各自询问。'
			var next_window : Dictionary = obs . get ( 'nullify_window' , { } )
			if not next_window . is_empty ( ) and int ( next_window . root_scope_id ) != int ( window . root_scope_id ) :
				intent = '接下来：%s → %s，继续无懈询问。' % [ _card_name ( next_window . trick_face ) , _settlement_player ( int ( next_window . target_seat_id ) ) ]
		elif window . get ( 'resolving' , False ) :
			expected = '响应已提交，原锦囊效果等待后续结算。'
			intent = '正在结算已提交的响应，随后继续询问。'
		elif not _choices_visible ( ) :
			intent = '等待 %s 决定是否%s。' % [ _settlement_player ( int ( window . responding_seat_id ) ) , '让原锦囊生效' if window . use_effective else '让原锦囊失效' ]
		_fixed_label ( judgment_panel , 'ExpectedEffect' , expected , Rect2 ( 18 , 188 , width - 36 , 18 ) , 12 , JADE )
		_fixed_label ( judgment_panel , 'UseEffect' , intent , Rect2 ( 18 , 208 , width - 36 , 20 ) , 13 , GOLD )
		if suspended != '' : judgment_panel . get_node ( 'Condition' ) . text = suspended
	else :
		var bagua : bool = state . get ( 'reason' , '' ) == 'baguazhen'
		title = '%d号 · %s' % [ _seat_number ( int ( state . get ( 'seat' , 1 ) ) ) , '八卦阵判定' if bagua else '判定结果' ]
		var trick : Dictionary = state . get ( 'trick_face' , { } )
		_judgment_card ( judgment_panel , trick , Vector2 ( width * 0.5 - ( 51 if state . get ( 'confirming' , False ) else 120 ) , 58 ) , '判定防具' if bagua else '判定锦囊' )
		_judgment_card ( judgment_panel , state . get ( 'face' , { } ) , Vector2 ( width * 0.5 + ( 18 if not trick . is_empty ( ) else -51 ) , 58 ) , '判定牌' )
		_fixed_label ( judgment_panel , 'Condition' , _judgment_condition ( trick , str ( state . get ( 'reason' , '' ) ) ) , Rect2 ( 16 , 196 , width - 32 , 20 ) , 12 , MUTED ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if suspended != '' : _fixed_label ( judgment_panel , 'SuspendedNotice' , suspended , Rect2 ( 16 , 216 , width - 32 , 18 ) , 11 , GOLD )
		elif judgment_panel . has_node ( 'SuspendedNotice' ) : judgment_panel . get_node ( 'SuspendedNotice' ) . hide ( )
	_fixed_label ( judgment_panel , 'Title' , title , Rect2 ( 18 , 8 , width - 36 , 24 ) , 18 , GOLD ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fixed_label ( judgment_panel , 'Prompt' , note , Rect2 ( 16 , 33 , width - 32 , 20 ) , 13 , JADE ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if window . is_empty ( ) :
		_layout_window_drag ( judgment_panel , 'baguazhen' if state . get ( 'reason' , '' ) == 'baguazhen' else 'judgment' )
		if state . get ( 'choosing' , False ) : _place_judgment_choices ( )
	var row : HBoxContainer = judgment_panel . get_node_or_null ( 'Responses' )
	if state . get ( 'confirming' , False ) and _choices_visible ( ) and _is_baguazhen ( request ) :
		if row == None :
			row = HBoxContainer . new ( )
			row . name = 'Responses'
			row . position = Vector2 ( 20 , 228 )
			row . add_theme_constant_override ( 'separation' , 12 )
			judgment_panel . add_child ( row )
		row . set_meta ( 'request_id' , str ( request . get ( 'request_id' , '' ) ) )
		if not row . has_node ( 'BaguaYes' ) :
			var yes : = _button ( row , '发动八卦阵' , func ( ) : _baguazhen_reply ( str ( row . get_meta ( 'request_id' , '' ) ) , True ) , Vector2 ( 228 , 32 ) )
			yes . name = 'BaguaYes'
			var no : = _button ( row , '不发动 · 自行出闪' , func ( ) : _baguazhen_reply ( str ( row . get_meta ( 'request_id' , '' ) ) , False ) , Vector2 ( 228 , 32 ) )
			no . name = 'BaguaNo'
		return
	if window . is_empty ( ) or settled or not _choices_visible ( ) or not _is_nullify ( request ) :
		if row != None :
			row . set_meta ( 'request_id' , '' )
			judgment_panel . remove_child ( row )
			row . queue_free ( )
		if not window . is_empty ( ) : _layout_nullify_fold ( window )
		return
	if row == None :
		row = HBoxContainer . new ( )
		row . name = 'Responses'
		row . position = Vector2 ( 20 , 232 )"""
game_ui_gd = replace_exact(game_ui_gd, old_judgment_body, new_judgment_body, "game_ui._render_judgment")

# Also fit nullify Yes/Use/No button widths inside 580px judgment_panel (20 + 264 + 12 + 244 = 540 <= 580)
game_ui_gd = game_ui_gd.replace(
    "Vector2 ( 304 , 32 )",
    "Vector2 ( 268 , 32 )"
).replace(
    "Vector2 ( 272 , 32 )",
    "Vector2 ( 248 , 32 )"
)

# 6p. Compact _render_fairy_choice & _render_longgong_judgments & _render_harvest so they stay above action_root (y <= 318)
old_fairy = """	var reveal : bool = tower_view or request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'fairy_fanghua_reveal'
	fairy_choice_panel . size = Vector2 ( minf ( 760 , size . x - 100 ) , 330 if reveal else 278 )
	fairy_choice_panel . position = Vector2 ( ( size . x - fairy_choice_panel . size . x ) * 0.5 , maxf ( 140 , size . y * 0.38 - 100 ) )
	fairy_choice_panel . add_theme_stylebox_override ( 'panel' , _style ( PANEL , VisualTheme . SPECIAL , 12 ) )
	var title : = '芳华 · 顶五张 · 仅你可见'
	var ren_pick : bool = request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'wuyong_songyoufeng_cards'
	if ren_pick : title = '送友风 · 选择忍 · 仅你可见'
	if tower_view : title = '监天 · %s · 仅你可见' % ( '牌堆顶%d张' % faces_private . size ( ) if request . context . private_view == 'before_turn' else '%d号角色手牌（%d张）' % [ _seat_number ( int ( request . context . target_seat_id ) ) , faces_private . size ( ) ] )
	_fixed_label ( fairy_choice_panel , 'Title' , title , Rect2 ( 18 , 12 , fairy_choice_panel . size . x - 36 , 30 ) , 20 , GOLD )
	var summaries : = [ '没有花色' , '一种花色：获得这五张，再摸五张。' , '两种花色：每种选一张，再随机获得另外两种花色各一张。' , '三种花色：获得这五张，回复1体力与1仙气。' , '四种花色：获得这五张，再摸五张，回复1体力与1仙气，仙灵升至二级。' ]
	var result_text : String = summaries [ clampi ( int ( request . get ( 'context' , { } ) . get ( 'suit_count' , 0 ) ) , 0 , 4 ) ] if reveal else _request_hint ( request )
	if tower_view : result_text = '没有手牌。按确定继续。' if faces_private . is_empty ( ) else '只观看，不改变牌序。可横向滚动查看全部牌，按确定继续。'
	var result_label : = _fixed_label ( fairy_choice_panel , 'Result' , result_text , Rect2 ( 18 , 44 , fairy_choice_panel . size . x - 36 , 44 ) , 15 , JADE )
	result_label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	var row : = HBoxContainer . new ( )
	row . name = 'PrivateCards'
	row . position = Vector2 ( 18 , 94 )
	row . add_theme_constant_override ( 'separation' , 10 )
	fairy_choice_panel . add_child ( row )
	if tower_view or ren_pick :
		fairy_choice_panel . remove_child ( row )
		var scroll : = ScrollContainer . new ( )
		scroll . name = 'PrivateScroll'
		scroll . position = Vector2 ( 18 , 94 )
		scroll . size = Vector2 ( fairy_choice_panel . size . x - 36 , 172 )
		scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
		fairy_choice_panel . add_child ( scroll )
		scroll . add_child ( row )
	var suits : = [ '♠' , '♥' , '♣' , '♦' ]
	for face in faces_private :
		var id : = int ( face . card_id )
		var chosen : bool = draft . get ( 'card_ids' , [ ] ) . has ( id )
		var mark : String = suits [ int ( face . suit ) ] + str ( face . rank ) if int ( face . suit ) in range ( 4 ) else '无花色 · 无点数'
		var caption : String = ( '✓\\n' if chosen else '' ) + _card_name ( face ) + '\\n\\n' + mark
		var button : = _button ( row , caption , func ( ) : _toggle_card ( id ) , Vector2 ( 128 if tower_view or ren_pick else ( fairy_choice_panel . size . x - 76 ) / 5 , 160 ) )
		button . name = 'PrivateCard%d' % id
		button . disabled = reveal or not request . card_candidates . has ( id )
		for state in [ 'normal' , 'hover' , 'pressed' , 'disabled' ] :
			var surface : = _hero_surface ( VisualTheme . SELECTED if chosen else VisualTheme . RECESSED , VisualTheme . JADE if chosen else BORDER , chosen )
			surface . set_border_width_all ( 4 if chosen else 1 )
			button . add_theme_stylebox_override ( state , surface )
		button . add_theme_color_override ( 'font_disabled_color' , INK if reveal else MUTED )
	if reveal :
		var confirm : = _button ( fairy_choice_panel , '确定' , func ( ) : _submit_ui ( { 'option' : '确定' } ) , Vector2 ( 150 , 42 ) )
		confirm . name = 'ConfirmJiantian' if tower_view else 'ConfirmFanghua'
		confirm . position = Vector2 ( ( fairy_choice_panel . size . x - 150 ) * 0.5 , 270 )"""

new_fairy = """	var reveal : bool = tower_view or request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'fairy_fanghua_reveal'
	fairy_choice_panel . size = Vector2 ( minf ( 680 , size . x - 64 ) , 270 if reveal else 232 )
	fairy_choice_panel . position = Vector2 ( ( size . x - fairy_choice_panel . size . x ) * 0.5 , 46 )
	fairy_choice_panel . add_theme_stylebox_override ( 'panel' , _style ( PANEL , VisualTheme . SPECIAL , 12 ) )
	var title : = '芳华 · 顶五张 · 仅你可见'
	var ren_pick : bool = request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'wuyong_songyoufeng_cards'
	if ren_pick : title = '送友风 · 选择忍 · 仅你可见'
	if tower_view : title = '监天 · %s · 仅你可见' % ( '牌堆顶%d张' % faces_private . size ( ) if request . context . private_view == 'before_turn' else '%d号角色手牌（%d张）' % [ _seat_number ( int ( request . context . target_seat_id ) ) , faces_private . size ( ) ] )
	_fixed_label ( fairy_choice_panel , 'Title' , title , Rect2 ( 16 , 8 , fairy_choice_panel . size . x - 32 , 24 ) , 18 , GOLD )
	var summaries : = [ '没有花色' , '一种花色：获得这五张，再摸五张。' , '两种花色：每种选一张，再随机获得另外两种花色各一张。' , '三种花色：获得这五张，回复1体力与1仙气。' , '四种花色：获得这五张，再摸五张，回复1体力与1仙气，仙灵升至二级。' ]
	var result_text : String = summaries [ clampi ( int ( request . get ( 'context' , { } ) . get ( 'suit_count' , 0 ) ) , 0 , 4 ) ] if reveal else _request_hint ( request )
	if tower_view : result_text = '没有手牌。按确定继续。' if faces_private . is_empty ( ) else '只观看，不改变牌序。可横向滚动查看全部牌，按确定继续。'
	var result_label : = _fixed_label ( fairy_choice_panel , 'Result' , result_text , Rect2 ( 16 , 34 , fairy_choice_panel . size . x - 32 , 34 ) , 13 , JADE )
	result_label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	var row : = HBoxContainer . new ( )
	row . name = 'PrivateCards'
	row . position = Vector2 ( 16 , 72 )
	row . add_theme_constant_override ( 'separation' , 8 )
	fairy_choice_panel . add_child ( row )
	if tower_view or ren_pick :
		fairy_choice_panel . remove_child ( row )
		var scroll : = ScrollContainer . new ( )
		scroll . name = 'PrivateScroll'
		scroll . position = Vector2 ( 16 , 72 )
		scroll . size = Vector2 ( fairy_choice_panel . size . x - 32 , 144 )
		scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
		fairy_choice_panel . add_child ( scroll )
		scroll . add_child ( row )
	var suits : = [ '♠' , '♥' , '♣' , '♦' ]
	for face in faces_private :
		var id : = int ( face . card_id )
		var chosen : bool = draft . get ( 'card_ids' , [ ] ) . has ( id )
		var mark : String = suits [ int ( face . suit ) ] + str ( face . rank ) if int ( face . suit ) in range ( 4 ) else '无花色 · 无点数'
		var caption : String = ( '✓\\n' if chosen else '' ) + _card_name ( face ) + '\\n\\n' + mark
		var button : = _button ( row , caption , func ( ) : _toggle_card ( id ) , Vector2 ( 112 if tower_view or ren_pick else ( fairy_choice_panel . size . x - 64 ) / 5 , 136 ) )
		button . name = 'PrivateCard%d' % id
		button . disabled = reveal or not request . card_candidates . has ( id )
		for state in [ 'normal' , 'hover' , 'pressed' , 'disabled' ] :
			var surface : = _hero_surface ( VisualTheme . SELECTED if chosen else VisualTheme . RECESSED , VisualTheme . JADE if chosen else BORDER , chosen )
			surface . set_border_width_all ( 4 if chosen else 1 )
			button . add_theme_stylebox_override ( state , surface )
		button . add_theme_color_override ( 'font_disabled_color' , INK if reveal else MUTED )
	if reveal :
		var confirm : = _button ( fairy_choice_panel , '确定' , func ( ) : _submit_ui ( { 'option' : '确定' } ) , Vector2 ( 140 , 36 ) )
		confirm . name = 'ConfirmJiantian' if tower_view else 'ConfirmFanghua'
		confirm . position = Vector2 ( ( fairy_choice_panel . size . x - 140 ) * 0.5 , 224 )"""
game_ui_gd = replace_exact(game_ui_gd, old_fairy, new_fairy, "game_ui._render_fairy_choice")

old_longgong = """	longgong_judgment_panel . size = Vector2 ( minf ( 600 , size . x - 100 ) , 310 )
	longgong_judgment_panel . position = Vector2 ( ( size . x - longgong_judgment_panel . size . x ) * 0.5 , maxf ( 132 , size . y * 0.38 - 90 ) )
	longgong_judgment_panel . add_theme_stylebox_override ( 'panel' , _style ( PANEL , GOLD , 12 ) )
	_fixed_label ( longgong_judgment_panel , 'Title' , '三气归来 · 三张判定牌' , Rect2 ( 18 , 10 , 560 , 30 ) , 20 , GOLD )
	var summaries : = [ '无判定结果' , '一种花色：本轮三气归来失效。' , '两种花色：回复1点体力，摸2张牌。' , '三种花色：获得其他角色指定花色的全部手牌。' ]
	_fixed_label ( longgong_judgment_panel , 'Result' , summaries [ clampi ( int ( obs . get ( 'longgong_judgment_suit_count' , 0 ) ) , 0 , 3 ) ] , Rect2 ( 18 , 44 , longgong_judgment_panel . size . x - 36 , 30 ) , 15 , JADE )
	var row : = HBoxContainer . new ( )
	row . name = 'Cards'
	row . position = Vector2 ( 18 , 84 )
	row . add_theme_constant_override ( 'separation' , 12 )
	longgong_judgment_panel . add_child ( row )
	for face in faces :
		var suit : = int ( face . get ( 'suit' , -1 ) )
		var rank : = int ( face . get ( 'rank' , -1 ) )
		var mark : String = ( [ '♠' , '♥' , '♣' , '♦' ] [ suit ] if suit in range ( 4 ) else '无花色' ) + ( str ( rank ) if rank > 0 else '（本次判定）' )
		var button : = _button ( row , _card_name ( face ) + '\\n\\n' + mark , func ( ) : pass , Vector2 ( ( longgong_judgment_panel . size . x - 60 ) / 3 , 156 ) )
		button . disabled = True
		button . add_theme_color_override ( 'font_disabled_color' , INK )
	if _choices_visible ( ) and request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'longgong_sanqi_result' :
		var confirm : = _button ( longgong_judgment_panel , '确定' , func ( ) : _submit_ui ( { 'option' : '确定' } ) , Vector2 ( 150 , 42 ) )
		confirm . name = 'ConfirmSanqi'
		confirm . position = Vector2 ( ( longgong_judgment_panel . size . x - 150 ) * 0.5 , 252 )"""

new_longgong = """	longgong_judgment_panel . size = Vector2 ( minf ( 560 , size . x - 64 ) , 264 )
	longgong_judgment_panel . position = Vector2 ( ( size . x - longgong_judgment_panel . size . x ) * 0.5 , 46 )
	longgong_judgment_panel . add_theme_stylebox_override ( 'panel' , _style ( PANEL , GOLD , 12 ) )
	_fixed_label ( longgong_judgment_panel , 'Title' , '三气归来 · 三张判定牌' , Rect2 ( 16 , 8 , 520 , 24 ) , 18 , GOLD )
	var summaries : = [ '无判定结果' , '一种花色：本轮三气归来失效。' , '两种花色：回复1点体力，摸2张牌。' , '三种花色：获得其他角色指定花色的全部手牌。' ]
	_fixed_label ( longgong_judgment_panel , 'Result' , summaries [ clampi ( int ( obs . get ( 'longgong_judgment_suit_count' , 0 ) ) , 0 , 3 ) ] , Rect2 ( 16 , 34 , longgong_judgment_panel . size . x - 32 , 24 ) , 13 , JADE )
	var row : = HBoxContainer . new ( )
	row . name = 'Cards'
	row . position = Vector2 ( 16 , 64 )
	row . add_theme_constant_override ( 'separation' , 10 )
	longgong_judgment_panel . add_child ( row )
	for face in faces :
		var suit : = int ( face . get ( 'suit' , -1 ) )
		var rank : = int ( face . get ( 'rank' , -1 ) )
		var mark : String = ( [ '♠' , '♥' , '♣' , '♦' ] [ suit ] if suit in range ( 4 ) else '无花色' ) + ( str ( rank ) if rank > 0 else '（本次判定）' )
		var button : = _button ( row , _card_name ( face ) + '\\n\\n' + mark , func ( ) : pass , Vector2 ( ( longgong_judgment_panel . size . x - 52 ) / 3 , 142 ) )
		button . disabled = True
		button . add_theme_color_override ( 'font_disabled_color' , INK )
	if _choices_visible ( ) and request . get ( 'context' , { } ) . get ( 'reason' , '' ) == 'longgong_sanqi_result' :
		var confirm : = _button ( longgong_judgment_panel , '确定' , func ( ) : _submit_ui ( { 'option' : '确定' } ) , Vector2 ( 140 , 36 ) )
		confirm . name = 'ConfirmSanqi'
		confirm . position = Vector2 ( ( longgong_judgment_panel . size . x - 140 ) * 0.5 , 216 )"""
game_ui_gd = replace_exact(game_ui_gd, old_longgong, new_longgong, "game_ui._render_longgong_judgments")

# 6q. Modals for 520p canvas
old_modal = """	dialog_box = Panel . new ( )
	dialog_box . size = Vector2 ( 560 , 440 )
	dialog_box . position = ( size - dialog_box . size ) * 0.5
	dialog_box . add_theme_stylebox_override ( 'panel' , _style ( PANEL , GOLD , 14 ) )
	modal_root . add_child ( dialog_box )
	var heading : String = UI . text ( kind ) if kind in [ 'settings' , 'tracker' , 'log' ] else '武将资料'
	_label ( dialog_box , heading , 25 , GOLD ) . position = Vector2 ( 24 , 19 )
	var close_button : = _button ( dialog_box , UI . text ( 'close' ) , _close_modal , Vector2 ( 78 , 34 ) )
	close_button . name = 'Close'
	close_button . position = Vector2 ( 458 , 15 )
	modal_content = VBoxContainer . new ( )
	modal_content . position = Vector2 ( 24 , 74 )
	modal_content . size = Vector2 ( 512 , 340 )
	modal_content . add_theme_constant_override ( 'separation' , 14 )"""

new_modal = """	var safe : = _safe_rect ( )
	dialog_box = Panel . new ( )
	dialog_box . size = Vector2 ( minf ( 640 , safe . size . x - 16 ) , minf ( 468 , safe . size . y - 12 ) )
	dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
	dialog_box . add_theme_stylebox_override ( 'panel' , _style ( PANEL , GOLD , 14 ) )
	modal_root . add_child ( dialog_box )
	var heading : String = UI . text ( kind ) if kind in [ 'settings' , 'tracker' , 'log' ] else '武将资料'
	_label ( dialog_box , heading , 20 , GOLD ) . position = Vector2 ( 20 , 12 )
	var close_button : = _button ( dialog_box , UI . text ( 'close' ) , _close_modal , Vector2 ( 80 , 34 ) )
	close_button . name = 'Close'
	close_button . position = Vector2 ( dialog_box . size . x - 100 , 10 )
	modal_content = VBoxContainer . new ( )
	modal_content . position = Vector2 ( 20 , 52 )
	modal_content . size = dialog_box . size - Vector2 ( 40 , 64 )
	modal_content . add_theme_constant_override ( 'separation' , 8 )"""
game_ui_gd = replace_exact(game_ui_gd, old_modal, new_modal, "game_ui._open_modal")

old_hero_detail_layout = """func _layout_hero_detail ( ) -> void :
	dialog_box . size = Vector2 ( minf ( 860 , size . x - 64 ) , minf ( 720 , size . y - 80 ) )
	dialog_box . position = ( size - dialog_box . size ) * 0.5
	dialog_box . get_node ( 'Close' ) . position = Vector2 ( dialog_box . size . x - 102 , 15 )
	modal_content . size = dialog_box . size - Vector2 ( 48 , 98 )"""

new_hero_detail_layout = """func _layout_hero_detail ( ) -> void :
	var safe : = _safe_rect ( )
	dialog_box . size = Vector2 ( minf ( 820 , safe . size . x - 16 ) , minf ( 484 , safe . size . y - 12 ) )
	dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
	dialog_box . get_node ( 'Close' ) . position = Vector2 ( dialog_box . size . x - 100 , 10 )
	modal_content . size = dialog_box . size - Vector2 ( 40 , 64 )"""
game_ui_gd = replace_exact(game_ui_gd, old_hero_detail_layout, new_hero_detail_layout, "game_ui._layout_hero_detail")

old_tracker_layout = """func _layout_tracker_dialog ( ) -> void :
	dialog_box . size = Vector2 ( minf ( 760 , size . x - 48 ) , minf ( 660 , size . y - 48 ) )
	dialog_box . position = ( size - dialog_box . size ) * 0.5
	dialog_box . get_node ( 'Close' ) . position . x = dialog_box . size . x - 102
	modal_content . size = dialog_box . size - Vector2 ( 48 , 98 )"""

new_tracker_layout = """func _layout_tracker_dialog ( ) -> void :
	var safe : = _safe_rect ( )
	dialog_box . size = Vector2 ( minf ( 760 , safe . size . x - 16 ) , minf ( 484 , safe . size . y - 12 ) )
	dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
	dialog_box . get_node ( 'Close' ) . position . x = dialog_box . size . x - 100
	modal_content . size = dialog_box . size - Vector2 ( 40 , 64 )"""
game_ui_gd = replace_exact(game_ui_gd, old_tracker_layout, new_tracker_layout, "game_ui._layout_tracker_dialog")

old_audio_tab = """	elif modal_tab == 'audio' :
		dialog_box . size . y = 570
		dialog_box . position = ( size - dialog_box . size ) * 0.5
		modal_content . size . y = dialog_box . size . y - 100"""
new_audio_tab = """	elif modal_tab == 'audio' :
		var safe : = _safe_rect ( )
		dialog_box . size . y = minf ( 488 , safe . size . y - 10 )
		dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
		modal_content . size . y = dialog_box . size . y - 64"""
game_ui_gd = replace_exact(game_ui_gd, old_audio_tab, new_audio_tab, "game_ui.audio_tab")

old_bg_tab = """func _background_content ( ) -> void :
	dialog_box . size . y = 620
	dialog_box . position = ( size - dialog_box . size ) * 0.5
	modal_content . size . y = dialog_box . size . y - 100
	modal_content . add_theme_constant_override ( 'separation' , 10 )
	var preview : = Backdrop . new ( )
	preview . name = 'BackgroundPreview'
	preview . custom_minimum_size = Vector2 ( 512 , 120 )"""
new_bg_tab = """func _background_content ( ) -> void :
	var safe : = _safe_rect ( )
	dialog_box . size . y = minf ( 488 , safe . size . y - 10 )
	dialog_box . position = safe . position + ( safe . size - dialog_box . size ) * 0.5
	modal_content . size . y = dialog_box . size . y - 64
	modal_content . add_theme_constant_override ( 'separation' , 6 )
	var preview : = Backdrop . new ( )
	preview . name = 'BackgroundPreview'
	preview . custom_minimum_size = Vector2 ( 512 , 76 )"""
game_ui_gd = replace_exact(game_ui_gd, old_bg_tab, new_bg_tab, "game_ui.bg_tab")

# 7. hero_library.gd
with open('/tmp/decompiled_ui/ui/hero_library.gd', 'r', encoding='utf-8') as f:
    hero_library_gd = f.read()

hero_library_gd = hero_library_gd.replace(
    "Vector2 ( 210 , 270 )",
    "Vector2 ( 188 , 236 )"
).replace(
    "int ( ( size . x - 20 ) / 228 )",
    "int ( ( size . x - 16 ) / 202 )"
)

# 8. match_result.gd
with open('/tmp/decompiled_ui/ui/match_result.gd', 'r', encoding='utf-8') as f:
    match_result_gd = f.read()

old_mr = """const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )"""
new_mr = """const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
const MobileLayout = preload ( 'res://src/presentation/ui/mobile_layout.gd' )"""
match_result_gd = replace_exact(match_result_gd, old_mr, new_mr, "match_result.preload")

old_mr_build = """	var accent : = Visuals . GOLD if won else Visuals . JADE
	var width : = minf ( 1000 , size . x - 80 )
	var left : = ( size . x - width ) * 0.5
	var compact : = size . y < 860
	var banner : = Label . new ( )
	banner . name = 'Outcome'
	banner . text = '胜  利' if won else '惜  败'
	banner . add_theme_font_size_override ( 'font_size' , 62 if compact else 76 )
	banner . add_theme_color_override ( 'font_color' , accent )
	banner . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner . position = Vector2 ( left , 78 )
	banner . size = Vector2 ( width , 100 )
	add_child ( banner )
	var victory : Dictionary = observation . victory
	var camp : = str ( victory . get ( 'winning_camp' , '' ) )
	var caption : = Label . new ( )
	caption . text = '%s获胜   /   %d 人身份局   /   第 %d 轮' % [ CAMPS . get ( camp , camp ) , observation . players . size ( ) , int ( observation . get ( 'round' , 0 ) ) ]
	caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption . add_theme_font_size_override ( 'font_size' , 18 )
	caption . add_theme_color_override ( 'font_color' , Visuals . PAPER )
	caption . position = Vector2 ( left , 178 if compact else 190 )
	caption . size = Vector2 ( width , 30 )
	add_child ( caption )
	var reason : = Label . new ( )
	reason . name = 'Reason'
	reason . text = str ( victory . get ( 'reason_text' , '对局已结束' ) )
	reason . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	reason . add_theme_color_override ( 'font_color' , Visuals . MUTED )
	reason . position = Vector2 ( left + 30 , 217 if compact else 232 )
	reason . size = Vector2 ( width - 60 , 52 )
	add_child ( reason )
	var panel : = PanelContainer . new ( )
	panel . name = 'Standings'
	panel . position = Vector2 ( left , 282 if compact else 300 )
	panel . size = Vector2 ( width , minf ( size . y - panel . position . y - 152 , 74 + observation . players . size ( ) * 50 ) )"""

new_mr_build = """	var safe : = MobileLayout . safe_rect ( size )
	var accent : = Visuals . GOLD if won else Visuals . JADE
	var width : = minf ( 920 , safe . size . x - 16 )
	var left : = safe . position . x + ( safe . size . x - width ) * 0.5
	var top_y : = safe . position . y + 6
	var banner : = Label . new ( )
	banner . name = 'Outcome'
	banner . text = '胜  利' if won else '惜  败'
	banner . add_theme_font_size_override ( 'font_size' , 42 )
	banner . add_theme_color_override ( 'font_color' , accent )
	banner . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner . position = Vector2 ( left , top_y )
	banner . size = Vector2 ( width , 52 )
	add_child ( banner )
	var victory : Dictionary = observation . victory
	var camp : = str ( victory . get ( 'winning_camp' , '' ) )
	var caption : = Label . new ( )
	caption . text = '%s获胜   /   %d 人身份局   /   第 %d 轮' % [ CAMPS . get ( camp , camp ) , observation . players . size ( ) , int ( observation . get ( 'round' , 0 ) ) ]
	caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption . add_theme_font_size_override ( 'font_size' , 17 )
	caption . add_theme_color_override ( 'font_color' , Visuals . PAPER )
	caption . position = Vector2 ( left , top_y + 52 )
	caption . size = Vector2 ( width , 26 )
	add_child ( caption )
	var reason : = Label . new ( )
	reason . name = 'Reason'
	reason . text = str ( victory . get ( 'reason_text' , '对局已结束' ) )
	reason . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
	reason . add_theme_color_override ( 'font_color' , Visuals . MUTED )
	reason . position = Vector2 ( left + 20 , top_y + 78 )
	reason . size = Vector2 ( width - 40 , 30 )
	add_child ( reason )
	var panel : = PanelContainer . new ( )
	panel . name = 'Standings'
	panel . position = Vector2 ( left , top_y + 112 )
	panel . size = Vector2 ( width , minf ( safe . end . y - ( top_y + 112 ) - 64 , 68 + observation . players . size ( ) * 46 ) )"""
match_result_gd = replace_exact(match_result_gd, old_mr_build, new_mr_build, "match_result._build")

match_result_gd = match_result_gd.replace(
    "commands . position = Vector2 ( left , panel . position . y + panel . size . y + 24 )",
    "commands . position = Vector2 ( left , panel . position . y + panel . size . y + 10 )"
).replace(
    "button . custom_minimum_size = Vector2 ( 170 , 48 )",
    "button . custom_minimum_size = Vector2 ( 160 , 42 )"
)

# 9. ui_backdrop.gd: match 44px top bar and 156px bottom dock
with open('/tmp/decompiled_ui/ui/ui_backdrop.gd', 'r', encoding='utf-8') as f:
    backdrop_gd = f.read()

backdrop_gd = backdrop_gd.replace(
    "draw_rect ( Rect2 ( 0 , 0 , size . x , 104 ) , Visuals . RECESSED )\n\tdraw_line ( Vector2 ( 24 , 103 ) , Vector2 ( size . x - 24 , 103 ) , Color ( Visuals . GOLD , 0.4 ) , 1 , True )\n\tvar dock_top : = size . y - 316\n\tdraw_rect ( Rect2 ( 0 , dock_top , size . x , 316 ) , Color ( Visuals . RECESSED , 0.96 ) )",
    "draw_rect ( Rect2 ( 0 , 0 , size . x , 44 ) , Visuals . RECESSED )\n\tdraw_line ( Vector2 ( 16 , 43 ) , Vector2 ( size . x - 16 , 43 ) , Color ( Visuals . GOLD , 0.4 ) , 1 , True )\n\tvar dock_top : = size . y - 156\n\tdraw_rect ( Rect2 ( 0 , dock_top , size . x , 156 ) , Color ( Visuals . RECESSED , 0.96 ) )"
).replace(
    "var center : = Vector2 ( size . x * 0.5 , ( 104 + dock_top ) * 0.5 )",
    "var center : = Vector2 ( size . x * 0.5 , ( 44 + dock_top ) * 0.5 )"
).replace(
    "for y in [ 116.0 , dock_top - 12 ] :",
    "for y in [ 52.0 , dock_top - 8 ] :"
)

targets = [
    ('ui/mobile_layout.gdc', mobile_layout_gd),
    ('ui/visual_theme.gdc', visual_theme_gd),
    ('ui/hero_art.gdc', hero_art_gd),
    ('prototype/prototype_table.gdc', prototype_table_gd),
    ('ui/game_ui.gdc', game_ui_gd),
    ('ui/hero_library.gdc', hero_library_gd),
    ('ui/match_result.gdc', match_result_gd),
    ('ui/ui_backdrop.gdc', backdrop_gd),
]

for rel_gdc, gd_src in targets:
    out_path = os.path.join('/tmp/apk/assets/src/presentation', rel_gdc)
    gdc_bytes = gdc_compiler.compile_gd_to_gdc(gd_src)
    with open(out_path, 'wb') as f:
        f.write(gdc_bytes)
    decomp = gdc_to_source(out_path)
    print(f"Compiled & verified {rel_gdc}: {len(gdc_bytes)} bytes ({len(decomp.splitlines())} lines)")
