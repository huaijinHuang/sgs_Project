extends RefCounted
const ERROR_NONE := &''
const ERROR_EMPTY_REQUEST := &'EMPTY_REQUEST'
const ERROR_DUPLICATE_CARD_ID := &'DUPLICATE_CARD_ID'
const ERROR_UNKNOWN_SOURCE_ZONE := &'UNKNOWN_SOURCE_ZONE'
const ERROR_UNKNOWN_TARGET_ZONE := &'UNKNOWN_TARGET_ZONE'
const ERROR_SAME_ZONE := &'SAME_ZONE'
const ERROR_UNKNOWN_CARD := &'UNKNOWN_CARD'
const ERROR_CARD_NOT_IN_SOURCE := &'CARD_NOT_IN_SOURCE'
const ERROR_TYPE_NOT_ALLOWED := &'TYPE_NOT_ALLOWED'
const ERROR_EQUIPMENT_SLOT_CONFLICT := &'EQUIPMENT_SLOT_CONFLICT'
const ERROR_CAPACITY_FULL := &'CAPACITY_FULL'
const ERROR_INVALID_ARGUMENT := &'INVALID_ARGUMENT'
var ok : bool = false
var error_code : StringName = ERROR_NONE
var message : String = ''
var moved_card_ids : Array [ int ] = [ ]
var displaced_card_ids : Array [ int ] = [ ]
var source_zone_id : StringName = &''
var target_zone_id : StringName = &''
var revision_before : int = 0
var revision_after : int = 0
func fail ( p_error_code : StringName , p_message : String , p_revision : int ) -> void :
	ok = false
	error_code = p_error_code
	message = p_message
	revision_before = p_revision
	revision_after = p_revision
func setup_zones ( p_source_zone_id : StringName , p_target_zone_id : StringName ) -> void :
	source_zone_id = p_source_zone_id
	target_zone_id = p_target_zone_id
func succeed ( p_revision_before : int , p_revision_after : int ) -> void :
	ok = true
	error_code = ERROR_NONE
	message = ''
	revision_before = p_revision_before
	revision_after = p_revision_after
func to_dict ( ) -> Dictionary :
	return {
		'ok' : ok ,
		'error_code' : String ( error_code ) ,
		'message' : message ,
		'moved_card_ids' : Array ( moved_card_ids ) ,
		'displaced_card_ids' : Array ( displaced_card_ids ) ,
		'source_zone_id' : String ( source_zone_id ) ,
		'target_zone_id' : String ( target_zone_id ) ,
		'revision_before' : revision_before ,
		'revision_after' : revision_after ,
	}
