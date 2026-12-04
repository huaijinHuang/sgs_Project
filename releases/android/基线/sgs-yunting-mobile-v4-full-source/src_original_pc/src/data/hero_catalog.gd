extends RefCounted
const PATH := 'res://data/heroes/original_catalog.json'
var errors : PackedStringArray = PackedStringArray ( )
var _worlds : Array = [ ]
var _chapters : Array = [ ]
var _heroes : Array = [ ]
var _cards : Array = [ ]
func load_default ( ) -> bool :
	return load_data ( JSON . parse_string ( FileAccess . get_file_as_string ( PATH ) ) )
func load_data ( value : Variant ) -> bool :
	errors . clear ( )
	_worlds . clear ( )
	_chapters . clear ( )
	_heroes . clear ( )
	_cards . clear ( )
	if not value is Dictionary or value . get ( 'schema' , '' ) != 'original-heroes-1' :
		errors . append ( '原创武将目录格式无效' )
		return false
	var ids := { }
	for field in [ 'worlds' , 'chapters' , 'heroes' , 'exclusive_cards' ] :
		if not value . get ( field ) is Array :
			errors . append ( '缺少目录数组：' + field )
			continue
		var id_key : String = { 'worlds' : 'world_id' , 'chapters' : 'chapter_id' , 'heroes' : 'hero_id' , 'exclusive_cards' : 'card_id' } [ field ]
		ids [ field ] = { }
		for row in value [ field ] :
			if not row is Dictionary or str ( row . get ( id_key , '' ) ) == '' or str ( row . get ( 'label' , '' ) ) == '' :
				errors . append ( '目录条目缺少 ID 或名称：' + field )
				continue
			var id := str ( row [ id_key ] )
			if ids [ field ] . has ( id ) : errors . append ( '重复目录 ID：' + id )
			ids [ field ] [ id ] = row
	if not errors . is_empty ( ) : return false
	for chapter in value . chapters :
		if not ids . worlds . has ( chapter . get ( 'world_id' , '' ) ) : errors . append ( '篇章引用未知世界观：' + str ( chapter . chapter_id ) )
	for hero in value . heroes :
		var chapter : Dictionary = ids . chapters . get ( hero . get ( 'chapter_id' , '' ) , { } )
		if chapter . is_empty ( ) or not ids . worlds . has ( hero . get ( 'world_id' , '' ) ) or chapter . get ( 'world_id' ) != hero . get ( 'world_id' ) :
			errors . append ( '武将的世界观与篇章不匹配：' + str ( hero . hero_id ) )
		var memberships : Variant = hero . get ( 'chapter_ids' , [ hero . get ( 'chapter_id' , '' ) ] )
		if not memberships is Array or memberships . is_empty ( ) or not memberships . has ( hero . get ( 'chapter_id' , '' ) ) :
			errors . append ( '武将篇章集合无效：' + str ( hero . hero_id ) )
		else :
			var seen_chapters := { }
			for id in memberships :
				if not id is String or not ids . chapters . has ( id ) or ids . chapters . get ( id , { } ) . get ( 'world_id' ) != hero . get ( 'world_id' ) or seen_chapters . has ( id ) : errors . append ( '武将篇章引用无效：' + str ( hero . hero_id ) )
				seen_chapters [ id ] = true
		if int ( hero . get ( 'max_health' , 0 ) ) <= 0 or int ( hero . get ( 'initial_health' , -1 ) ) < 0 or int ( hero . get ( 'initial_health' , -1 ) ) > int ( hero . get ( 'max_health' , 0 ) ) :
			errors . append ( '武将体力无效：' + str ( hero . hero_id ) )
		if hero . get ( 'status' , '' ) not in [ 'building' , 'playable' ] or not hero . get ( 'playable' ) is bool :
			errors . append ( '武将实装状态无效：' + str ( hero . hero_id ) )
		if bool ( hero . get ( 'playable' , false ) ) != ( hero . get ( 'status' , '' ) == 'playable' ) :
			errors . append ( '武将可用状态冲突：' + str ( hero . hero_id ) )
		if not hero . get ( 'skills' ) is Array or not hero . get ( 'starting_cards' ) is Array :
			errors . append ( '武将技能或初始牌格式无效：' + str ( hero . hero_id ) )
			continue
		var skill_ids := { }
		for skill in hero . skills :
			if not skill is Dictionary or str ( skill . get ( 'skill_id' , '' ) ) == '' or str ( skill . get ( 'description' , '' ) ) == '' or skill_ids . has ( skill . get ( 'skill_id' , '' ) ) :
				errors . append ( '技能条目无效：' + str ( hero . hero_id ) )
				continue
			skill_ids [ skill . skill_id ] = true
		for card in hero . starting_cards :
			if not ids . exclusive_cards . has ( card ) : errors . append ( '武将引用未知专属牌：' + str ( card ) )
	if not errors . is_empty ( ) : return false
	_worlds = _ordered ( value . worlds )
	_chapters = _ordered ( value . chapters )
	_heroes = _ordered ( value . heroes )
	_cards = value . exclusive_cards . duplicate ( true )
	return true
func _ordered ( rows : Array ) -> Array :
	var result := rows . duplicate ( true )
	result . sort_custom ( func ( a : Dictionary , b : Dictionary ) : return int ( a . get ( 'order' , 0 ) ) < int ( b . get ( 'order' , 0 ) ) )
	return result
func worlds ( ) -> Array :
	return _worlds . duplicate ( true )
func chapters ( world_id : String = '' ) -> Array :
	var rows : Array = [ ]
	for row in _chapters :
		if world_id == '' or row . world_id == world_id : rows . append ( row . duplicate ( true ) )
	return rows
func heroes ( world_id : String = '' , chapter_id : String = '' , query : String = '' ) -> Array :
	var rows : Array = [ ]
	var needle := query . strip_edges ( ) . to_lower ( )
	for row in _heroes :
		if world_id != '' and row . world_id != world_id : continue
		if chapter_id != '' and not row . get ( 'chapter_ids' , [ row . chapter_id ] ) . has ( chapter_id ) : continue
		var haystack := str ( [ row . label , row . get ( 'personal_name' , '' ) , row . get ( 'subtitle' , '' ) , row . skills ] ) . to_lower ( )
		if needle != '' and not haystack . contains ( needle ) : continue
		rows . append ( row . duplicate ( true ) )
	return rows
func find ( hero_id : String ) -> Dictionary :
	for row in _heroes :
		if row . hero_id == hero_id : return row . duplicate ( true )
	return { }
func world_label ( world_id : String ) -> String :
	for row in _worlds :
		if row . world_id == world_id : return row . label
	return ''
func chapter_label ( chapter_id : String ) -> String :
	for row in _chapters :
		if row . chapter_id == chapter_id : return row . label
	return ''
func exclusive_card ( card_id : String ) -> Dictionary :
	for row in _cards :
		if row . card_id == card_id : return row . duplicate ( true )
	return { }
func hero_chapter_label ( hero : Dictionary ) -> String :
	var labels : PackedStringArray = [ ]
	for id in hero . get ( 'chapter_ids' , [ hero . get ( 'chapter_id' , '' ) ] ) : labels . append ( chapter_label ( str ( id ) ) )
	return '、' . join ( labels )
