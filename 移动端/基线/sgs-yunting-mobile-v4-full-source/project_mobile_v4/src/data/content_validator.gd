extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ValidationReportScript = preload ( 'res://src/data/validation_report.gd' )
const SPEC_DEFINITION := 'A v1.6 3.1 / 3.6.3；B v1.0 第 4 章'
const SPEC_DECK := 'A v1.6 3.8'
const SPEC_COUNTS := 'A v1.6 3.2–3.5'
const SPEC_GRID := 'A v1.6 3.7'
const SPEC_EX := 'A v1.6 附录 C.5'
const SPEC_TREASURE := 'A v1.6 3.6.1 / TR-10 / TR-13'
const DETAIL_LIMIT := 40
static func validate_definitions ( catalog : RefCounted ) -> RefCounted :
	var report : RefCounted = ValidationReportScript . new ( )
	report . title = '牌名定义校验'
	report . spec_reference = SPEC_DEFINITION
	var load_errors : PackedStringArray = catalog . load_errors
	report . add_check_with_details (
		'D1' , 'B v1.0 第 4 章；A v1.6 3.8 C12' ,
		'定义加载无错误（ID 唯一且非空、必填字段可解析）' ,
		'0 条加载错误' , '%d 条加载错误' % load_errors . size ( ) ,
		load_errors . size ( ) == 0 , load_errors
	)
	var ids : Array = catalog . definition_ids ( )
	if ids . is_empty ( ) :
		report . add_check (
			'D0' , SPEC_DEFINITION , '至少存在一条牌名定义' , '>0' , '0' , false
		)
		return report
	report . add_check (
		'D0' , SPEC_DEFINITION , '牌名定义数量（基础牌堆为 43 个牌名）' ,
		'>0' , '%d' % ids . size ( ) , ids . size ( ) > 0
	)
	var missing_text : PackedStringArray = PackedStringArray ( )
	var bad_class : PackedStringArray = PackedStringArray ( )
	var bad_timing : PackedStringArray = PackedStringArray ( )
	var bad_slot : PackedStringArray = PackedStringArray ( )
	var bad_range : PackedStringArray = PackedStringArray ( )
	var bad_destination : PackedStringArray = PackedStringArray ( )
	var bad_target_rule : PackedStringArray = PackedStringArray ( )
	for id_value in ids :
		var definition_id := StringName ( str ( id_value ) )
		var definition : RefCounted = catalog . definition ( definition_id )
		var label := '%s(%s)' % [ catalog . display_name ( definition_id ) , String ( definition_id ) ]
		if not catalog . texts . has ( definition . text_key ) :
			missing_text . append ( '%s 缺少文案键 %s' % [ label , String ( definition . text_key ) ] )
		if definition . card_class < 0 or definition . card_class > CardEnums . CardClass . TREASURE :
			bad_class . append ( '%s 大类非法：%d' % [ label , definition . card_class ] )
		if definition . card_class == CardEnums . CardClass . TRICK :
			if definition . trick_timing != CardEnums . TrickTiming . INSTANT and definition . trick_timing != CardEnums . TrickTiming . DELAYED :
				bad_timing . append ( '%s 锦囊牌缺少合法时序' % label )
		elif definition . trick_timing != CardEnums . TrickTiming . NOT_APPLICABLE :
			bad_timing . append ( '%s 非锦囊牌不应有时序' % label )
		if definition . card_class == CardEnums . CardClass . EQUIPMENT :
			if not definition . has_equip_slot ( ) :
				bad_slot . append ( '%s 装备牌缺少装备位' % label )
		elif definition . equip_slot != CardEnums . EquipSlot . NOT_APPLICABLE :
			bad_slot . append ( '%s 非装备牌不应有装备位（宝物牌同样不适用）' % label )
		if definition . equip_slot == CardEnums . EquipSlot . WEAPON :
			if definition . attack_range < 1 :
				bad_range . append ( '%s 武器缺少合法攻击范围' % label )
		elif definition . attack_range != -1 :
			bad_range . append ( '%s 非武器不应有攻击范围' % label )
		var expected_destination := _expected_destination ( definition )
		if definition . default_destination != expected_destination :
			bad_destination . append ( '%s 默认置入目的地应为 %s，实际 %s' % [
				label ,
				CardEnums . zone_kind_label ( expected_destination ) ,
				CardEnums . zone_kind_label ( definition . default_destination ) ,
			] )
		var rule_problem := _target_rule_problem ( definition . target_rule )
		if rule_problem != '' :
			bad_target_rule . append ( '%s %s' % [ label , rule_problem ] )
	report . add_check_with_details (
		'D2' , 'A v1.6 TC-12 / 7.6' , '每条定义的文案键都能在文案表中找到' ,
		'0 条缺失' , '%d 条缺失' % missing_text . size ( ) , missing_text . size ( ) == 0 , missing_text
	)
	report . add_check_with_details (
		'D3' , 'A v1.6 3.1' , '大类字段合法（基本/锦囊/装备/宝物）' ,
		'0 条非法' , '%d 条非法' % bad_class . size ( ) , bad_class . size ( ) == 0 , bad_class
	)
	report . add_check_with_details (
		'D4' , 'A v1.6 3.1' , '锦囊牌必须有时序，非锦囊牌不得有时序' ,
		'0 条非法' , '%d 条非法' % bad_timing . size ( ) , bad_timing . size ( ) == 0 , bad_timing
	)
	report . add_check_with_details (
		'D5' , 'A v1.6 3.1 / 3.6.3' , '装备牌必须有装备位；宝物牌与其它牌不得有装备位' ,
		'0 条非法' , '%d 条非法' % bad_slot . size ( ) , bad_slot . size ( ) == 0 , bad_slot
	)
	report . add_check_with_details (
		'D6' , 'A v1.6 3.5.1' , '仅武器有攻击范围，且为正整数' ,
		'0 条非法' , '%d 条非法' % bad_range . size ( ) , bad_range . size ( ) == 0 , bad_range
	)
	report . add_check_with_details (
		'D7' , 'A v1.6 2.4 / 3.1' , '默认置入目的地与大类一致（装备→装备区、宝物→宝物区、延时锦囊→判定区、其余→弃牌堆）' ,
		'0 条不一致' , '%d 条不一致' % bad_destination . size ( ) , bad_destination . size ( ) == 0 , bad_destination
	)
	report . add_check_with_details (
		'D8' , 'A v1.6 3.1（目标规则必须数据化）' , '目标规则结构合法（kind/range/requires 取值与数量相容）' ,
		'0 条非法' , '%d 条非法' % bad_target_rule . size ( ) , bad_target_rule . size ( ) == 0 , bad_target_rule
	)
	return report
static func validate_base_deck (
	catalog : RefCounted ,
	instances : Array ,
	expectation : Dictionary
) -> RefCounted :
	var report : RefCounted = ValidationReportScript . new ( )
	report . title = '基础牌堆牌表校验（160 张）'
	report . spec_reference = '%s / %s / %s / %s' % [ SPEC_DECK , SPEC_COUNTS , SPEC_GRID , SPEC_EX ]
	var totals_value : Variant = expectation . get ( 'totals' , null )
	var counts_value : Variant = expectation . get ( 'per_definition_counts' , null )
	var counts_by_suit_value : Variant = expectation . get ( 'per_definition_suit_counts' , null )
	var ex_faces_value : Variant = expectation . get ( 'ex_faces' , null )
	var expectation_problems : PackedStringArray = PackedStringArray ( )
	if typeof ( totals_value ) != TYPE_DICTIONARY :
		expectation_problems . append ( '期望值缺少 totals 对象' )
	if typeof ( counts_value ) != TYPE_DICTIONARY :
		expectation_problems . append ( '期望值缺少 per_definition_counts 对象' )
	if typeof ( counts_by_suit_value ) != TYPE_DICTIONARY :
		expectation_problems . append ( '期望值缺少 per_definition_suit_counts 对象' )
	if typeof ( ex_faces_value ) != TYPE_ARRAY :
		expectation_problems . append ( '期望值缺少 ex_faces 数组' )
	if not expectation_problems . is_empty ( ) :
		report . add_check_with_details (
			'C0' , SPEC_DECK , '期望值文件结构完整（totals / per_definition_counts / per_definition_suit_counts / ex_faces）' ,
			'0 条结构问题' , '%d 条结构问题' % expectation_problems . size ( ) , false , expectation_problems
		)
		return report
	var totals : Dictionary = totals_value
	var per_definition_expected : Dictionary = counts_value
	var per_definition_suit_expected : Dictionary = counts_by_suit_value
	var ex_faces_expected : Array = ex_faces_value
	var id_seen := { }
	var duplicate_ids : PackedStringArray = PackedStringArray ( )
	var unknown_definitions : PackedStringArray = PackedStringArray ( )
	var invalid_faces : PackedStringArray = PackedStringArray ( )
	var by_class := { CardEnums . CardClass . BASIC : 0 , CardEnums . CardClass . TRICK : 0 , CardEnums . CardClass . EQUIPMENT : 0 , CardEnums . CardClass . TREASURE : 0 }
	var instant_trick := 0
	var delayed_trick := 0
	var weapon := 0
	var armor := 0
	var mount := 0
	var by_suit := { }
	for suit in CardEnums . SUIT_LABELS :
		by_suit [ suit ] = 0
	var by_definition := { }
	var by_definition_suit := { }
	var by_face := { }
	for instance in instances :
		var instance_id : int = instance . instance_id
		if id_seen . has ( instance_id ) :
			duplicate_ids . append ( '重复实体 ID：%d' % instance_id )
		id_seen [ instance_id ] = true
		var definition_id : StringName = instance . definition_id
		if not catalog . has_definition ( definition_id ) :
			unknown_definitions . append ( '实体 %d 引用了未定义牌名：%s' % [ instance_id , String ( definition_id ) ] )
			continue
		if instance . has_suit ( ) != instance . has_rank ( ) :
			invalid_faces . append ( '实体 %d 花色与点数不同时为有或无' % instance_id )
		if instance . has_suit ( ) and not CardEnums . is_valid_suit ( instance . suit ) :
			invalid_faces . append ( '实体 %d 花色非法：%d' % [ instance_id , instance . suit ] )
		if instance . has_rank ( ) and not CardEnums . is_valid_rank ( instance . rank ) :
			invalid_faces . append ( '实体 %d 点数非法：%d' % [ instance_id , instance . rank ] )
		var card_class : int = catalog . card_class_of ( definition_id )
		var slot : int = catalog . equip_slot_of ( definition_id )
		var timing : int = catalog . trick_timing_of ( definition_id )
		if by_class . has ( card_class ) :
			by_class [ card_class ] = int ( by_class [ card_class ] ) + 1
		if card_class == CardEnums . CardClass . TRICK :
			if timing == CardEnums . TrickTiming . DELAYED :
				delayed_trick += 1
			else :
				instant_trick += 1
		if slot == CardEnums . EquipSlot . WEAPON :
			weapon += 1
		elif slot == CardEnums . EquipSlot . ARMOR :
			armor += 1
		elif slot == CardEnums . EquipSlot . MOUNT_PLUS or slot == CardEnums . EquipSlot . MOUNT_MINUS :
			mount += 1
		if instance . has_suit ( ) :
			var suit_label : String = CardEnums . suit_label ( instance . suit )
			by_suit [ suit_label ] = int ( by_suit [ suit_label ] ) + 1
		var key := String ( definition_id )
		by_definition [ key ] = int ( by_definition . get ( key , 0 ) ) + 1
		if instance . has_suit ( ) :
			if not by_definition_suit . has ( key ) :
				by_definition_suit [ key ] = { }
			var suit_counts : Dictionary = by_definition_suit [ key ]
			var suit_key : String = CardEnums . suit_label ( instance . suit )
			suit_counts [ suit_key ] = int ( suit_counts . get ( suit_key , 0 ) ) + 1
		var face := _face_key ( key , instance . suit , instance . rank )
		by_face [ face ] = int ( by_face . get ( face , 0 ) ) + 1
	_append_count_check ( report , 'C1' , '总张数' , int ( totals . get ( 'total' , 160 ) ) , instances . size ( ) )
	_append_count_check ( report , 'C2' , '基本牌小计' , int ( totals . get ( 'basic' , 85 ) ) , int ( by_class [ CardEnums . CardClass . BASIC ] ) )
	_append_count_check ( report , 'C3' , '普通锦囊小计' , int ( totals . get ( 'instant_trick' , 43 ) ) , instant_trick )
	_append_count_check ( report , 'C4' , '延时锦囊小计' , int ( totals . get ( 'delayed_trick' , 7 ) ) , delayed_trick )
	_append_count_check ( report , 'C5' , '锦囊牌合计' , int ( totals . get ( 'trick' , 50 ) ) , instant_trick + delayed_trick )
	_append_count_check ( report , 'C6' , '武器小计' , int ( totals . get ( 'weapon' , 12 ) ) , weapon )
	_append_count_check ( report , 'C7' , '防具小计' , int ( totals . get ( 'armor' , 6 ) ) , armor )
	_append_count_check ( report , 'C8' , '坐骑小计' , int ( totals . get ( 'mount' , 7 ) ) , mount )
	_append_count_check ( report , 'C9' , '装备牌合计' , int ( totals . get ( 'equipment' , 25 ) ) , weapon + armor + mount )
	var suit_expected := int ( totals . get ( 'per_suit' , 40 ) )
	var suit_details : PackedStringArray = PackedStringArray ( )
	var suit_ok := true
	for suit_label in CardEnums . SUIT_LABELS :
		var actual_suit := int ( by_suit . get ( suit_label , 0 ) )
		suit_details . append ( '%s：期望 %d，实际 %d' % [ suit_label , suit_expected , actual_suit ] )
		if actual_suit != suit_expected :
			suit_ok = false
	report . add_check_with_details (
		'C10' , SPEC_DECK , '每种花色张数' , '各 %d' % suit_expected ,
		'黑桃 %d / 红桃 %d / 梅花 %d / 方块 %d' % [
			int ( by_suit . get ( '黑桃' , 0 ) ) , int ( by_suit . get ( '红桃' , 0 ) ) ,
			int ( by_suit . get ( '梅花' , 0 ) ) , int ( by_suit . get ( '方块' , 0 ) ) ,
		] , suit_ok , suit_details
	)
	var count_details := _counter_diff ( per_definition_expected , by_definition , '牌名' )
	report . add_check_with_details (
		'C11' , SPEC_COUNTS , '各牌名的实体牌数量' , '与 3.2–3.5 各表数量一致' ,
		'%d 个牌名不一致' % count_details . size ( ) , count_details . is_empty ( ) , count_details
	)
	report . add_check_with_details (
		'C12a' , 'A v1.6 3.8 C12（GAP-006）' , '每张实体牌的 ID 唯一' ,
		'160 个互不相同的 ID' ,
		'%d 张牌 / %d 个唯一 ID' % [ instances . size ( ) , id_seen . size ( ) ] ,
		duplicate_ids . is_empty ( ) , duplicate_ids
	)
	var grid_problems : PackedStringArray = PackedStringArray ( )
	var expected_faces := _expected_faces_from_grid ( catalog , expectation , grid_problems )
	var face_details := _face_diff ( expected_faces , by_face )
	for problem in grid_problems :
		face_details . append ( problem )
	var grid_ok : bool = face_details . is_empty ( )
	report . add_check_with_details (
		'C12b' , SPEC_GRID , '逐张牌面（牌名+花色+点数）与 3.7 一览表一致，含重复牌面数量' ,
		'160 张逐格一致，期望牌面种类 %d' % expected_faces . size ( ) ,
		'实际牌面种类 %d，差异 %d 条' % [ by_face . size ( ) , face_details . size ( ) ] ,
		grid_ok , face_details
	)
	var treasures : PackedStringArray = PackedStringArray ( )
	for instance in instances :
		if catalog . is_treasure ( instance . definition_id ) :
			treasures . append ( '实体 %d 是宝物牌' % instance . instance_id )
	report . add_check_with_details (
		'C13' , SPEC_TREASURE , '基础牌堆不含宝物牌' ,
		'0 张宝物牌' , '%d 张宝物牌' % treasures . size ( ) , treasures . is_empty ( ) , treasures
	)
	var integrity_details : PackedStringArray = PackedStringArray ( )
	integrity_details . append_array ( unknown_definitions )
	integrity_details . append_array ( invalid_faces )
	for instance in instances :
		if integrity_details . size ( ) >= DETAIL_LIMIT :
			integrity_details . append ( '……（其余问题省略，已达明细上限 %d）' % DETAIL_LIMIT )
			break
		for parse_error in instance . parse_errors :
			integrity_details . append ( '实体 %d 解析错误：%s' % [ instance . instance_id , parse_error ] )
			if integrity_details . size ( ) >= DETAIL_LIMIT :
				break
	report . add_check_with_details (
		'C14' , SPEC_DECK , '实体牌的牌名引用存在，花色与点数取值合法且可解析' ,
		'0 条问题' , '%d 条问题' % integrity_details . size ( ) ,
		integrity_details . is_empty ( ) , integrity_details
	)
	var suit_distribution_details := _nested_counter_diff (
		per_definition_suit_expected , by_definition_suit , '牌名/花色'
	)
	report . add_check_with_details (
		'C15' , SPEC_COUNTS , '各牌名在各花色上的张数' , '与 3.2–3.5 各表花色分布一致' ,
		'%d 条不一致' % suit_distribution_details . size ( ) ,
		suit_distribution_details . is_empty ( ) , suit_distribution_details
	)
	var ex_details : PackedStringArray = PackedStringArray ( )
	var ex_expected_faces := { }
	var name_index : Dictionary = catalog . display_name_index ( )
	for row in ex_faces_expected :
		if typeof ( row ) != TYPE_DICTIONARY :
			continue
		var data : Dictionary = row
		var name_text := str ( data . get ( 'name' , '' ) )
		var suit_int : int = CardEnums . suit_from_token ( str ( data . get ( 'suit' , '' ) ) )
		var rank_int : int = CardEnums . rank_from_token ( str ( data . get ( 'rank' , '' ) ) )
		if not name_index . has ( name_text ) :
			ex_details . append ( '附录 C.5 的牌名在定义表中找不到：%s' % name_text )
			continue
		var ex_definition_id := StringName ( str ( name_index [ name_text ] ) )
		var ex_face := _face_key ( String ( ex_definition_id ) , suit_int , rank_int )
		ex_expected_faces [ ex_face ] = true
		if int ( by_face . get ( ex_face , 0 ) ) < 1 :
			ex_details . append ( '缺少 EX 牌面：%s %s%s' % [
				name_text , CardEnums . suit_label ( suit_int ) , CardEnums . rank_label ( rank_int ) ,
			] )
	var ex_marked := { }
	for instance in instances :
		if str ( instance . source_set ) == 'ex' :
			var marked_face := _face_key ( String ( instance . definition_id ) , instance . suit , instance . rank )
			ex_marked [ marked_face ] = true
	if ex_marked . size ( ) != ex_expected_faces . size ( ) :
		ex_details . append ( '实际标记为 ex 的实体牌 %d 张，附录 C.5 为 %d 张' % [
			ex_marked . size ( ) , ex_expected_faces . size ( ) ,
		] )
	for marked in ex_marked . keys ( ) :
		if not ex_expected_faces . has ( marked ) :
			ex_details . append ( '标记为 ex 但不在附录 C.5 中：%s' % str ( marked ) )
	for want_face in ex_expected_faces . keys ( ) :
		if not ex_marked . has ( want_face ) :
			ex_details . append ( '附录 C.5 的牌面未被标记为 ex：%s' % str ( want_face ) )
	report . add_check_with_details (
		'C16' , SPEC_EX , '附录 C.5 的 4 张 EX 牌面齐备且来源标记一致' ,
		'%d 张 EX 牌面' % ex_expected_faces . size ( ) , '%d 张 EX 牌面' % ex_marked . size ( ) ,
		ex_details . is_empty ( ) , ex_details
	)
	return report
static func validate_test_treasures ( catalog : RefCounted , instances : Array ) -> RefCounted :
	var report : RefCounted = ValidationReportScript . new ( )
	report . title = '测试宝物数据校验'
	report . spec_reference = SPEC_TREASURE
	var not_treasure : PackedStringArray = PackedStringArray ( )
	var has_face : PackedStringArray = PackedStringArray ( )
	var bad_destination : PackedStringArray = PackedStringArray ( )
	var not_marked : PackedStringArray = PackedStringArray ( )
	for instance in instances :
		var definition_id : StringName = instance . definition_id
		var definition : RefCounted = catalog . definition ( definition_id )
		if definition == null :
			not_treasure . append ( '实体 %d 引用未定义牌名 %s' % [ instance . instance_id , String ( definition_id ) ] )
			continue
		if not definition . is_treasure ( ) :
			not_treasure . append ( '%s 不是宝物牌' % String ( definition_id ) )
		if not definition . is_test_only :
			not_marked . append ( '%s 缺少测试标记' % String ( definition_id ) )
		if instance . has_suit ( ) or instance . has_rank ( ) :
			has_face . append ( '%s 不应有花色或点数' % String ( definition_id ) )
		if definition . default_destination != CardEnums . ZoneKind . TREASURE :
			bad_destination . append ( '%s 默认置入目的地应为宝物区' % String ( definition_id ) )
	report . add_check (
		'T1' , SPEC_TREASURE , '测试宝物数量（F1 区域隔离测试用）' , '>0' , '%d' % instances . size ( ) ,
		instances . size ( ) > 0
	)
	report . add_check_with_details (
		'T2' , SPEC_TREASURE , '全部为宝物大类' , '0 条非法' , '%d 条非法' % not_treasure . size ( ) ,
		not_treasure . is_empty ( ) , not_treasure
	)
	report . add_check_with_details (
		'T3' , 'A v1.6 TR-10' , '宝物牌无花色、无点数（不以 0 伪装）' , '0 条非法' ,
		'%d 条非法' % has_face . size ( ) , has_face . is_empty ( ) , has_face
	)
	report . add_check_with_details (
		'T4' , 'A v1.6 3.6.3' , '宝物牌默认置入目的地为宝物区' , '0 条不一致' ,
		'%d 条不一致' % bad_destination . size ( ) , bad_destination . is_empty ( ) , bad_destination
	)
	report . add_check_with_details (
		'T5' , 'GAP-008 / P-003' , '测试定义带显式测试标记' , '0 条缺失' ,
		'%d 条缺失' % not_marked . size ( ) , not_marked . is_empty ( ) , not_marked
	)
	return report
static func _expected_destination ( definition : RefCounted ) -> int :
	if definition . card_class == CardEnums . CardClass . EQUIPMENT :
		return CardEnums . ZoneKind . EQUIPMENT
	if definition . card_class == CardEnums . CardClass . TREASURE :
		return CardEnums . ZoneKind . TREASURE
	if definition . is_delayed_trick ( ) :
		return CardEnums . ZoneKind . JUDGMENT
	return CardEnums . ZoneKind . DISCARD_PILE
static func _target_rule_problem ( rule : Dictionary ) -> String :
	if rule . is_empty ( ) :
		return 'target_rule 为空'
	for required_key in [ 'kind' , 'count_min' , 'count_max' , 'range' , 'requires' ] :
		if not rule . has ( required_key ) :
			return 'target_rule 缺少字段 %s' % required_key
	var kind := str ( rule . get ( 'kind' , '' ) )
	if not CardEnums . TARGET_KIND_TOKENS . has ( kind ) :
		return 'target_rule.kind 非法：%s' % kind
	var range_token := str ( rule . get ( 'range' , '' ) )
	if not CardEnums . TARGET_RANGE_TOKENS . has ( range_token ) :
		return 'target_rule.range 非法：%s' % range_token
	var requires_value : Variant = rule . get ( 'requires' , null )
	if typeof ( requires_value ) != TYPE_ARRAY :
		return 'target_rule.requires 不是数组'
	var require_list : Array = requires_value
	for token in require_list :
		if not CardEnums . TARGET_REQUIRE_TOKENS . has ( str ( token ) ) :
			return 'target_rule.requires 含未登记标签：%s' % str ( token )
	var count_min := int ( rule . get ( 'count_min' , -99 ) )
	var count_max := int ( rule . get ( 'count_max' , -99 ) )
	match kind :
		'none' :
			if count_min != 0 or count_max != 0 :
				return 'kind=none 时数量必须为 0/0'
		'self' , 'one' , 'one_other' , 'one_effect' :
			if count_min != 1 or count_max != 1 :
				return 'kind=%s 时数量必须为 1/1' % kind
		'one_or_two' :
			if count_min != 1 or count_max != 2 :
				return 'kind=one_or_two 时数量必须为 1/2'
		'all' , 'all_others' :
			if count_min != -1 or count_max != -1 :
				return 'kind=%s 时数量必须为 -1/-1（由规则决定）' % kind
	return ''
static func _append_count_check (
	report : RefCounted , check_id : String , description : String , expected : int , actual : int
) -> void :
	report . add_check (
		check_id , SPEC_DECK , description , '%d' % expected , '%d' % actual , expected == actual
	)
static func _face_key ( definition_id : String , suit : int , rank : int ) -> String :
	return '%s|%d|%d' % [ definition_id , suit , rank ]
static func _expected_faces_from_grid (
	catalog : RefCounted , expectation : Dictionary , problems : PackedStringArray
) -> Dictionary :
	var result := { }
	var grid : Variant = expectation . get ( 'per_face_grid' , null )
	if typeof ( grid ) != TYPE_DICTIONARY :
		problems . append ( '期望值缺少 per_face_grid' )
		return result
	var grid_dict : Dictionary = grid
	var index : Dictionary = catalog . display_name_index ( )
	for suit_token in grid_dict . keys ( ) :
		var suit_int : int = CardEnums . suit_from_token ( str ( suit_token ) )
		if suit_int == CardEnums . SUIT_NONE :
			problems . append ( '期望值含未知花色：%s' % str ( suit_token ) )
			continue
		var column : Variant = grid_dict [ suit_token ]
		if typeof ( column ) != TYPE_DICTIONARY :
			problems . append ( '期望值花色列不是对象：%s' % str ( suit_token ) )
			continue
		var column_dict : Dictionary = column
		for rank_token in column_dict . keys ( ) :
			var rank_int : int = CardEnums . rank_from_token ( str ( rank_token ) )
			if rank_int == CardEnums . RANK_NONE :
				problems . append ( '期望值含未知点数：%s' % str ( rank_token ) )
				continue
			var cells : Variant = column_dict [ rank_token ]
			if typeof ( cells ) != TYPE_ARRAY :
				problems . append ( '期望值格子不是数组：%s%s' % [ str ( suit_token ) , str ( rank_token ) ] )
				continue
			var cell_list : Array = cells
			for raw in cell_list :
				var name_text := _strip_ex_mark ( str ( raw ) )
				if not index . has ( name_text ) :
					problems . append ( '期望值牌名找不到定义：%s' % name_text )
					continue
				var definition_id := StringName ( str ( index [ name_text ] ) )
				var face := _face_key ( String ( definition_id ) , suit_int , rank_int )
				result [ face ] = int ( result . get ( face , 0 ) ) + 1
	return result
static func _strip_ex_mark ( token : String ) -> String :
	var name_text : String = token . strip_edges ( )
	if name_text . ends_with ( '（EX）' ) :
		return name_text . substr ( 0 , name_text . length ( ) - 4 ) . strip_edges ( )
	if name_text . ends_with ( '(EX)' ) :
		return name_text . substr ( 0 , name_text . length ( ) - 4 ) . strip_edges ( )
	return name_text
static func _counter_diff (
	expected : Dictionary , actual : Dictionary , label : String
) -> PackedStringArray :
	var details : PackedStringArray = PackedStringArray ( )
	var keys := { }
	for key in expected . keys ( ) :
		keys [ str ( key ) ] = true
	for key in actual . keys ( ) :
		keys [ str ( key ) ] = true
	var sorted_keys : Array = keys . keys ( )
	sorted_keys . sort ( )
	for key in sorted_keys :
		var want := int ( expected . get ( key , 0 ) )
		var got := int ( actual . get ( key , 0 ) )
		if want != got :
			details . append ( '%s %s：期望 %d，实际 %d' % [ label , str ( key ) , want , got ] )
			if details . size ( ) >= DETAIL_LIMIT :
				details . append ( '……（其余差异省略）' )
				break
	return details
static func _nested_counter_diff (
	expected : Dictionary , actual : Dictionary , label : String
) -> PackedStringArray :
	var details : PackedStringArray = PackedStringArray ( )
	var outer_keys := { }
	for key in expected . keys ( ) :
		outer_keys [ str ( key ) ] = true
	for key in actual . keys ( ) :
		outer_keys [ str ( key ) ] = true
	var sorted_outer : Array = outer_keys . keys ( )
	sorted_outer . sort ( )
	for outer in sorted_outer :
		var want_inner : Dictionary = { }
		var got_inner : Dictionary = { }
		var want_value : Variant = expected . get ( outer , null )
		var got_value : Variant = actual . get ( outer , null )
		if typeof ( want_value ) == TYPE_DICTIONARY :
			want_inner = want_value
		if typeof ( got_value ) == TYPE_DICTIONARY :
			got_inner = got_value
		var inner_keys := { }
		for key in want_inner . keys ( ) :
			inner_keys [ str ( key ) ] = true
		for key in got_inner . keys ( ) :
			inner_keys [ str ( key ) ] = true
		var sorted_inner : Array = inner_keys . keys ( )
		sorted_inner . sort ( )
		for inner in sorted_inner :
			var want := int ( want_inner . get ( inner , 0 ) )
			var got := int ( got_inner . get ( inner , 0 ) )
			if want != got :
				details . append ( '%s %s/%s：期望 %d，实际 %d' % [ label , str ( outer ) , str ( inner ) , want , got ] )
				if details . size ( ) >= DETAIL_LIMIT :
					details . append ( '……（其余差异省略）' )
					return details
	return details
static func _face_diff ( expected : Dictionary , actual : Dictionary ) -> PackedStringArray :
	var details : PackedStringArray = PackedStringArray ( )
	var keys := { }
	for key in expected . keys ( ) :
		keys [ str ( key ) ] = true
	for key in actual . keys ( ) :
		keys [ str ( key ) ] = true
	var sorted_keys : Array = keys . keys ( )
	sorted_keys . sort ( )
	for key in sorted_keys :
		var want := int ( expected . get ( key , 0 ) )
		var got := int ( actual . get ( key , 0 ) )
		if want != got :
			details . append ( '牌面 %s：期望 %d 张，实际 %d 张' % [ str ( key ) , want , got ] )
			if details . size ( ) >= DETAIL_LIMIT :
				details . append ( '……（其余差异省略）' )
				break
	return details
