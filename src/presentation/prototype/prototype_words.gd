extends RefCounted
## TC-12: player-facing prototype copy is kept outside code.
static var _texts: Dictionary = {}
static var _options: Dictionary = {}

static func text(key: String) -> String:
	_load()
	return str(_texts.get(key, key))

static func option(value: Variant) -> String:
	_load()
	var key := str(value)
	# Some requests already supply player-facing text, such as the named seat in 三公.
	return str(_options.get(key, key))

static func _load() -> void:
	if _texts.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/text/prototype_text_zh.json"))
		if data is Dictionary:
			_texts = data.get("texts", {})
			_options = data.get("options", {})
