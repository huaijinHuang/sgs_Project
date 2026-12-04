extends RefCounted
const EffectHandlerScript = preload ( 'res://src/rules/effects/effect_handler.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
class SlashEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_sha'
	func response_requirement ( ) -> StringName :
		return &'shan'
class FireSlashEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_huosha'
	func response_requirement ( ) -> StringName :
		return &'shan'
class ThunderSlashEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_leisha'
	func response_requirement ( ) -> StringName :
		return &'shan'
class DodgeEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_shan'
class PeachEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_tao'
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var target_seat_id := int ( p_context . get ( 'target_seat_id' , -1 ) )
		var source_seat_id := int ( p_context . get ( 'source_seat_id' , -1 ) )
		var target : RefCounted = host . store . player ( target_seat_id )
		if target == null or not target . alive :
			return { 'ok' : true , 'error' : '' }
		var before : int = target . health
		var restored : int = 0 if target . hero_runtime . get ( 'longren_jimie' , false ) else host . heal ( target_seat_id , 1 )
		host . log_event ( EventJournalScript . EVENT_HEALTH_RECOVERED , {
			'seat_id' : target_seat_id ,
			'before' : before ,
			'after' : target . health ,
			'amount' : restored ,
			'source_seat_id' : source_seat_id ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
			'cause' : 'card_tao' ,
		} )
		return { 'ok' : true , 'error' : '' }
class WineEffect :
	extends 'res://src/rules/effects/effect_handler.gd'
	func effect_id ( ) -> StringName :
		return &'effect_jiu'
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var mode := str ( p_context . get ( 'jiu_mode' , 'damage_boost' ) )
		var source_seat_id := int ( p_context . get ( 'source_seat_id' , -1 ) )
		var target_seat_id := int ( p_context . get ( 'target_seat_id' , source_seat_id ) )
		var player : RefCounted = host . store . player ( target_seat_id )
		if player == null or not player . alive :
			return { 'ok' : false , 'error' : '酒的结算目标不存在或已阵亡' }
		if mode == 'self_rescue' :
			if target_seat_id != source_seat_id :
				return { 'ok' : false , 'error' : '酒的自救模式只能用于本人（A 2.13 第 10 问）' }
			var before : int = player . health
			var restored : int = 0 if player . hero_runtime . get ( 'longren_jimie' , false ) else host . heal ( target_seat_id , 1 )
			host . log_event ( EventJournalScript . EVENT_HEALTH_RECOVERED , {
				'seat_id' : target_seat_id ,
				'before' : before ,
				'after' : player . health ,
				'amount' : restored ,
				'source_seat_id' : source_seat_id ,
				'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
				'cause' : 'wine_self_rescue' ,
				'jiu_mode' : 'self_rescue' ,
			} )
			return { 'ok' : true , 'error' : '' }
		host . note_jiu_boost ( source_seat_id )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ,
			'action' : 'wine_damage_boost' ,
			'jiu_mode' : 'damage_boost' ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
			'boost_used_this_turn' : host . jiu_boost_used ( source_seat_id ) ,
		} )
		return { 'ok' : true , 'error' : '' }
