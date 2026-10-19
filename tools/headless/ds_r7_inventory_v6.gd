## Diagnostic: run N full games with every seat using the instrumented live strategy,
## then dump a decision inventory (JSONL + aggregate summary) for analysis.
## Usage: godot --headless --path <root> --script res://tools/headless/ds_r7_inventory.gd -- <out_jsonl> <seats:seed,...>
extends SceneTree

const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const InventoryAI = preload("res://tools/headless/ds_r7_inventory_ai_v6.gd")
const DifficultyAI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: <out_jsonl> <seats:seed[,seats:seed...]>")
		quit(1)
		return
	var out_path := ProjectSettings.globalize_path(str(args[0]))
	var specs: Array = []
	for token in str(args[1]).split(","):
		var parts := token.split(":")
		specs.append({"seats": int(parts[0]), "seed": int(parts[1])})
	var difficulty := "hard"
	if args.size() >= 3: difficulty = str(args[2])
	var rows: Array = []
	var game_rows: Array = []
	for spec in specs:
		var r := _run_game(int(spec.seats), int(spec.seed), difficulty)
		if not r.get("ok", false):
			print("GAME FAILED seats=%d seed=%d err=%s" % [int(spec.seats), int(spec.seed), str(r.get("error", ""))])
			continue
		rows.append_array(r.get("rows", []))
		game_rows.append(r.get("game", {}))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		for row in rows: f.store_line(JSON.stringify(row))
		f.close()
	var agg := _aggregate(rows, game_rows)
	print("INVENTORY decisions=%d games=%d" % [rows.size(), game_rows.size()])
	print(JSON.stringify(agg, "\t"))
	quit(0)

func _run_game(seats: int, seed_value: int, difficulty: String) -> Dictionary:
	var rows := Pool.shuffled(seed_value, true)
	if rows.size() < seats: return {"ok": false, "error": "POOL_TOO_SMALL"}
	var runner := Runner.new()
	runner.writer = Compact.new()
	var session := Session.new()
	var heroes: Array = []
	for seat in range(1, seats + 1):
		var h: Dictionary = rows[seat - 1]
		heroes.append({"seat_id": seat, "hero_id": h.hero_id, "label": h.label, "max_health": h.max_health,
			"faction_id": h.get("faction_id", ""), "gender": h.get("gender", 0)})
	var catalog: RefCounted = load("res://src/data/hero_catalog.gd").new()
	catalog.load_default()
	var originals: Array = []
	var tests: Array = []
	for row in heroes:
		if catalog.find(str(row.hero_id)).is_empty(): tests.append(row)
		else: originals.append({"seat_id": row.seat_id, "hero_id": row.hero_id})
	if not session.create_default_test_f2_session(seed_value, seats, StringName("classic_identity_%d" % seats), {"test_heroes": tests, "original_heroes": originals}):
		session.close()
		return {"ok": false, "error": "SESSION_CREATE_FAILED"}
	var controllers: Array = []
	for seat in session.state.seat_id_list():
		var ai := InventoryAI.new()
		ai.configure(difficulty)
		runner.registry.register(int(seat), ai)
		controllers.append(ai)
	runner.attach(session)
	var result := Lab.run(runner, 12000)
	var all_rows: Array = []
	for ai in controllers: all_rows.append_array(ai.log_rows)
	var participants: Array = []
	for p in result.get("participants", []):
		participants.append({"seat": int(p.seat), "identity": str(p.identity), "camp": str(p.camp)})
	if runner != null: runner.close()
	return {"ok": bool(result.get("ok", false)), "error": str(result.get("error", "")), "rows": all_rows,
		"game": {"seats": seats, "seed": seed_value, "ticks": int(result.get("ticks", 0)),
			"turns": int(result.get("turns", 0)), "winning_camp": str(result.get("victory", {}).get("winning_camp", "")),
			"participants": participants}}

func _aggregate(rows: Array, games: Array) -> Dictionary:
	var by_kind := {}
	var by_reason := {}
	var option_default_reasons := {}
	var attack_buckets := {"enemy": 0, "neutral": 0, "friend": 0}
	var decisions := rows.size()
	var attacks_on_neutral := 0
	var attacks_on_protected := 0
	var attacks_zero_damage := 0
	var wine_uses := 0
	var tao_at_full_hp := 0
	var pass_chosen := 0
	var passed_over_attack := 0
	var pass_by_identity := {}
	var neutral_attack_by_identity := {}
	for row in rows:
		var kind := str(row.get("kind", ""))
		by_kind[kind] = int(by_kind.get(kind, 0)) + 1
		var reason := str(row.get("reason", ""))
		if reason != "": by_reason[reason] = int(by_reason.get(reason, 0)) + 1
		if bool(row.get("is_default_first", false)):
			option_default_reasons[reason] = int(option_default_reasons.get(reason, 0)) + 1
		var ident := str(row.get("own_identity", ""))
		if bool(row.get("is_pass", false)):
			pass_chosen += 1
			pass_by_identity[ident] = int(pass_by_identity.get(ident, 0)) + 1
		if bool(row.get("passed_over_attack", false)): passed_over_attack += 1
		if bool(row.get("is_wine", false)): wine_uses += 1
		if bool(row.get("is_tao", false)) and int(row.get("own_hp", 0)) >= 4: tao_at_full_hp += 1
		if bool(row.get("attack", false)):
			var buckets: Array = row.get("target_buckets", [])
			for b in buckets:
				attack_buckets[str(b)] = int(attack_buckets.get(str(b), 0)) + 1
			if buckets.has("neutral"):
				attacks_on_neutral += 1
				neutral_attack_by_identity[ident] = int(neutral_attack_by_identity.get(ident, 0)) + 1
			if bool(row.get("protected_hit", false)): attacks_on_protected += 1
			if bool(row.get("zero_damage_hit", false)): attacks_zero_damage += 1
	return {"decisions": decisions, "games": games.size(), "by_kind": by_kind, "by_reason": by_reason,
		"option_default_reasons": option_default_reasons, "attack_target_buckets": attack_buckets,
		"attacks_on_neutral": attacks_on_neutral, "attacks_on_protected": attacks_on_protected,
		"attacks_zero_damage": attacks_zero_damage, "wine_uses": wine_uses, "tao_at_full_hp": tao_at_full_hp,
		"pass_chosen": pass_chosen, "passed_over_attack": passed_over_attack,
		"pass_by_identity": pass_by_identity, "neutral_attack_by_identity": neutral_attack_by_identity,
		"games_detail": games}

