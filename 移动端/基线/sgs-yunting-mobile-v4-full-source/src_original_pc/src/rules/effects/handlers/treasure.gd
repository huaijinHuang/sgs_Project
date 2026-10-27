extends RefCounted
const EffectHandlerScript = preload ( 'res://src/rules/effects/effect_handler.gd' )
class TreasureEffect extends EffectHandlerScript :
	var bound_effect_id : StringName = &''
	func effect_id ( ) -> StringName :
		return bound_effect_id
	func resolve ( _p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		return { 'ok' : true , 'stored_in_treasure_zone' : true }
