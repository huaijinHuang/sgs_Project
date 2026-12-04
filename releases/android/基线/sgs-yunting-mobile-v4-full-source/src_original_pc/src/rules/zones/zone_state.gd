extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
var zone_id : StringName = &''
var kind : int = -1
var owner_seat_id : int = -1
var source_id : StringName = &''
var card_ids : Array [ int ] = [ ]
func setup (
	p_zone_id : StringName ,
	p_kind : int ,
	p_owner_seat_id : int = -1 ,
	p_source_id : StringName = &''
) -> void :
	zone_id = p_zone_id
	kind = p_kind
	owner_seat_id = p_owner_seat_id
	source_id = p_source_id
	card_ids = [ ]
func size ( ) -> int :
	return card_ids . size ( )
func is_empty ( ) -> bool :
	return card_ids . is_empty ( )
func has_card ( card_id : int ) -> bool :
	return card_ids . has ( card_id )
func index_of ( card_id : int ) -> int :
	return card_ids . find ( card_id )
func top_card_id ( ) -> int :
	if card_ids . is_empty ( ) :
		return -1
	return card_ids [ 0 ]
func peek_top ( count : int ) -> Array [ int ] :
	var result : Array [ int ] = [ ]
	var limit : int = mini ( count , card_ids . size ( ) )
	for index in range ( limit ) :
		result . append ( card_ids [ index ] )
	return result
func append_card ( card_id : int ) -> void :
	card_ids . append ( card_id )
func insert_card ( index : int , card_id : int ) -> void :
	card_ids . insert ( index , card_id )
func remove_card ( card_id : int ) -> bool :
	var index : int = card_ids . find ( card_id )
	if index < 0 :
		return false
	card_ids . remove_at ( index )
	return true
func card_ids_copy ( ) -> Array [ int ] :
	var result : Array [ int ] = [ ]
	result . assign ( card_ids )
	return result
func to_dict ( ) -> Dictionary :
	return {
		'zone_id' : String ( zone_id ) ,
		'kind' : kind ,
		'kind_label' : CardEnums . zone_kind_label ( kind ) ,
		'owner_seat_id' : owner_seat_id ,
		'source_id' : String ( source_id ) ,
		'card_ids' : Array ( card_ids ) ,
		'size' : card_ids . size ( ) ,
	}
