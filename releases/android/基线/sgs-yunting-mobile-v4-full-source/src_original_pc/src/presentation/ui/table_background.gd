extends RefCounted
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
const DEFAULT_PATH := 'user://appearance/table_background.png'
const EXTENSIONS := [ 'png' , 'jpg' , 'jpeg' , 'webp' , 'bmp' ]
const MAX_TEXTURE_EDGE := 4096
var storage_path : String
var texture : ImageTexture
var message : String = ''
var dimming : float = Visuals . DEFAULT_DIMMING
func _init ( path : String = DEFAULT_PATH ) -> void :
	storage_path = path
func load_saved ( ) -> void :
	texture = null
	message = ''
	dimming = Visuals . DEFAULT_DIMMING
	var preferences := ConfigFile . new ( )
	if preferences . load ( storage_path + '.cfg' ) == OK :
		var value : Variant = preferences . get_value ( 'background' , 'dimming' , dimming )
		if ( value is float or value is int ) and is_finite ( float ( value ) ) :
			dimming = clampf ( float ( value ) , 0.0 , 0.65 )
	if not FileAccess . file_exists ( storage_path ) : return
	var image := Image . new ( )
	if image . load ( storage_path ) != OK or image . is_empty ( ) :
		message = '已保存的背景无法读取，请重新上传图片或恢复默认。'
		return
	_prepare_image ( image )
	texture = ImageTexture . create_from_image ( image )
func set_dimming ( value : float ) -> bool :
	if not is_finite ( value ) : return false
	var next := clampf ( value , 0.0 , 0.65 )
	var destination := ProjectSettings . globalize_path ( storage_path + '.cfg' )
	if DirAccess . make_dir_recursive_absolute ( destination . get_base_dir ( ) ) != OK :
		message = '无法保存背景明暗，请检查游戏数据目录的写入权限。'
		return false
	var preferences := ConfigFile . new ( )
	preferences . set_value ( 'background' , 'dimming' , next )
	var temporary := destination + '.tmp'
	if preferences . save ( temporary ) != OK or DirAccess . rename_absolute ( temporary , destination ) != OK :
		_remove_temporary ( temporary )
		message = '背景明暗保存失败，已保留原设置。'
		return false
	dimming = next
	message = '背景明暗已保存。'
	return true
func import_image ( path : String ) -> bool :
	message = ''
	if path . get_extension ( ) . to_lower ( ) not in EXTENSIONS :
		message = '请选择 PNG、JPG、JPEG、WebP 或 BMP 图片。'
		return false
	if not FileAccess . file_exists ( path ) :
		message = '图片不存在或无法访问，请重新选择。'
		return false
	var image := Image . new ( )
	if image . load ( path ) != OK or image . is_empty ( ) :
		message = '无法读取这张图片，请选择有效的图片文件。'
		return false
	_prepare_image ( image )
	var destination := ProjectSettings . globalize_path ( storage_path )
	if DirAccess . make_dir_recursive_absolute ( destination . get_base_dir ( ) ) != OK :
		message = '无法保存背景，请检查游戏数据目录的写入权限。'
		return false
	var temporary := destination + '.tmp.png'
	if image . save_png ( temporary ) != OK :
		_remove_temporary ( temporary )
		message = '背景保存失败，原背景已保留。'
		return false
	if DirAccess . rename_absolute ( temporary , destination ) != OK :
		_remove_temporary ( temporary )
		message = '背景保存失败，原背景已保留。'
		return false
	texture = ImageTexture . create_from_image ( image )
	message = '背景已应用并保存。'
	return true
func restore_default ( ) -> bool :
	if FileAccess . file_exists ( storage_path ) :
		if DirAccess . remove_absolute ( ProjectSettings . globalize_path ( storage_path ) ) != OK :
			message = '无法移除已保存的背景，请检查游戏数据目录的写入权限。'
			return false
	texture = null
	message = '已恢复默认背景。'
	return true
func _prepare_image ( image : Image ) -> void :
	image . convert ( Image . FORMAT_RGBA8 )
	var longest := maxi ( image . get_width ( ) , image . get_height ( ) )
	if longest > MAX_TEXTURE_EDGE :
		var scale := float ( MAX_TEXTURE_EDGE ) / longest
		image . resize ( maxi ( 1 , roundi ( image . get_width ( ) * scale ) ) ,
			maxi ( 1 , roundi ( image . get_height ( ) * scale ) ) , Image . INTERPOLATE_LANCZOS )
func _remove_temporary ( path : String ) -> void :
	if FileAccess . file_exists ( path ) : DirAccess . remove_absolute ( path )
