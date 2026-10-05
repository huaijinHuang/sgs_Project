extends RefCounted
const Codec = preload("res://src/rules/records/canonical_codec.gd")
const Legacy = preload("res://tests/fixtures/f6_legacy_canonical_codec.gd")
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_serialization_optimization")
	ctx.begin_test("legacy bytes preserve mixed typed keys escaping unicode and 64-bit integers")
	var source := {"10": 9223372036854775807, 10: -9223372036854775807 - 1,
		2: {"换行\n引号\"": [null, true, false, 0.25, &"魏", "\\"]}, "2": [], "": {}}
	var reversed := {}
	var keys: Array = source.keys()
	keys.reverse()
	for key in keys: reversed[key] = source[key]
	ctx.eq(JSON.stringify(Codec.encode(source)), JSON.stringify(Legacy.encode(source)), "legacy byte equality")
	ctx.eq(Codec.digest(source), Legacy.digest(source), "legacy digest equality")
	ctx.eq(Codec.digest(reversed), Legacy.digest(source), "dictionary insertion order independent")
	var decoded := Codec.decode(Codec.encode(source))
	ctx.check(decoded.ok, "mixed key roundtrip")
	if decoded.ok:
		ctx.eq(decoded.value[10], source[10], "integer key and minimum int64 retained")
		ctx.eq(decoded.value["10"], source["10"], "string key and maximum int64 retained")
	ctx.end_test()

	ctx.begin_test("real waiting snapshot matches frozen encoder and subsequent mutations are not cached")
	var runner: RefCounted = Fixture.new_runner(680001, 8, "hard")
	ctx.check(runner != null, "ordinary game setup")
	if runner != null:
		ctx.eq(runner.tick().status, "ACCEPTED", "first real input")
		var original := Full.export_session(runner.session)
		ctx.eq(JSON.stringify(Codec.encode(original)), JSON.stringify(Legacy.encode(original)), "real snapshot bytes")
		var before := Codec.digest(original)
		ctx.eq(before, Legacy.digest(original), "real snapshot digest")
		original.kernel.processed_inputs.append({"sentinel": "mutation after first digest"})
		ctx.check(Codec.digest(original) != before, "no stale cross-call cache")
		ctx.eq(Codec.digest(original), Legacy.digest(original), "mutated nested digest")
		runner.close()
	ctx.end_test()

	ctx.begin_test("terminal seal reuse yields authoritative three hashes and profiling cannot alter a game")
	var first: RefCounted = Fixture.new_runner(650000, 5, "easy")
	var profiled: RefCounted = Fixture.new_runner(650000, 5, "easy")
	profiled.profiling_enabled = true
	var plain := Lab.run(first)
	var measured := Lab.run(profiled)
	ctx.check(plain.ok and measured.ok, "both complete strict games")
	ctx.eq(plain.summaries, Full.summaries(first.session), "reused seal matches fresh authoritative hashes")
	ctx.eq(measured.summaries, plain.summaries, "profiling on/off hashes")
	ctx.eq(profiled.registry.snapshot(), first.registry.snapshot(), "same controller state")
	ctx.eq(profiled.session.journal.to_lines(), first.session.journal.to_lines(), "same complete event lines")
	ctx.check(measured.has("profile_us") and not plain.has("profile_us"), "profiling opt-in diagnostics only")
	ctx.check(not first.snapshot().has("profile_us"), "profiling excluded from runner snapshot")
	first.close()
	profiled.close()
	ctx.end_test()
