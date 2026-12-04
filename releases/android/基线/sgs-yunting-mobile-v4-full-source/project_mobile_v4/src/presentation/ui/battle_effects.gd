extends Control
const MAX_EFFECTS := 18
const FLIGHT_TIME := 0.24
var enabled : bool = true
var active : Array = [ ]
static func style_for ( definition : Dictionary ) -> String :
	var id := str ( definition . get ( 'definition_id' , '' ) )
	if id in [ 'huosha' , 'huogong' ] : return 'fire'
	if id in [ 'leisha' , 'shandian' ] : return 'thunder'
	if id in [ 'sha' , 'juedou' , 'jiedaosharen' ] : return 'slash'
	if id in [ 'shan' , 'wuxiekeji' ] : return 'ward'
	if id in [ 'tao' , 'taoyuanjieyi' ] : return 'heal'
	if id == 'tiesuolianhuan' : return 'chain'
	if definition . get ( 'card_class' , '' ) == 'equipment' : return 'equip'
	return 'trick'
static func tint_for ( style : String ) -> Color :
	return { 'slash' : Color ( 'e6bc82' ) , 'fire' : Color ( 'ff9956' ) , 'thunder' : Color ( 'a3c9ff' ) ,
		'ward' : Color ( 'a8e3d5' ) , 'heal' : Color ( '97e2b0' ) , 'chain' : Color ( 'b6c8da' ) ,
		'equip' : Color ( 'e2c888' ) , 'trick' : Color ( 'e1c58a' ) } . get ( style , Color ( 'e1c58a' ) )
func _ready ( ) -> void :
	mouse_filter = Control . MOUSE_FILTER_IGNORE
	resized . connect ( clear_effects )
func set_enabled ( value : bool ) -> void :
	enabled = value
	if not enabled : clear_effects ( )
func clear_effects ( ) -> void :
	active . clear ( )
	queue_redraw ( )
func advance ( delta : float ) -> void :
	if active . is_empty ( ) : return
	for effect in active : effect . age += maxf ( 0 , delta )
	active = active . filter ( func ( effect : Dictionary ) : return effect . age < effect . duration )
	queue_redraw ( )
func play_card ( style : String , origin : Vector2 , destination : Vector2 , targets : Array , reveal : bool = false ) -> void :
	if not enabled : return
	_push ( { 'kind' : 'play' , 'style' : style , 'origin' : origin , 'destination' : destination ,
		'targets' : targets . duplicate ( ) , 'reveal' : reveal , 'age' : 0.0 , 'duration' : 0.78 } )
func feedback ( style : String , center : Vector2 , amount : int , recovery : bool ) -> void :
	if not enabled or amount <= 0 : return
	_push ( { 'kind' : 'feedback' , 'style' : style , 'center' : center , 'amount' : amount ,
		'recovery' : recovery , 'age' : 0.0 , 'duration' : 0.92 } )
func _push ( effect : Dictionary ) -> void :
	if active . size ( ) >= MAX_EFFECTS : active . pop_front ( )
	active . append ( effect )
	queue_redraw ( )
func _draw ( ) -> void :
	for effect in active :
		if effect . kind == 'play' : _draw_play ( effect )
		else : _draw_feedback ( effect )
func _draw_play ( effect : Dictionary ) -> void :
	var age : float = effect . age
	var color := tint_for ( effect . style )
	if age < FLIGHT_TIME :
		var progress := 1.0 - pow ( 1.0 - age / FLIGHT_TIME , 3 )
		var head : Vector2 = effect . origin . lerp ( effect . destination , progress )
		var tail : Vector2 = effect . origin . lerp ( effect . destination , maxf ( 0 , progress - 0.38 ) )
		_stroke ( PackedVector2Array ( [ tail , head ] ) , color , sin ( progress * PI ) , 2.0 )
		for index in range ( 6 ) :
			var point : Vector2 = tail . lerp ( head , float ( index ) / 6 )
			draw_circle ( point , 1.2 + index * 0.25 , Color ( color , 0.12 + index * 0.08 ) )
	if age < 0.16 : return
	var t := clampf ( ( age - 0.16 ) / ( effect . duration - 0.16 ) , 0 , 1 )
	var alpha := sin ( t * PI ) * 0.8
	var center : Vector2 = effect . destination
	_draw_ring ( center , 32 + t * 44 , color , alpha * 0.45 )
	_draw_sparks ( center , t , color , alpha * 0.7 , 9 )
	if effect . reveal : return
	if effect . style in [ 'ward' , 'heal' , 'equip' ] :
		_draw_symbol ( effect . style , center , t , color , alpha )
		return
	for target in effect . targets :
		var endpoint : Vector2 = target
		if endpoint . distance_to ( center ) > 30 :
			var tip := center . lerp ( endpoint , minf ( 1 , t * 3 ) )
			_stroke ( PackedVector2Array ( [ center , tip ] ) , color , alpha * 0.24 , 1.0 )
		_draw_symbol ( effect . style , endpoint , t , color , alpha )
	if effect . targets . is_empty ( ) : _draw_symbol ( effect . style , center , t , color , alpha )
func _draw_feedback ( effect : Dictionary ) -> void :
	var t : float = effect . age / effect . duration
	var alpha := minf ( 1 , ( 1 - t ) * 3 )
	var color := tint_for ( effect . style ) if effect . recovery else Color ( 'f09a7c' )
	var center : Vector2 = effect . center
	_draw_ring ( center , 18 + t * 60 , color , alpha * ( 1 - t ) * 0.65 )
	_draw_sparks ( center , t , color , alpha , 12 )
	_draw_symbol ( effect . style , center , t , tint_for ( effect . style ) , alpha )
	var font := get_theme_font ( 'font' )
	var caption := ( '+' if effect . recovery else '−' ) + str ( effect . amount )
	var width := font . get_string_size ( caption , HORIZONTAL_ALIGNMENT_LEFT , -1 , 32 ) . x
	var pos := center + Vector2 ( - width * 0.5 , -38 - t * 42 )
	pos . x = clampf ( pos . x , 8 , maxf ( 8 , size . x - width - 8 ) )
	pos . y = clampf ( pos . y , 36 , size . y - 12 )
	draw_string_outline ( font , pos , caption , HORIZONTAL_ALIGNMENT_LEFT , -1 , 32 , 5 , Color ( 0.03 , 0.08 , 0.09 , alpha ) )
	draw_string ( font , pos , caption , HORIZONTAL_ALIGNMENT_LEFT , -1 , 32 , Color ( color , alpha ) )
func _draw_symbol ( style : String , center : Vector2 , t : float , color : Color , alpha : float ) -> void :
	match style :
		'slash' :
			for cut in range ( 2 ) :
				var points := PackedVector2Array ( )
				for index in range ( 19 ) :
					var f := float ( index ) / 18
					points . append ( center + Vector2 ( -48 + f * 96 , 42 - f * 84 + sin ( f * PI ) * ( 12 + cut * 9 ) ) * ( 0.7 + t * 0.35 ) )
				_stroke ( points , color , alpha * ( 1 - cut * 0.35 ) , 2.5 - cut )
		'fire' :
			for index in range ( 11 ) :
				var phase := float ( index ) / 11
				var angle := phase * TAU
				var point := center + Vector2 ( cos ( angle ) * ( 16 + t * 44 ) , sin ( angle ) * 20 - t * ( 25 + index % 4 * 10 ) )
				var tip := point + Vector2 ( sin ( index * 2.0 + t * 5 ) * 7 , -12 - index % 3 * 3 )
				_stroke ( PackedVector2Array ( [ point + Vector2 ( 0 , 6 ) , point , tip ] ) , color . lerp ( Color ( 'ffe5a0' ) , phase ) , alpha , 2.0 )
		'thunder' :
			for branch in range ( 3 ) :
				var points := PackedVector2Array ( )
				for index in range ( 8 ) :
					var x := sin ( index * 2.1 + branch * 1.8 ) * 15 + branch * 12 - 12
					points . append ( center + Vector2 ( x , -52 + index * 14 ) * ( 0.8 + t * 0.3 ) )
				_stroke ( points , color , alpha * ( 1 - branch * 0.2 ) , 1.8 )
		'heal' :
			_draw_ring ( center , 25 + t * 24 , color , alpha * 0.6 )
			for petal in range ( 6 ) :
				var angle := petal * TAU / 6 - PI * 0.5
				var radial := Vector2 . from_angle ( angle )
				var cross := radial . orthogonal ( )
				var points := PackedVector2Array ( [ center + radial * 9 , center + radial * 22 + cross * 8 ,
					center + radial * ( 36 + t * 10 ) , center + radial * 22 - cross * 8 , center + radial * 9 ] )
				_stroke ( points , color , alpha * 0.7 , 1.2 )
		'ward' :
			_draw_ring ( center , 30 + t * 18 , color , alpha )
			for index in range ( 8 ) :
				var angle := index * TAU / 8 + t * 0.3
				var radial := Vector2 . from_angle ( angle )
				var tangent := radial . orthogonal ( )
				var point := center + radial * ( 39 + t * 18 )
				_stroke ( PackedVector2Array ( [ point - tangent * 5 , point + tangent * 5 ] ) , color , alpha , 2.0 )
		'chain' :
			for index in range ( 5 ) :
				var offset := Vector2 ( ( index - 2 ) * 16 , sin ( index * 0.8 + t * 2 ) * 8 )
				draw_arc ( center + offset , 10 , 0 , TAU , 24 , Color ( color , alpha ) , 2 , true )
		_ :
			_draw_ring ( center , 28 + t * 22 , color , alpha * 0.65 )
			for index in range ( 4 ) :
				var angle := index * PI * 0.5 + PI * 0.25 + t * 0.25
				var point := center + Vector2 . from_angle ( angle ) * ( 36 + t * 16 )
				var radial := Vector2 . from_angle ( angle ) * 6
				var cross := radial . orthogonal ( ) * 0.45
				draw_colored_polygon ( PackedVector2Array ( [ point - radial , point + cross , point + radial , point - cross ] ) , Color ( color , alpha ) )
func _draw_ring ( center : Vector2 , radius : float , color : Color , alpha : float ) -> void :
	draw_arc ( center , radius , 0 , TAU , 64 , Color ( color , alpha ) , 1.2 , true )
func _draw_sparks ( center : Vector2 , t : float , color : Color , alpha : float , count : int ) -> void :
	for index in range ( count ) :
		var direction := Vector2 . from_angle ( index * TAU / count + 0.3 )
		var reach := 18 + t * ( 44 + index % 3 * 13 )
		var point := center + direction * reach + Vector2 ( 0 , t * t * 18 )
		draw_line ( point , point - direction * ( 5 - t * 3 ) , Color ( color , alpha * ( 1 - t ) ) , 1.5 , true )
func _stroke ( points : PackedVector2Array , color : Color , alpha : float , width : float ) -> void :
	draw_polyline ( points , Color ( color , alpha * 0.1 ) , width + 9 , true )
	draw_polyline ( points , Color ( color , alpha * 0.22 ) , width + 4 , true )
	draw_polyline ( points , Color ( color . lightened ( 0.25 ) , alpha ) , width , true )
