extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")

func _initialize() -> void:
	var r = Fixture.new_runner(720007, 8, 8, "new_easy", "baseline_normal")
	for p in r.session.state.players.values():
		print("Seat %d: hero=%s max_hp=%d faction=%s" % [p.seat_id, p.hero_id, p.max_health, p.faction_id])
	for count in range(1, 1250):
		r.tick()
		var p4 = r.session.state.players.get(4)
		if count >= 1230 and count <= 1240:
			print("Tick %d: p4.alive=%s p4.health=%d cards=%s" % [count, p4.alive, p4.health, r.session.zones.all_character_cards(4)])
			var ev = r.session.journal.events[-1] if not r.session.journal.events.is_empty() else {}
			print("  last ev: ", ev.get("type"), " payload: ", ev.get("payload"))
	r.close()
	quit(0)
