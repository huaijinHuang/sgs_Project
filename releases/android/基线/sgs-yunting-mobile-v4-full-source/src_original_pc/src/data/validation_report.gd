extends RefCounted
var title : String = ''
var spec_reference : String = ''
var checks : Array = [ ]
func add_check (
	check_id : String ,
	spec : String ,
	description : String ,
	expected : String ,
	actual : String ,
	passed : bool
) -> void :
	add_check_with_details ( check_id , spec , description , expected , actual , passed , PackedStringArray ( ) )
func add_check_with_details (
	check_id : String ,
	spec : String ,
	description : String ,
	expected : String ,
	actual : String ,
	passed : bool ,
	details : PackedStringArray
) -> void :
	checks . append ( {
		'id' : check_id ,
		'spec' : spec ,
		'description' : description ,
		'expected' : expected ,
		'actual' : actual ,
		'passed' : passed ,
		'details' : details ,
	} )
func passed ( ) -> bool :
	return checks . size ( ) > 0 and fail_count ( ) == 0
func pass_count ( ) -> int :
	var count := 0
	for check in checks :
		if check [ 'passed' ] :
			count += 1
	return count
func fail_count ( ) -> int :
	var count := 0
	for check in checks :
		if not check [ 'passed' ] :
			count += 1
	return count
func failure_summary ( ) -> PackedStringArray :
	var lines := PackedStringArray ( )
	for check in checks :
		if not check [ 'passed' ] :
			lines . append ( '[%s] %s：期望 %s，实际 %s' % [
				check [ 'id' ] , check [ 'description' ] , check [ 'expected' ] , check [ 'actual' ] ,
			] )
	return lines
func check_by_id ( check_id : String ) -> Dictionary :
	for check in checks :
		if check [ 'id' ] == check_id :
			return check
	return { }
func to_markdown ( ) -> String :
	var lines := PackedStringArray ( )
	lines . append ( '# %s' % title )
	lines . append ( '' )
	if spec_reference != '' :
		lines . append ( '依据：%s' % spec_reference )
		lines . append ( '' )
	lines . append ( '- 校验项：%d' % checks . size ( ) )
	lines . append ( '- 通过：%d' % pass_count ( ) )
	lines . append ( '- 失败：%d' % fail_count ( ) )
	lines . append ( '- 结论：%s' % ( '通过' if passed ( ) else '不通过' ) )
	lines . append ( '' )
	lines . append ( '| 编号 | 依据 | 校验项 | 期望 | 实际 | 结果 |' )
	lines . append ( '|---|---|---|---|---|---|' )
	for check in checks :
		lines . append ( '| %s | %s | %s | %s | %s | %s |' % [
			check [ 'id' ] ,
			check [ 'spec' ] ,
			check [ 'description' ] ,
			check [ 'expected' ] ,
			check [ 'actual' ] ,
			'通过' if check [ 'passed' ] else '**失败**' ,
		] )
	var detail_lines := PackedStringArray ( )
	for check in checks :
		var details : PackedStringArray = check [ 'details' ]
		if details . size ( ) > 0 :
			detail_lines . append ( '### %s 明细' % check [ 'id' ] )
			detail_lines . append ( '' )
			for line in details :
				detail_lines . append ( '- %s' % line )
			detail_lines . append ( '' )
	if detail_lines . size ( ) > 0 :
		lines . append ( '' )
		lines . append ( '## 明细' )
		lines . append ( '' )
		for line in detail_lines :
			lines . append ( line )
	return '\n' . join ( lines ) + '\n'
