extends 'res://src/presentation/prototype/prototype_session.gd'
const Pool = preload ( 'res://src/presentation/ui/hero_pool.gd' )
const Observe = preload ( 'res://src/rules/observation/observation_builder.gd' )
const AudioPalette = preload ( 'res://src/presentation/ui/audio_palette.gd' )
const SnapshotFiles = preload ( 'res://src/rules/records/snapshot_codec.gd' )
const IDENTITY_NOTES := [ '' , 'loyalist' , 'rebel' , 'spy' ]
var identity_notes : Dictionary = { }
var opening : Dictionary = { }
var candidates : Array = [ ]
var selected_hero : String = ''
var speed : int = 3
var effects_enabled : bool = true
var sound_enabled : bool = true
var sound_volume : float = 0.65
var sound_style : String = AudioPalette . DEFAULT
const DELAYS := [ 1800 , 1400 , 1000 , 650 , 350 ]
const SETTINGS_PATH := 'res://.local/UIInteraction/settings.json'
func _init ( ) -> void :
	if OS . has_feature ( 'android' ) : slot = 'user://saves/slot1.json'
	delay_ms = DELAYS [ 2 ]
	if FileAccess . file_exists ( _settings_path ( ) ) :
		var value : Variant = JSON . parse_string ( FileAccess . get_file_as_string ( _settings_path ( ) ) )
		if value is Dictionary :
			set_speed ( int ( value . get ( 'ai_speed' , 3 ) ) , false )
			effects_enabled = bool ( value . get ( 'effects_enabled' , true ) )
			sound_enabled = bool ( value . get ( 'sound_enabled' , true ) )
			sound_volume = clampf ( float ( value . get ( 'sound_volume' , 0.65 ) ) , 0 , 1 )
			sound_style = AudioPalette . resolve ( str ( value . get ( 'sound_style' , AudioPalette . DEFAULT ) ) )
func prepare ( seed_value : int , seats : int , difficulty : String ) -> bool :
	if seats not in [ 5 , 8 ] or difficulty not in NEW_GAME_DIFFICULTIES : return false
	var rows := Pool . shuffled ( seed_value )
	if rows . size ( ) < maxi ( 5 , seats ) : return false
	var probe := Session . new ( )
	if not probe . create_default_test_f2_session ( seed_value , seats , StringName ( 'classic_identity_%d' % seats ) ) :
		probe . close ( )
		return false
	var projection := Observe . build ( probe . kernel , 1 )
	var own : Dictionary = projection . players [ 0 ]
	var lord : Dictionary = { }
	for player in projection . players :
		if player . is_lord : lord = { 'seat_id' : player . seat_id , 'seat_number' : player . seat_number , 'hero' : rows [ int ( player . seat_id ) - 1 ] }
	opening = { 'seed' : seed_value , 'seats' : seats , 'difficulty' : difficulty ,
		'identity' : own . identity_id , 'seat_number' : own . seat_number , 'lord' : lord , 'rows' : rows }
	candidates = rows . slice ( 0 , 5 )
	selected_hero = ''
	probe . close ( )
	return true
func choose_hero ( id : String ) -> bool :
	for hero in candidates :
		if hero . hero_id == id :
			selected_hero = id
			return true
	return false
func confirm_hero ( ) -> bool :
	if opening . is_empty ( ) or selected_hero == '' : return false
	var chosen := Pool . find ( selected_hero )
	if chosen . is_empty ( ) : return false
	var heroes : Array = [ ]
	var others : Array = opening . rows . duplicate ( true )
	for index in range ( others . size ( ) - 1 , -1 , -1 ) :
		if others [ index ] . hero_id == selected_hero : others . remove_at ( index )
	for seat in range ( 1 , int ( opening . seats ) + 1 ) :
		var hero : Dictionary = chosen if seat == 1 else others [ seat - 2 ]
		heroes . append ( { 'seat_id' : seat , 'hero_id' : hero . hero_id , 'label' : hero . label , 'max_health' : hero . max_health , 'faction_id' : hero . get ( 'faction_id' , '' ) , 'gender' : hero . get ( 'gender' , 0 ) } )
	var result := start ( int ( opening . seed ) , int ( opening . seats ) , str ( opening . difficulty ) , heroes )
	if result :
		opening . clear ( )
		candidates . clear ( )
		selected_hero = ''
	return result
func cancel_opening ( ) -> void :
	opening . clear ( )
	candidates . clear ( )
	selected_hero = ''
func start ( seed_value : int , seats : int , difficulty : String = 'normal' , hero_rows : Array = [ ] ) -> bool :
	var result := super . start ( seed_value , seats , difficulty , hero_rows )
	if result : identity_notes . clear ( )
	return result
func set_identity_note ( seat : int , identity : String ) -> bool :
	if runner == null or identity not in IDENTITY_NOTES or seat == 1 : return false
	for player in view ( ) . get ( 'players' , [ ] ) :
		if int ( player . seat_id ) != seat : continue
		if str ( player . identity_id ) != '' : return false
		if identity == '' : identity_notes . erase ( seat )
		else : identity_notes [ seat ] = identity
		return true
	return false
func save ( ) -> Dictionary :
	if runner == null : return { 'ok' : false , 'error' : 'NO_GAME' }
	DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( slot . get_base_dir ( ) ) )
	var data : Dictionary = runner . snapshot ( )
	data [ 'presentation' ] = { 'identity_notes' : identity_notes . duplicate ( ) }
	var result : Dictionary = SnapshotFiles . write_file ( slot , data )
	message = Words . text ( 'prototype.129' ) if result . ok else Words . text ( 'prototype.130' )
	return result
func load_saved ( ) -> Dictionary :
	var result := super . load_saved ( )
	if not result . get ( 'ok' , false ) : return result
	identity_notes . clear ( )
	var saved : Dictionary = SnapshotFiles . read_file ( slot )
	var data : Variant = saved . get ( 'value' , { } )
	if data is Dictionary and data . get ( 'presentation' ) is Dictionary :
		var notes : Variant = data . presentation . get ( 'identity_notes' , { } )
		if notes is Dictionary :
			for seat in notes :
				if str ( seat ) . is_valid_int ( ) and notes [ seat ] is String :
					set_identity_note ( int ( str ( seat ) ) , notes [ seat ] )
	return result
func view ( ) -> Dictionary :
	var observation : Dictionary = super . view ( )
	var victory : Dictionary = observation . get ( 'victory' , { } )
	if victory . get ( 'finished' , false ) :
		var revealed := { }
		for row in victory . get ( 'revealed_identities' , [ ] ) : revealed [ int ( row . seat_id ) ] = row
		for player in observation . get ( 'players' , [ ] ) :
			if revealed . has ( int ( player . seat_id ) ) :
				player . identity_id = revealed [ int ( player . seat_id ) ] . identity_id
				player . camp_id = revealed [ int ( player . seat_id ) ] . camp_id
	return observation
func set_speed ( value : int , persist : bool = true ) -> void :
	speed = clampi ( value , 1 , 5 )
	delay_ms = DELAYS [ speed - 1 ]
	if runner != null : runner . set_presentation_delay ( delay_ms )
	if persist :
		_save_settings ( )
func set_effects_enabled ( value : bool , persist : bool = true ) -> void :
	effects_enabled = value
	if persist : _save_settings ( )
func _settings_path ( ) -> String :
	return 'user://settings/ui.json' if OS . has_feature ( 'android' ) else SETTINGS_PATH
func _save_settings ( ) -> void :
	DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( _settings_path ( ) . get_base_dir ( ) ) )
	var file := FileAccess . open ( _settings_path ( ) , FileAccess . WRITE )
	if file != null : file . store_string ( JSON . stringify ( { 'ai_speed' : speed , 'effects_enabled' : effects_enabled , 'sound_enabled' : sound_enabled , 'sound_volume' : sound_volume , 'sound_style' : sound_style } ) )
func set_sound ( on : bool , gain : float , persist : bool = true ) -> void :
	sound_enabled = on
	sound_volume = clampf ( gain , 0 , 1 )
	if persist : _save_settings ( )
func set_sound_style ( value : String , persist : bool = true ) -> void :
	sound_style = AudioPalette . resolve ( value )
	if persist : _save_settings ( )
