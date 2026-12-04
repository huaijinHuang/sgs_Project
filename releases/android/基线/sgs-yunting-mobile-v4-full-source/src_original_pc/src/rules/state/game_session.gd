extends RefCounted
const VersionDeclaration = preload ( 'res://src/version_declaration.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const ContentLoaderScript = preload ( 'res://src/data/content_loader.gd' )
const ContentValidatorScript = preload ( 'res://src/data/content_validator.gd' )
const ValidationReportScript = preload ( 'res://src/data/validation_report.gd' )
const GameStateScript = preload ( 'res://src/rules/state/game_state.gd' )
const StateStoreScript = preload ( 'res://src/rules/state/state_store.gd' )
const ZoneServiceScript = preload ( 'res://src/rules/zones/zone_service.gd' )
const RngServiceScript = preload ( 'res://src/rules/randomness/rng_service.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const SessionFactoryScript = preload ( 'res://src/rules/state/session_factory.gd' )
const AdvanceResultScript = preload ( 'res://src/rules/settlement/advance_result.gd' )
const SessionSnapshotScript = preload ( 'res://src/rules/state/session_snapshot.gd' )
const DEFAULT_F2_SEAT_COUNT := 5
const DEFAULT_F2_MODE_ID := &'classic_identity_5'
const DEFAULT_SEAT_COUNT := 4
const TEST_OUT_OF_GAME_SOURCE := &'f1_test_treasure_source'
var state : RefCounted
var store : RefCounted
var zones : RefCounted
var rng : RefCounted
var journal : RefCounted
var ready : bool = false
var setup_error : String = ''
var content_report : RefCounted = null
var deck_instances : Array = [ ]
var test_instances : Array = [ ]
var catalog : RefCounted = null
var seat_count : int = 0
var kernel : RefCounted = null
var bootstrap : RefCounted = null
var started : bool = false
var f2_options : Dictionary = { }
var _closed : bool = false
var _outside_content_enabled : bool = false
func close ( ) -> void :
	if _closed :
		return
	_closed = true
	if kernel != null :
		kernel . close ( )
	kernel = null
	bootstrap = null
	started = false
	ready = false
func is_closed ( ) -> bool :
	return _closed or ( kernel != null and kernel . is_closed ( ) )
func create_default_session ( seed_value : int , p_seat_count : int = DEFAULT_SEAT_COUNT , include_story : bool = false ) -> bool :
	_outside_content_enabled = include_story
	var errors : Array = [ ]
	var content := ContentLoaderScript . load_f1_content ( false , errors )
	if not errors . is_empty ( ) :
		ready = false
		setup_error = '内容加载失败：%s' % '；' . join ( PackedStringArray ( errors ) )
		return false
	return create_session (
		content [ 'catalog' ] , content [ 'deck_instances' ] , content [ 'expectation' ] ,
		seed_value , p_seat_count
	)
func create_default_test_session ( seed_value : int , p_seat_count : int = DEFAULT_SEAT_COUNT , include_story : bool = false ) -> bool :
	_outside_content_enabled = include_story
	var errors : Array = [ ]
	var content := ContentLoaderScript . load_f1_content ( true , errors )
	if not errors . is_empty ( ) :
		ready = false
		setup_error = '内容加载失败：%s' % '；' . join ( PackedStringArray ( errors ) )
		return false
	return create_test_session (
		content [ 'catalog' ] , content [ 'deck_instances' ] , content [ 'test_instances' ] ,
		content [ 'expectation' ] , seed_value , p_seat_count
	)
func create_session (
	catalog : RefCounted ,
	p_deck_instances : Array ,
	expectation : Dictionary ,
	seed_value : int ,
	p_seat_count : int = DEFAULT_SEAT_COUNT
) -> bool :
	if catalog . contains_test_definitions ( ) :
		setup_error = '正式入口拒绝测试内容：%s' % ', ' . join (
			PackedStringArray ( catalog . test_definition_ids ( ) )
		)
		ready = false
		return false
	return _build ( catalog , p_deck_instances , [ ] , expectation , seed_value , p_seat_count , false )
func create_test_session (
	catalog : RefCounted ,
	p_deck_instances : Array ,
	p_test_instances : Array ,
	expectation : Dictionary ,
	seed_value : int ,
	p_seat_count : int = DEFAULT_SEAT_COUNT
) -> bool :
	return _build (
		catalog , p_deck_instances , p_test_instances , expectation ,
		seed_value , p_seat_count , true
	)
func create_f2_session (
	seed_value : int ,
	p_seat_count : int = DEFAULT_F2_SEAT_COUNT ,
	p_mode_id : StringName = DEFAULT_F2_MODE_ID ,
	p_options : Dictionary = { }
) -> bool :
	var options : Dictionary = p_options . duplicate ( true )
	options [ 'mode_id' ] = p_mode_id
	if options . has ( 'test_heroes' ) :
		setup_error = '正式入口拒绝测试占位角色配置（GAP-008 / B 第 9 章）'
		return false
	return _build_f2 ( seed_value , p_seat_count , options , false )
func create_default_test_f2_session (
	seed_value : int ,
	p_seat_count : int = DEFAULT_F2_SEAT_COUNT ,
	p_mode_id : StringName = DEFAULT_F2_MODE_ID ,
	p_options : Dictionary = { }
) -> bool :
	var options : Dictionary = p_options . duplicate ( true )
	options [ 'mode_id' ] = p_mode_id
	return _build_f2 ( seed_value , p_seat_count , options , true )
func _build_f2 (
	seed_value : int ,
	p_seat_count : int ,
	options : Dictionary ,
	is_test_session : bool
) -> bool :
	_outside_content_enabled = not options . get ( 'original_heroes' , [ ] ) . is_empty ( )
	var errors : Array = [ ]
	var content := ContentLoaderScript . load_f1_content ( is_test_session , errors )
	if not errors . is_empty ( ) :
		ready = false
		setup_error = '内容加载失败：%s' % '；' . join ( PackedStringArray ( errors ) )
		return false
	var built : bool = false
	if is_test_session :
		built = create_test_session (
			content [ 'catalog' ] , content [ 'deck_instances' ] , content [ 'test_instances' ] ,
			content [ 'expectation' ] , seed_value , p_seat_count
		)
	else :
		built = create_session (
			content [ 'catalog' ] , content [ 'deck_instances' ] , content [ 'expectation' ] ,
			seed_value , p_seat_count
		)
	if not built :
		return false
	f2_options = options . duplicate ( true )
	return start_f2_game ( options )
func start_f2_game ( p_options : Dictionary = { } ) -> bool :
	if _closed :
		setup_error = '会话已关闭，须重新装配后开局'
		return false
	if not ready :
		setup_error = '会话未装配成功，不能开局'
		return false
	if started :
		setup_error = '对局已经开始，不能重复开局'
		return false
	var options : Dictionary = f2_options if p_options . is_empty ( ) else p_options
	bootstrap = SessionFactoryScript . bootstrap (
		state , store , zones , catalog , rng , journal , options
	)
	if not bootstrap . ok :
		setup_error = 'F2 开局装配失败：%s' % bootstrap . message
		return false
	kernel = bootstrap . kernel
	if kernel == null :
		setup_error = '规则内核建立失败'
		return false
	if not kernel . begin_first_turn ( ) :
		setup_error = '首个回合未能开始（无主公位或结算栈非空）'
		return false
	started = true
	for player in state . players . values ( ) :
		if player . hero_runtime . has ( 'skills' ) :
			kernel . fairy . push ( kernel , 'opening_gain' , player . seat_id , [ player . seat_id ] )
	state . mode_id = bootstrap . mode_id
	return true
func advance ( p_budget : int = -1 ) -> RefCounted :
	if kernel == null :
		var result : RefCounted = AdvanceResultScript . new ( )
		result . status = AdvanceResultScript . STATUS_ERROR
		result . error_code = &'SESSION_CLOSED' if _closed else &'NOT_STARTED'
		result . message = '会话已关闭' if _closed else '对局尚未开局：请先调用 start_f2_game 或 create_f2_session'
		return result
	return kernel . advance_until_boundary ( p_budget )
func submit_decision ( seat_id : int , raw : Dictionary ) -> RefCounted :
	if kernel == null :
		var result : RefCounted = SessionFactoryScript . make_decision_result ( )
		result . reject ( &'SESSION_CLOSED' if _closed else &'NOT_STARTED' ,
			'会话已关闭' if _closed else '对局尚未开局' , int ( state . revision ) if state != null else 0 )
		return result
	return kernel . submit_decision ( seat_id , raw )
func pending_request ( ) -> RefCounted :
	if kernel == null :
		return null
	return kernel . pending_request ( )
func preview_decision ( request_id : String , draft : Dictionary ) -> Dictionary :
	if kernel == null :
		return { 'ok' : false , 'code' : 'SESSION_CLOSED' if _closed else 'NOT_STARTED' ,
			'problem' : '会话已关闭' if _closed else '对局尚未开局' }
	return kernel . preview_decision ( request_id , draft )
func export_rule_snapshot ( ) -> Dictionary :
	if kernel == null or kernel . is_closed ( ) :
		return { }
	return SessionSnapshotScript . export ( self )
static func restore_rule_snapshot ( snapshot : Dictionary ) -> Dictionary :
	return SessionSnapshotScript . import_snapshot ( snapshot )
func observation_for ( observer_seat_id : int ) -> Dictionary :
	if kernel == null :
		return { }
	return kernel . get_observation ( observer_seat_id )
func _build (
	p_catalog : RefCounted ,
	p_deck_instances : Array ,
	p_test_instances : Array ,
	expectation : Dictionary ,
	seed_value : int ,
	p_seat_count : int ,
	is_test_session : bool
) -> bool :
	close ( )
	_closed = false
	ready = false
	setup_error = ''
	catalog = p_catalog
	if p_seat_count < 1 :
		setup_error = '席位数量必须大于 0：%d' % p_seat_count
		return false
	var combined : RefCounted = ValidationReportScript . new ( )
	combined . title = 'F1 内容校验'
	combined . spec_reference = '%s / %s / %s / %s' % [
		VersionDeclaration . RULESET_VERSION ,
		VersionDeclaration . ARCHITECTURE_VERSION ,
		VersionDeclaration . SPEC_GAP_VERSION ,
		VersionDeclaration . ARCHITECTURE_AUDIT ,
	]
	var definition_report := ContentValidatorScript . validate_definitions ( p_catalog )
	combined . checks . append_array ( definition_report . checks )
	var deck_report := ContentValidatorScript . validate_base_deck ( p_catalog , p_deck_instances , expectation )
	combined . checks . append_array ( deck_report . checks )
	if not p_test_instances . is_empty ( ) :
		var treasure_report := ContentValidatorScript . validate_test_treasures ( p_catalog , p_test_instances )
		combined . checks . append_array ( treasure_report . checks )
	content_report = combined
	if not combined . passed ( ) :
		setup_error = '内容校验失败：%s' % '；' . join ( combined . failure_summary ( ) )
		return false
	state = GameStateScript . new ( )
	state . session_id = StringName ( 'session_seed_%d' % seed_value )
	state . is_test_session = is_test_session
	store = StateStoreScript . new ( state )
	store . create_fixed_zones ( )
	for seat in range ( 1 , p_seat_count + 1 ) :
		store . create_out_of_game_zone ( StringName ( 'longgong_shang_%d' % seat ) )
		store . create_out_of_game_zone ( StringName ( 'wuyong_ren_%d' % seat ) )
		store . create_out_of_game_zone ( StringName ( 'wuyong_wind_%d' % seat ) )
	seat_count = p_seat_count
	for index in range ( p_seat_count ) :
		var seat_id := index + 1
		if store . create_player ( seat_id , StringName ( '测试席位%d' % seat_id ) ) == null :
			setup_error = '建立席位失败：%d' % seat_id
			return false
	rng = RngServiceScript . new ( )
	rng . initialize ( seed_value )
	journal = EventJournalScript . new ( )
	zones = ZoneServiceScript . new ( store , catalog , rng , journal )
	for instance in p_deck_instances :
		if not store . register_card ( instance ) :
			setup_error = '实体牌登记失败（ID 重复或为空）：%d' % instance . instance_id
			return false
	for instance in p_test_instances :
		if not store . register_card ( instance ) :
			setup_error = '测试实体牌登记失败（ID 重复或为空）：%d' % instance . instance_id
			return false
	if not store . place_initial_cards ( p_deck_instances , ZoneIds . MAIN_DECK ) :
		setup_error = '基础牌库初始放置失败'
		return false
	var main_deck : RefCounted = store . zone ( ZoneIds . MAIN_DECK )
	var shuffled_deck : Array [ int ] = rng . shuffled_ints ( main_deck . card_ids_copy ( ) )
	main_deck . card_ids . assign ( shuffled_deck )
	journal . append ( EventJournalScript . EVENT_SHUFFLE , {
		'discard_before' : 0 ,
		'deck_after' : main_deck . size ( ) ,
		'moved' : shuffled_deck . size ( ) ,
		'skipped' : false ,
		'reason' : 'opening_shuffle' ,
	} )
	if not p_test_instances . is_empty ( ) :
		if store . create_out_of_game_zone ( TEST_OUT_OF_GAME_SOURCE ) == null :
			setup_error = '建立测试场外牌堆失败'
			return false
		if not store . place_initial_cards ( p_test_instances , ZoneIds . out_of_game ( TEST_OUT_OF_GAME_SOURCE ) ) :
			setup_error = '测试宝物初始放置失败'
			return false
	deck_instances = p_deck_instances
	if _outside_content_enabled and catalog . definition ( &'jinghun_xianqi' ) != null :
		var outside_errors : Array = [ ]
		var outside : Array = ContentLoaderScript . load_card_instances ( ContentLoaderScript . FAIRY_CARDS_PATH , outside_errors )
		if not outside_errors . is_empty ( ) :
			setup_error = '场外牌加载失败：' + str ( outside_errors )
			return false
		store . create_out_of_game_zone ( &'fairy_supply' )
		store . create_out_of_game_zone ( &'fairy_removed' )
		for instance in outside :
			if not store . register_card ( instance ) :
				setup_error = '场外牌登记失败'
				return false
		if not store . place_initial_cards ( outside , ZoneIds . out_of_game ( &'fairy_supply' ) ) :
			setup_error = '场外牌放置失败'
			return false
	test_instances = p_test_instances
	state . revision = 1
	journal . append ( EventJournalScript . EVENT_SESSION_CREATED , {
		'session_id' : String ( state . session_id ) ,
		'is_test_session' : is_test_session ,
		'seat_count' : p_seat_count ,
		'deck_size' : p_deck_instances . size ( ) ,
		'test_card_count' : p_test_instances . size ( ) ,
		'seed' : seed_value ,
		'content_version' : String ( state . content_version ) ,
	} )
	ready = true
	return true
func is_ready ( ) -> bool :
	return ready
func state_signature ( ) -> String :
	var parts := PackedStringArray ( )
	parts . append ( 'session=%s' % String ( state . session_id ) )
	parts . append ( 'is_test_session=%s' % str ( state . is_test_session ) )
	parts . append ( 'content_version=%s' % String ( state . content_version ) )
	parts . append ( 'revision=%d' % int ( state . revision ) )
	parts . append ( 'rng_seed=%d' % int ( rng . get_seed ( ) ) )
	parts . append ( 'rng_state=%d' % int ( rng . get_state ( ) ) )
	parts . append ( 'rng_calls=%d' % int ( rng . get_call_count ( ) ) )
	for zone_id in state . zone_id_list ( ) :
		var zone : RefCounted = state . zone ( StringName ( str ( zone_id ) ) )
		if zone == null :
			continue
		var ids := PackedStringArray ( )
		for card_id in zone . card_ids :
			ids . append ( str ( card_id ) )
		parts . append ( 'zone %s kind=%d size=%d [%s]' % [
			String ( zone_id ) , int ( zone . kind ) , zone . size ( ) , ',' . join ( ids ) ,
		] )
	for card_id in state . card_id_list ( ) :
		var instance : RefCounted = state . card ( int ( card_id ) )
		if instance == null :
			continue
		parts . append ( 'card %d def=%s suit=%d rank=%d zone=%s' % [
			int ( instance . instance_id ) , String ( instance . definition_id ) ,
			int ( instance . suit ) , int ( instance . rank ) , String ( instance . current_zone_id ) ,
		] )
	for line in journal . to_lines ( ) :
		parts . append ( 'log %s' % line )
	parts . append_array ( _f2_signature_parts ( ) )
	return '\n' . join ( parts )
func _f2_signature_parts ( ) -> PackedStringArray :
	var parts := PackedStringArray ( )
	if state . mode_id != &'' :
		parts . append ( 'mode=%s' % String ( state . mode_id ) )
	if state . turn != null :
		parts . append ( 'turn %s' % str ( state . turn . to_dict ( ) ) )
	parts . append ( 'request_seq=%d input_seq=%d next_frame_id=%d' % [
		int ( state . request_seq ) , int ( state . input_seq ) , int ( state . next_frame_id ) ,
	] )
	for seat_id in state . seat_id_list ( ) :
		var player : RefCounted = state . player ( int ( seat_id ) )
		if player == null :
			continue
		parts . append ( 'player %s' % str ( player . to_dict ( ) ) )
	if state . pending_request != null :
		parts . append ( 'pending %s' % state . pending_request . to_line ( ) )
	else :
		parts . append ( 'pending none' )
	if kernel != null :
		for line in kernel . stack . to_lines ( ) :
			parts . append ( 'stack %s' % line )
	if state . victory != null :
		parts . append ( 'victory %s' % state . victory . to_line ( ) )
	else :
		parts . append ( 'victory none' )
	return parts
func summary ( ) -> Dictionary :
	var result := {
		'ready' : ready ,
		'setup_error' : setup_error ,
		'seat_count' : seat_count ,
		'total_cards' : state . cards . size ( ) if state != null else 0 ,
		'total_cards_in_zones' : zones . total_cards_in_zones ( ) if zones != null else 0 ,
		'zone_count' : state . zones . size ( ) if state != null else 0 ,
		'revision' : int ( state . revision ) if state != null else 0 ,
		'rng_seed' : int ( rng . get_seed ( ) ) if rng != null else 0 ,
		'rng_state' : int ( rng . get_state ( ) ) if rng != null else 0 ,
		'journal_events' : journal . size ( ) if journal != null else 0 ,
	}
	if state != null :
		result [ 'is_test_session' ] = state . is_test_session
		result [ 'content_version' ] = String ( state . content_version )
	return result
