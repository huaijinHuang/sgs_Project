extends RefCounted
var outside_cards : Dictionary = { }
const Modes = preload ( 'res://src/data/mode_repository.gd' )
var cards : Dictionary = { }
var definitions : Array = [ ]
func _init ( ) -> void :
	var outside : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/cards/fairy_outside_cards.json' ) )
	for row in outside . instances :
		outside_cards [ int ( row . instance_id ) ] = { 'card_id' : int ( row . instance_id ) , 'definition_id' : row . definition_id , 'suit' : -1 , 'rank' : -1 }
	var data : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/cards/basic_deck_160.json' ) )
	var suits := [ '黑桃' , '红桃' , '梅花' , '方块' ]
	var ranks := [ 'A' , '2' , '3' , '4' , '5' , '6' , '7' , '8' , '9' , '10' , 'J' , 'Q' , 'K' ]
	for row in data . cards :
		cards [ int ( row . instance_id ) ] = { 'card_id' : int ( row . instance_id ) , 'definition_id' : row . definition_id ,
			'suit' : suits . find ( row . suit ) , 'rank' : ranks . find ( str ( row . rank ) ) + 1 }
	var present := { }
	for face in cards . values ( ) : present [ str ( face . definition_id ) ] = true
	var catalog : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/cards/card_definitions.json' ) )
	for row in catalog . definitions :
		if present . has ( str ( row . definition_id ) ) :
			definitions . append ( { 'definition_id' : str ( row . definition_id ) , 'card_class' : str ( row . card_class ) } )
func counter ( observation : Dictionary ) -> Dictionary :
	var seen := { }
	for key in [ 'discard_pile' , 'own_hand' , 'processing' ] :
		_mark_visible ( seen , observation . get ( key , [ ] ) )
	for id in observation . get ( 'own_hand_card_ids' , [ ] ) : seen [ int ( id ) ] = true
	for player in observation . get ( 'players' , [ ] ) :
		for zone in [ 'equipment' , 'judgment' , 'treasure' ] :
			_mark_visible ( seen , player . get ( zone , [ ] ) )
	for pool in observation . get ( 'harvest_pools' , [ ] ) :
		for id in pool . get ( 'remaining_card_ids' , [ ] ) : seen [ int ( id ) ] = true
	var names := { }
	var classes := { 'basic' : 0 , 'trick' : 0 , 'equipment' : 0 , 'treasure' : 0 }
	var class_by_name := { }
	for definition in definitions :
		names [ definition . definition_id ] = 0
		class_by_name [ definition . definition_id ] = definition . card_class
	var counts := [ 0 , 0 , 0 , 0 ]
	var total := 0
	for id in cards :
		if seen . has ( id ) : continue
		total += 1
		counts [ int ( cards [ id ] . suit ) ] += 1
		var name_id := str ( cards [ id ] . definition_id )
		names [ name_id ] = int ( names . get ( name_id , 0 ) ) + 1
		var class_id := str ( class_by_name [ name_id ] )
		classes [ class_id ] = int ( classes [ class_id ] ) + 1
	return { 'total' : total , 'suits' : counts , 'names' : names , 'classes' : classes ,
		'main_deck' : observation . get ( 'main_deck_count' , 0 ) ,
		'discard' : observation . get ( 'discard_pile_count' , 0 ) }
func _mark_visible ( seen : Dictionary , faces : Array ) -> void :
	for face in faces :
		var id := int ( face . get ( 'card_id' , -1 ) )
		if cards . has ( id ) : seen [ id ] = true
func remaining_identities ( observation : Dictionary ) -> Dictionary :
	var mode : RefCounted = Modes . by_id ( StringName ( str ( observation . get ( 'mode_id' , '' ) ) ) )
	if mode == null : return { }
	var count : int = observation . get ( 'players' , [ ] ) . size ( )
	var result : Dictionary = mode . identity_counts_by_players . get ( count , { } ) . duplicate ( true )
	for player in observation . get ( 'players' , [ ] ) :
		if not player . alive and str ( player . identity_id ) != '' :
			var id := StringName ( str ( player . identity_id ) )
			result [ id ] = maxi ( 0 , int ( result . get ( id , 0 ) ) - 1 )
	return result
func played_face ( payload : Dictionary ) -> Dictionary :
	var id := int ( payload . get ( 'card_id' , -1 ) )
	if cards . has ( id ) : return cards [ id ] . duplicate ( true )
	if outside_cards . has ( id ) : return outside_cards [ id ] . duplicate ( true )
	if id == -1 and str ( payload . get ( 'definition_id' , '' ) ) != '' :
		return { 'card_id' : -1 , 'definition_id' : payload . definition_id , 'suit' : -1 , 'rank' : -1 , 'virtual' : true }
	return { }
