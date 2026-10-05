extends RefCounted
const PATH := "res://data/heroes/ui_test_pool.json"
const RngService = preload("res://src/rules/randomness/rng_service.gd")
static var _rows: Array = []

static func all() -> Array:
	if not _rows.is_empty(): return _rows.duplicate(true)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary or not data.get("test_only", false): return []
	_rows = data.get("heroes", []).duplicate(true)
	return _rows.duplicate(true)

static func find(id: String) -> Dictionary:
	for hero in all():
		if hero.hero_id == id: return hero
	return {}

static func shuffled(seed_value: int) -> Array:
	var rows := all()
	var random := RngService.new()
	# UI-only sampling stream; never touches the session RNG or global shuffle.
	random.initialize(seed_value ^ 0x5A71C3)
	random.shuffle_in_place(rows)
	return rows
