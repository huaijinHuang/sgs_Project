extends Node
const Palette = preload ( 'res://src/presentation/ui/audio_palette.gd' )
const Development2 = preload ( 'res://src/presentation/ui/audio_development2.gd' )
const RATE := 22050
const VOICES := 3
const SILENT_CUES := [ 'hover' , 'open' , 'judgment' ]
const UI_CUES := [ 'click' , 'select' ]
const CUES := [ 'click' , 'select' , 'slash' , 'fire' , 'thunder' , 'ward' , 'heal' , 'chain' , 'equip' , 'trick' , 'damage' , 'death' , 'victory' , 'defeat' ]
const UI_GAP_MS := 55.0
const BATTLE_GAP_MS := 1100.0
const REPEAT_GAP_MS := 1800.0
const TARGET_RMS := 0.16
const PEAK_CEILING := 0.8
var enabled : bool = true
var volume : float = 0.65
var players : Array [ AudioStreamPlayer ] = [ ]
var clips : Dictionary = { }
var banks : Dictionary = { }
var style : String = Palette . DEFAULT
var recent : Dictionary = { }
var played_count : int = 0
var presentation_ms : float = 0.0
var last_any : float = -10000
var last_ui : float = -10000
var last_battle : float = -10000
var terminal_until : float = -10000
var preview_active : bool = false
var _preview_serial : int = 0
func _ready ( ) -> void :
	for index in range ( VOICES ) :
		var player := AudioStreamPlayer . new ( )
		add_child ( player )
		players . append ( player )
	set_style ( style )
func set_style ( value : String ) -> void :
	var next := Palette . resolve ( value )
	if next == style and not clips . is_empty ( ) : return
	stop ( )
	style = next
	if not banks . has ( style ) :
		var bank := { }
		if style == Development2 . STYLE_ID :
			bank = Development2 . load_bank ( )
		else :
			for cue in CUES : bank [ cue ] = _synthesize ( cue , style )
		banks [ style ] = bank
	clips = banks [ style ]
func configure ( on : bool , gain : float ) -> void :
	enabled = on
	volume = clampf ( gain , 0 , 1 )
	for player in players :
		player . volume_db = linear_to_db ( maxf ( volume , 0.0001 ) ) + float ( player . get_meta ( 'cue_gain_db' , -1.0 ) )
		if not enabled or volume == 0 : player . stop ( )
func _process ( delta : float ) -> void :
	presentation_ms += maxf ( 0 , delta ) * 1000
func stop ( ) -> void :
	_preview_serial += 1
	preview_active = false
	for player in players : player . stop ( )
	recent . clear ( )
	last_any = -10000
	last_ui = -10000
	last_battle = -10000
	terminal_until = -10000
func _exit_tree ( ) -> void :
	stop ( )
	for player in players : player . stream = null
	clips . clear ( )
	banks . clear ( )
	players . clear ( )
func cancel_preview ( ) -> void :
	if preview_active : stop ( )
func preview ( ) -> void :
	stop ( )
	preview_active = true
	var serial := _preview_serial
	play ( 'click' )
	await get_tree ( ) . create_timer ( 0.9 ) . timeout
	if serial != _preview_serial : return
	play ( 'damage' )
	await get_tree ( ) . create_timer ( 1.2 ) . timeout
	if serial != _preview_serial : return
	play ( 'heal' )
	await get_tree ( ) . create_timer ( 0.65 ) . timeout
	if serial == _preview_serial : preview_active = false
func play ( cue : String ) -> void :
	if not enabled or volume <= 0 or cue in SILENT_CUES or not clips . has ( cue ) : return
	var now := presentation_ms
	var interaction := cue in UI_CUES
	var terminal := cue in [ 'victory' , 'defeat' ]
	if interaction :
		if now - last_ui < UI_GAP_MS : return
	else :
		if now < terminal_until : return
		if now - float ( recent . get ( cue , -10000 ) ) < REPEAT_GAP_MS : return
		if not terminal and now - last_battle < BATTLE_GAP_MS : return
	if terminal :
		for index in range ( 1 , players . size ( ) ) : players [ index ] . stop ( )
		terminal_until = now + clips [ cue ] . get_length ( ) * 1000 + 200
	recent [ cue ] = now
	var voice : AudioStreamPlayer = players [ 0 ] if interaction else null
	if not interaction :
		for index in range ( 1 , players . size ( ) ) :
			if not players [ index ] . playing :
				voice = players [ index ]
				break
	if voice == null : return
	voice . stream = clips [ cue ]
	var cue_gain := cue_gain_db ( cue )
	voice . set_meta ( 'cue_gain_db' , cue_gain )
	voice . volume_db = linear_to_db ( maxf ( volume , 0.0001 ) ) + cue_gain
	voice . play ( )
	last_any = now
	if interaction : last_ui = now
	elif not terminal : last_battle = now
	played_count += 1
static func cue_gain_db ( cue : String ) -> float :
	return -5.0 if cue in UI_CUES else -1.0
static func _synthesize ( cue : String , palette : String = Palette . DEFAULT ) -> AudioStreamWAV :
	if palette == 'wood' : return _synthesize_wood ( 'click' if cue == 'select' else cue )
	var interaction := cue in UI_CUES
	var terminal := cue in [ 'victory' , 'defeat' ]
	var duration := 0.13 if interaction else 1.1 if terminal else 0.32
	if palette == 'paper' : duration = 0.07 if cue == 'click' else 0.11 if interaction else 0.9 if terminal else 0.22
	if palette == 'jade' : duration = 0.14 if interaction else 1.3 if terminal else 0.48
	if palette == 'arcade' : duration = 0.055 if cue == 'click' else 0.085 if interaction else 0.9 if terminal else 0.2
	var frequencies := { 'click' : 440.0 , 'select' : 587.33 , 'slash' : 196.0 , 'fire' : 174.61 , 'thunder' : 146.83 , 'ward' : 440.0 , 'heal' : 523.25 , 'chain' : 293.66 , 'equip' : 392.0 , 'trick' : 349.23 , 'damage' : 164.81 , 'death' : 130.81 , 'victory' : 523.25 , 'defeat' : 220.0 }
	var frequency : float = frequencies . get ( cue , 330.0 )
	var bytes := PackedByteArray ( )
	bytes . resize ( int ( RATE * duration ) * 2 )
	var filtered := 0.0
	var smooth := 0.0
	var smooth_second := 0.0
	for index in range ( bytes . size ( ) / 2 ) :
		var t := float ( index ) / RATE
		var progress := t / duration
		var sample := 0.0
		var noise := sin ( index * 12.9898 + 78.233 ) * 43758.5453
		noise = ( noise - floorf ( noise ) ) * 2 - 1
		if palette == 'paper' :
			filtered += 0.26 * ( noise - filtered )
			if interaction :
				var pitch := 680.0 if cue == 'click' else 900.0
				sample = ( sin ( TAU * pitch * t ) * 0.65 + sin ( TAU * pitch * 1.8 * t ) * 0.12 + filtered * 0.2 ) * exp ( - t * 60 )
			elif terminal :
				for note in range ( 3 ) :
					var age := t - note * 0.15
					if age >= 0 : sample += _pluck ( age , frequency * pow ( 1.25 if cue == 'victory' else 0.82 , note ) , 12 )
			else :
				sample = ( filtered * 0.55 + sin ( TAU * frequency * 1.7 * t ) * 0.24 ) * exp ( - t * 22 )
		elif palette == 'qin' :
			if terminal :
				for note in range ( 3 ) :
					var age := t - note * 0.23
					if age >= 0 : sample += _pluck ( age , frequency * 0.5 * pow ( 1.25 if cue == 'victory' else 0.84 , note ) , 7 )
			else : sample = _pluck ( t , frequency * 0.75 , 32 if interaction else 12 )
		elif palette == 'jade' :
			if terminal :
				for note in range ( 3 ) :
					var age := t - note * 0.21
					if age >= 0 : sample += _bell ( age , frequency * pow ( 1.25 if cue == 'victory' else 0.84 , note ) , 6 )
			else : sample = _bell ( t , frequency * 1.3 , 24 if interaction else 10 )
		elif palette == 'arcade' :
			var pitch := frequency * ( 2 if interaction else 1 )
			if terminal :
				var step := mini ( 3 , int ( t / 0.11 ) )
				pitch *= pow ( 1.25 if cue == 'victory' else 0.8 , step )
			elif not interaction : pitch *= ( 1.7 - progress * 1.3 )
			var pulse := 1.0 if sin ( TAU * pitch * t ) > 0.2 else -1.0
			filtered += 0.16 * ( pulse - filtered )
			sample = filtered * exp ( - t * ( 26 if interaction else 4 if terminal else 13 ) )
		var fade := minf ( t / 0.004 , 1 ) * minf ( ( duration - t ) / 0.018 , 1 )
		smooth += 0.25 * ( sample - smooth )
		smooth_second += 0.25 * ( smooth - smooth_second )
		bytes . encode_s16 ( index * 2 , int ( clampf ( smooth_second * fade * 0.35 , -0.95 , 0.95 ) * 32767 ) )
	_calibrate_level ( bytes )
	var stream := AudioStreamWAV . new ( )
	stream . format = AudioStreamWAV . FORMAT_16_BITS
	stream . mix_rate = RATE
	stream . data = bytes
	return stream
static func _pluck ( t : float , frequency : float , decay : float ) -> float :
	return ( sin ( TAU * frequency * t ) * exp ( - t * decay ) + 0.3 * sin ( TAU * frequency * 2 * t ) * exp ( - t * decay * 1.8 ) + 0.12 * sin ( TAU * frequency * 3 * t ) * exp ( - t * decay * 2.6 ) )
static func _bell ( t : float , frequency : float , decay : float ) -> float :
	return sin ( TAU * frequency * t ) * exp ( - t * decay ) + 0.2 * sin ( TAU * frequency * 2.76 * t ) * exp ( - t * decay * 1.5 ) + 0.05 * sin ( TAU * frequency * 4.09 * t ) * exp ( - t * decay * 3 )
static func _synthesize_wood ( cue : String ) -> AudioStreamWAV :
	var duration := 0.16
	var notes : Array = [ 196.0 ]
	match cue :
		'click' , 'equip' , 'trick' , 'chain' : duration = 0.095
		'slash' , 'fire' , 'thunder' : duration = 0.21
		'damage' : duration = 0.28
		'ward' : duration = 0.36 ; notes = [ 220.0 ]
		'heal' : duration = 0.55 ; notes = [ 196.0 , 293.66 ]
		'victory' : duration = 1.55 ; notes = [ 196.0 , 246.94 , 293.66 ]
		'defeat' : duration = 1.2 ; notes = [ 196.0 , 146.83 ]
		'death' : duration = 0.5 ; notes = [ 98.0 ]
	var bytes := PackedByteArray ( )
	bytes . resize ( int ( RATE * duration ) * 2 )
	var air : float = 0
	for index in range ( bytes . size ( ) / 2 ) :
		var t := float ( index ) / RATE
		var progress := t / duration
		var sample := 0.0
		if cue in [ 'click' , 'equip' , 'trick' , 'chain' ] :
			sample = ( sin ( TAU * 260 * t ) * 0.18 + sin ( TAU * 520 * t ) * 0.05 ) * exp ( - t * 55 )
		elif cue in [ 'slash' , 'fire' , 'thunder' ] :
			var noise := sin ( index * 12.9898 + 78.233 ) * 43758.5453
			noise = ( noise - floorf ( noise ) ) * 2 - 1
			air += 0.06 * ( noise - air )
			var pitch : float = { 'slash' : 150.0 , 'fire' : 100.0 , 'thunder' : 72.0 } [ cue ]
			sample = ( air * 0.28 + sin ( TAU * pitch * t ) * 0.08 ) * sin ( PI * progress ) * exp ( - t * 9 )
		elif cue == 'damage' :
			sample = ( sin ( TAU * ( 115 * t - 38 * t * t ) ) * 0.28 + sin ( TAU * 230 * t ) * 0.12 + sin ( TAU * 345 * t ) * 0.06 ) * exp ( - t * 14 )
		else :
			var spacing := 0.34 if cue in [ 'victory' , 'defeat' ] else 0.16
			for note in range ( notes . size ( ) ) :
				var age := t - note * spacing
				if age < 0 : continue
				var frequency : float = notes [ note ]
				var envelope := ( 1 - exp ( - age * 80 ) ) * exp ( - age * ( 4.5 if cue in [ 'victory' , 'defeat' ] else 9 ) )
				sample += ( sin ( TAU * frequency * age ) + sin ( TAU * frequency * 2 * age ) * 0.1 ) * envelope * 0.17
		var fade := minf ( t / 0.012 , 1 ) * minf ( ( duration - t ) / 0.025 , 1 )
		var pcm := int ( clampf ( sample * fade , -0.5 , 0.5 ) * 32767 )
		bytes . encode_s16 ( index * 2 , pcm )
	_calibrate_level ( bytes )
	var stream := AudioStreamWAV . new ( )
	stream . format = AudioStreamWAV . FORMAT_16_BITS
	stream . mix_rate = RATE
	stream . data = bytes
	return stream
static func _calibrate_level ( data : PackedByteArray ) -> void :
	var energy := 0.0
	var peak := 0.0
	var count := data . size ( ) / 2
	for index in range ( count ) :
		var sample := data . decode_s16 ( index * 2 ) / 32768.0
		energy += sample * sample
		peak = maxf ( peak , absf ( sample ) )
	if peak <= 0 or count == 0 : return
	var gain := minf ( TARGET_RMS / sqrt ( energy / count ) , PEAK_CEILING / peak )
	for index in range ( count ) :
		data . encode_s16 ( index * 2 , int ( clampf ( data . decode_s16 ( index * 2 ) * gain , -32767 , 32767 ) ) )
