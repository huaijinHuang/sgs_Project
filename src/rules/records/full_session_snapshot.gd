extends RefCounted
const RuleSnapshot = preload("res://src/rules/state/session_snapshot.gd")
const Graph = preload("res://src/rules/records/runtime_graph_codec.gd")
const Frames = preload("res://src/rules/settlement/frame_codec_registry.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Victory = preload("res://src/rules/victory/victory_result.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Content = preload("res://src/data/content_loader.gd")
const Fengjiuge = preload("res://src/rules/skills/fengjiuge_rules.gd")
const Wushuai = preload("res://src/rules/skills/wushuai_rules.gd")
const Cards = preload("res://src/data/card_enums.gd")
const SCHEMA := "f4b-session-1"
const LEGACY_CONTENT_FILES := ["res://data/cards/card_definitions.json", "res://data/cards/basic_deck_160.json", "res://data/text/card_text_zh.json", "res://tests/fixtures/treasure_test_cards.json"]
const CONTENT_FILES := LEGACY_CONTENT_FILES + ["res://data/cards/fairy_outside_cards.json", "res://data/heroes/original_catalog.json"]
const PHYSICAL_SHANG_CATALOG_SHA := "f580499eddac9624e2e2f21246184ad8b19d3aef388c4d7e448fe3081084cae6"
const PRE_HONGLIAN_CATALOG_SHAS := ["885cff3a7793fa550594bf493318e656fca6701728d73921d6bbd89180dd32fe", "54126d1d2050465002a717ee19ad7ce1c5d5736d01dae7edc3e1d0a8cde37811"]
const PRE_QIHAI_CATALOG_SHAS := ["d4c563bbf8aca2beab966ebd5daded177dd693200d8927ff7699be1debdfc907", "e7060e3dccf18f7d2332a57360111ea5610542bb19d0321b810b62cdbf6d449e"]
const MOBILE_V5_CATALOG_SHA := "b8a08e6279e92798bc408e098d3007e01619ccf8e9df5d59e6008ecc25c23c57"
const OPTIONAL_HU_CATALOG_SHAS := ["ac39ab9df30611e399f1615b947e45ea947767b829d07453701cdc60b3df3833", "1ec1818c592138269cf358b9fa5d59ae720a21c38e89d0e240a70a13c01777a6"]
const PRE_WUSHUANG_DUEL_CATALOG_SHAS := ["8a53365940d7516974e5e6b6dcf7712606656a08922753466c3c1ec25edfbf69", "f29c96a57265d554743c0efc462ce7ff1fa018215593e18ea7b283d44fafe656"]
const PRE_JUEJI_VICTORY_CATALOG_SHAS := ["0b87f8ccfd885fe7ab38970f890931f22b75c8314f3689f18d7842f3e77ee469", "3bd81573a6134cdb5bdfd5c07ebd4c975ac115368a9248b6264176c59fd4e63c"]
const PRE_DUZUN_AWAKENING_CATALOG_SHAS := ["0452cbbeacfdf03d30a1eabef4abaf835902e143470031499c69d2e6c1840905", "780836268cbc1fc8c9c279b71e6bde77f6c3fd233bdfa4d94368fa88506db903"]

const PRE_WUSHUAI_CATALOG_SHAS := ["225425a6727e6a9c0f80be56150276697d510e1639e867d9b8d0978e7f2cd2c4", "053c4fd382cd45c335254a70ef1680d9398db55e8fd76c3432fdc424731325b6"]
const PRE_WUSHUAI_CARDS_SHAS := ["68534d0ab2c46b6c13516f625790ae6f01dee7349f62be83586387d122e1455b", "dc873d142a872a2d47ca3765b4fcda3570d16abe1782492b3d5cae63378b3b67"]
const PRE_YIZHI_DISCARD_CATALOG_SHAS := ["aa30caa51d7f4f8e572db6f91ae3ec47e095480d393250504dc4d4f7f23aecd1", "3312b91d24e7034b2592cbbfdf3553363c92c6db456770c34aaf30b80a93ac26"]
const YIZHI_EXPANDED_TEXT_CATALOG_SHAS := ["cab47c2e797006538e6fc60bee68f19503a2e7ba6d76f6ae531db27d0e47ab55", "cf19dc738dc6cc0dc5986d5da771ce76e83e185f42687a75564cfb84f83503f4"]
const PRE_FIXED_PALACE_CATALOG_SHAS := ["c527ad79166f97d15a15de13bfa90b79abadc1ebf36b7cb2ac1d2416053d91d3", "67151e1f342abdfaf146d151c295292def82c13b576d139ed2c122bdc65e7b2d"]
const PRE_ANXU_DISCARD_CATALOG_SHAS := ["128117bc4647770a8c57cec942aff92883c1e91f76f644ee7b4e982abdf6682e", "7ec48407b171fbac5122f0f21883a8842a1956b71b9fb714dd104adfeb1cf661"]
const PRE_YAOWEI_STACKING_CATALOG_SHAS := ["7795874d68880e38d2183e2e4d1abf75fdb09b52fed87019c3b42c62ee217685", "2ca76970449e93c5cbd9401671c66422b39b84e883f81cb4dc57967e8b4a86af"]
const PRE_RUMENG_TREASURE_CATALOG_SHAS := ["111e2d9f6e1a37d81cb8af5ff9bcc4218cfe1991ed534ae2ed57e45639557c3d", "0b1274e79c6ac3999d4c31bd241732b267080dc4fd94aab4668604a0db69a35e"]
const PRE_FENGJIUGE_CATALOG_SHAS := ["5f641fb932cc2bf41d458c2683d54b8f97f1696297ee8f73680f9b8c74593ca1", "515b046efa9511767e920cb7e9674ffdf488983a1a785392b0847d92cc992748"]

const ZERO_LEVEL_MINGGE_CATALOG_SHAS := ["06f18ebe4c30d8f40e94a302ae651901bc7decc0d78f2dc268536c2f255f0eea", "459503171bb7a7cee6abb81cfdfafe5ce4d8d30afb7265453286b062e070a026"]

const PRE_HUDAO_DRAW_ONLY_CATALOG_SHAS := ["2b3b55399ca9096a53ed6ac197f51a4e8eb36bf0c079728ad385e6035b7d828d", "aa28dc5cc4f71c541f9a3ef0293b2bb666a81a7d51d7ed5ea1d695178d25edc7"]

const PRE_MINGGE_IDENTITY_CATALOG_SHAS := ["91f60e4bc9065b3c6c7e8eaf70fb0a3377fe948b9fe0bc934005f21ee1b248b2", "597f1ed440279d9636ad1230510717bd73c45ddd5d4c4bdedcfa3cd4c01f2ab5"]

const PRE_MINGJIA_MIN_HEALTH_CATALOG_SHAS := ["382d1e03f7fe9326e07ac12834e4c3c9cb4394415816f8c00d78ef3f996efea7", "1bf552b54fb2097d315e5dffb64c7236e31dc4bda93e31581452b25ac3ffb5ca"]

const PRE_XUNJI_CHARGE_CATALOG_SHAS := ["f588e0b4cb5f3471d3c3ad91e4090d327672130042f0d032382740ff464ed77a", "0579d02dee6bd2fa7c0be7e3d370f2c5fb85feac2e89d640a54e6aa51b781e61"]

const PRE_PRIVATE_TIANMING_CATALOG_SHAS := ["350f6f640cab95bbf602d1fd92bc8f94dc1557cccdc45cd29f91a1b166347399", "98f3d709007d186680e0466e209992e2cf02e460794d88d6a3d591351ce24271"]

const PRE_XUNJI_PREPARE_CATALOG_SHAS := ["6b26a9e21290dd9c907ba2f641de38988780ac86e972c1dfa942ef3faf4bcee7", "b5c5e203f657b8799d0e09ca5e403680412584fc12515ecd836a218b9b57d68c"]

const PRE_MINGGE_SWAP_CATALOG_SHAS := ["7f2ee1f0b82c8f18b325c7d253875756013adbbe29fadaf089f500e23953f994", "5cb7ed1cff3ada8cdb7c7f4f661aca66edae3fb84ab59fe6ba761752c1238acc"]

static func content_fingerprint() -> Dictionary:
	var result := {}
	for path in CONTENT_FILES: result[path] = FileAccess.get_sha256(path)
	return result

static func export_session(session: RefCounted, recorded_fingerprint: Dictionary = {}) -> Dictionary:
	var codec := Graph.new()
	var fingerprint := content_fingerprint() if recorded_fingerprint.is_empty() else recorded_fingerprint.duplicate()
	return {"schema": SCHEMA, "content_fingerprint": fingerprint,
		"rule": RuleSnapshot.export(session), "runtime": codec.export_graph(session.state.frames),
		"kernel": {"finished": session.kernel.finished, "pending_next_turn_from_seat": session.kernel.pending_next_turn_from_seat,
			"active_scope_id": session.kernel.active_scope_id(), "processed_inputs": session.kernel.accepted_inputs()},
		"victory": session.state.victory.to_dict() if session.state.victory != null else {}}

## Replay uses the record's fingerprint after restore has validated its compatibility.
static func summaries(session: RefCounted, recorded_fingerprint: Dictionary = {}) -> Dictionary:
	var value := export_session(session, recorded_fingerprint)
	var events: Array = value.rule.journal_events
	value.rule.erase("journal_events")
	return {"state": Canonical.digest(value), "events": Canonical.digest(events), "inputs": Canonical.digest(session.kernel.accepted_inputs())}

static func restore(snapshot: Dictionary, for_replay: bool = false) -> Dictionary:
	if snapshot.get("schema") != SCHEMA: return _fail("Unsupported full snapshot schema")
	snapshot = _upgrade_shang_marks(snapshot)
	if not _fingerprint_matches(snapshot): return _fail("Content fingerprint mismatch")
	if not snapshot.get("rule") is Dictionary or not snapshot.get("runtime") is Dictionary or not snapshot.get("kernel") is Dictionary or not snapshot.get("victory") is Dictionary: return _fail("Invalid snapshot sections")
	var shape_error := _preflight(snapshot.rule)
	if shape_error != "": return _fail(shape_error)
	if not _typed_fields(snapshot.kernel, {"finished": false, "pending_next_turn_from_seat": 0, "active_scope_id": 0, "processed_inputs": []}): return _fail("Invalid kernel runtime")
	if not snapshot.victory.is_empty() and not _typed_fields(snapshot.victory, Victory.new().to_dict()): return _fail("Invalid victory values")
	var original_rule: Dictionary = snapshot.rule
	var rule: Dictionary = original_rule.duplicate(true)
	if snapshot.content_fingerprint.get(Content.FAIRY_CARDS_PATH) in PRE_WUSHUAI_CARDS_SHAS and rule.cards.has("10001"):
		var supply := "zone:out_of_game:fairy_supply"
		if not rule.zones.has(supply): return _fail("Missing outside supply")
		for card in Content.load_card_instances(Content.FAIRY_CARDS_PATH, []):
			if card.instance_id not in [10011, 10012]: continue
			var row: Dictionary = card.to_dict()
			row.erase("instance_id")
			row.current_zone_id = supply
			rule.cards[str(card.instance_id)] = row
			rule.zones[supply].card_ids.append(card.instance_id)
	var refresh_duzun_actions := false
	var saved_round: Variant = rule.get("story_runtime", {}).get("round", 0)
	var catalog_path := "res://data/heroes/original_catalog.json"
	var migrated_mingge_seat := -1
	var catalog_sha: String = snapshot.content_fingerprint.get(catalog_path, "")
	var before_fixed_palace := catalog_sha != FileAccess.get_sha256(catalog_path)
	var expanded_yizhi := not before_fixed_palace or catalog_sha in YIZHI_EXPANDED_TEXT_CATALOG_SHAS + PRE_FIXED_PALACE_CATALOG_SHAS
	var before_anxu_discard := catalog_sha in PRE_ANXU_DISCARD_CATALOG_SHAS
	var before_yaowei_stacking := before_anxu_discard or catalog_sha in PRE_YAOWEI_STACKING_CATALOG_SHAS
	var before_rumeng_treasure_fix := before_yaowei_stacking or catalog_sha in PRE_RUMENG_TREASURE_CATALOG_SHAS
	var older_catalog := not before_rumeng_treasure_fix and catalog_sha not in PRE_YIZHI_DISCARD_CATALOG_SHAS and not expanded_yizhi
	var migrated_rumeng_seat := -1
	if before_rumeng_treasure_fix and not for_replay:
		migrated_rumeng_seat = _migrate_rumeng_treasure(rule)
	var migrated_identity := _upgrade_mingge_identity(rule) if older_catalog else {}
	if older_catalog:
		_migrate_xunji_capacity(rule)
	if snapshot.content_fingerprint.get(catalog_path) in ZERO_LEVEL_MINGGE_CATALOG_SHAS:
		for player in rule.players.values():
			var hero_runtime: Dictionary = player.get("hero_runtime", {})
			var grade: Variant = hero_runtime.get("mingge_level")
			if player.get("hero_id") == "fengjiuge" and grade is int and grade == 0:
				hero_runtime["mingge_level"] = 1
				migrated_mingge_seat = int(player.seat_id)
	if saved_round is int and saved_round < 10 and older_catalog:
		for player in rule.players.values():
			var hero_runtime: Dictionary = player.get("hero_runtime", {})
			if player.get("hero_id") != "honglian_mozun" and hero_runtime.get("contract_skill_id") != "duzun": continue
			if hero_runtime.get("skills") is Array and hero_runtime.skills.has("duzun"):
				hero_runtime.skills.erase("duzun")
				refresh_duzun_actions = true
	if not rule.get("frames") is Array: return _fail("Invalid frame records")
	for frame in rule.frames:
		if not frame is Dictionary: return _fail("Invalid frame record")
		frame["dropped_live_local_keys"] = [] # objects restored independently below, never guessed
	var outcome := RuleSnapshot.import_snapshot(rule, not snapshot.victory.is_empty())
	if not outcome.ok: return _fail("Rule snapshot rejected: " + str(outcome.problems))
	var session: RefCounted = outcome.session
	# 旧回放沿用录制时的吴帅规则。
	session.kernel.wushuai.legacy_yizhi = for_replay and not expanded_yizhi
	session.kernel.wushuai.legacy_anxu = for_replay and before_anxu_discard
	session.kernel.wushuai.legacy_yaowei_wine = for_replay and before_yaowei_stacking
	session.kernel.wushuai.legacy_rumeng_treasures = for_replay and before_rumeng_treasure_fix
	session.kernel.wushuai.legacy_movable_palace = for_replay and before_fixed_palace
	# Card identity is immutable content; a matching file fingerprint does not justify altered entities.
	var immutable := _immutable_cards(session.state.is_test_session, session.state.cards.has(10001), Modes.is_contract_mode(session.state.mode_id))
	for key in original_rule.cards:
		var row: Dictionary = original_rule.cards[key]
		if not immutable.has(int(key)):
			session.close()
			return _fail("Unknown content entity")
		for field in ["definition_id", "suit", "rank", "source_set"]:
			if row.get(field) != immutable[int(key)].get(field):
				session.close()
				return _fail("Immutable card content changed")
	var graph := Graph.new()
	var rebuilt := graph.restore_graph(snapshot.runtime, session.kernel)
	if not rebuilt.ok:
		session.close()
		return _fail(rebuilt.error)
	if Canonical.digest(graph.export_graph(rebuilt.frames)) != Canonical.digest(snapshot.runtime):
		session.close()
		return _fail("Runtime graph canonical mismatch")
	if rebuilt.frames.size() != original_rule.frames.size():
		session.close()
		return _fail("Runtime stack size mismatch")
	for index in range(rebuilt.frames.size()):
		if Canonical.digest(Frames.serialize(rebuilt.frames[index])) != Canonical.digest(original_rule.frames[index]):
			session.close()
			return _fail("Runtime and rule frame conflict")
	session.state.frames = rebuilt.frames
	var runtime: Dictionary = snapshot.kernel
	if not runtime.get("finished") is bool or not runtime.get("pending_next_turn_from_seat") is int or not runtime.get("active_scope_id") is int or not runtime.get("processed_inputs") is Array:
		session.close()
		return _fail("Invalid kernel runtime")
	session.kernel.finished = runtime.finished
	session.kernel.pending_next_turn_from_seat = int(runtime.pending_next_turn_from_seat)
	session.kernel.set_active_scope(int(runtime.active_scope_id))
	session.kernel.restore_accepted_inputs(runtime.processed_inputs)
	if not snapshot.victory.is_empty():
		var victory := Victory.new()
		for key in victory.to_dict():
			if not snapshot.victory.has(key):
				session.close()
				return _fail("Incomplete victory state")
			victory.set(key, snapshot.victory[key])
		if not migrated_identity.is_empty():
			victory.revealed_identities = victory.revealed_identities.duplicate(true)
			for row in victory.revealed_identities:
				if row is Dictionary and row.get("seat_id") == migrated_identity.seat_id:
					row["identity_id"] = migrated_identity.identity_id
		session.state.victory = victory
	var problems := _validate(session)
	if not problems.is_empty():
		session.close()
		return _fail(str(problems))
	var pending: RefCounted = session.state.pending_request
	var top: RefCounted = session.kernel.stack.top()
	if pending != null and pending.seat_id == migrated_rumeng_seat and pending.context.get("reason") == "wu_longting":
		session.kernel.consume_pending_request()
		pending = null
	var palace: RefCounted = session.store.card(Wushuai.PALACE)
	var refresh_palace_choices: bool = before_fixed_palace and not for_replay and palace != null \
		and session.store.zone(palace.current_zone_id).kind == Cards.ZoneKind.TREASURE
	if refresh_palace_choices and pending != null and top != null and top.kind_token() == "EFFECT_CHOICE" \
			and pending.context.get("visible_candidates", []).has(Wushuai.PALACE):
		session.kernel.consume_pending_request()
		top.local.options.erase("card:%d" % Wushuai.PALACE)
		top.local.context.visible_candidates.erase(Wushuai.PALACE)
		if not top.local.options.is_empty():
			top.step_cursor = top.STEP_ASK
			session.advance(1)
		pending = session.state.pending_request
	# 旧存档可能使用旧技能候选或出杀上限。
	if pending != null and pending.kind_token() == "CHOOSE_ACTION" and top != null and top.frame_type() == "PLAY" and top.step_cursor == 2:
		var refresh_landlord_actions: bool = session.kernel.landlord.owns_skills(session.kernel, pending.seat_id) \
				and int(pending.context.get("slash_limit", 0)) == 1 and session.kernel.action_validator().slash_limit_per_turn(pending.seat_id) == 2
		var refresh_mingge_actions: bool = pending.seat_id == migrated_mingge_seat \
				and not session.kernel.fengjiuge.play_actions(session.kernel, pending.seat_id).is_empty()
		var refresh_changed_landlord: bool = Modes.is_landlord_mode(session.state.mode_id) \
				and pending.seat_id == migrated_identity.get("seat_id", -1)
		if refresh_duzun_actions or refresh_landlord_actions or refresh_mingge_actions or refresh_changed_landlord or refresh_palace_choices:
			session.kernel.consume_pending_request()
			session.advance(1)
			pending = session.state.pending_request
	# A previous save may be paused at the now-removed optional Hu prompt.
	if pending != null and pending.context.get("reason", "") == "qihai_gain_hu" and top != null and top.kind_token() == "QIHAI" and top.local.get("operation", "") == "qihai" and top.step_cursor == 3:
		session.kernel.consume_pending_request()
	if older_catalog and pending != null and top != null and top.kind_token() == "FENGJIUGE":
		var reason: String = pending.context.get("reason", "")
		if pending.can_pass and reason in ["xunji", "xunji_expand"] and top.local.get("operation", "") == reason:
			session.kernel.consume_pending_request()
			session.advance(1)
	# Older saves can be waiting for a single Slash against a Duel initiated by Boqing.
	if pending != null and pending.context.get("reason", "") == "duel_response" and top != null and top.kind_token() == "EFFECT_CHOICE" and top.local.get("context") is Dictionary:
		var parent: RefCounted = session.kernel.stack.find(top.parent_frame_id)
		var handler: RefCounted = parent.local.get("handler") if parent != null else null
		if handler != null and handler.effect_id() == &"effect_juedou" and handler.get("_frame") == top:
			var required: int = handler.required_responses()
			pending.context["required_responses"] = required
			top.local.context["required_responses"] = required
	return {"ok": true, "session": session}

static func _migrate_rumeng_treasure(rule: Dictionary) -> int:
	var court: Dictionary = rule.cards.get(str(Wushuai.COURT), {})
	var source_id: Variant = court.get("current_zone_id")
	var retired_id := "zone:out_of_game:fairy_removed"
	if not source_id is String or source_id == retired_id or not rule.zones.has(source_id) or not rule.zones.has(retired_id):
		return -1
	var source: Dictionary = rule.zones[source_id]
	var retired: Dictionary = rule.zones[retired_id]
	if source.card_ids.count(Wushuai.COURT) != 1 or retired.card_ids.has(Wushuai.COURT):
		return -1
	for player in rule.players.values():
		if player.get("treasure_zone_id") == source_id and player.get("hero_runtime", {}).get("rumeng_skill") == "yaowei":
			source.card_ids.erase(Wushuai.COURT)
			retired.card_ids.append(Wushuai.COURT)
			court.current_zone_id = retired_id
			return int(player.get("seat_id", -1))
	return -1

static func _migrate_xunji_capacity(rule: Dictionary) -> void:
	for player in rule.players.values():
		if player.get("hero_id") != "fengjiuge":
			continue
		var runtime: Dictionary = player.get("hero_runtime", {})
		var maximum: Variant = runtime.get("xunji_charge_max")
		if not maximum is int or maximum <= Fengjiuge.CHARGE_MAX_LIMIT:
			continue
		var charge: Variant = runtime.get("xunji_charge", 0)
		if not charge is int or charge < 0 or charge > maximum:
			continue
		runtime["xunji_charge_max"] = Fengjiuge.CHARGE_MAX_LIMIT
		runtime["xunji_charge"] = mini(charge, Fengjiuge.CHARGE_MAX_LIMIT)

static func _upgrade_mingge_identity(rule: Dictionary) -> Dictionary:
	for player in rule.players.values():
		if player.get("hero_id") != "fengjiuge" or player.get("hero_runtime", {}).get("mingge_level") != 3:
			continue
		var mode: RefCounted = Modes.by_id(StringName(rule.session.get("mode_id", "")))
		if mode == null:
			return {}
		var old_camp: StringName = mode.camp_of_identity(StringName(player.get("identity_id", "")))
		var camp := StringName(player.get("camp_id", ""))
		if old_camp == &"" or old_camp == camp or mode.opposing_camp(old_camp) != camp:
			return {}
		var identity: StringName = mode.member_identity_for_camp(camp)
		if identity == &"":
			return {}
		player["identity_id"] = String(identity)
		return {"seat_id": int(player.seat_id), "identity_id": String(identity)}
	return {}


static func _validate(session: RefCounted) -> Array:
	var problems: Array = []
	var state: RefCounted = session.state
	var kernel: RefCounted = session.kernel
	var story_problem: String = kernel.fairy.state_problem(kernel)
	if story_problem != "": problems.append(story_problem)
	var index := {}
	for frame in state.frames:
		if frame.kind_token() in ["HONGLIAN", "WUSHUAI"]:
			var problem: String = frame.state_problem()
			if problem != "": problems.append(problem)
		if index.has(frame.frame_id) or frame.frame_id > state.next_frame_id: problems.append("Invalid frame ID counter")
		index[frame.frame_id] = frame
	for frame in state.frames:
		var parent := int(frame.parent_frame_id)
		if parent == int(frame.frame_id): problems.append("Self-parent frame")
		if state.termination_state == 0 and parent >= 0 and (not index.has(parent) or state.frames.find(index[parent]) >= state.frames.find(frame)): problems.append("Invalid parent order")
	for scope in state.effect_scopes.values():
		if scope.scope_id > state.next_scope_id or state.termination_state == 0 and not index.has(scope.owner_frame_id) and scope.state == 0: problems.append("Invalid active scope ownership")
		if scope.parent_scope_id >= 0 and not state.effect_scopes.has(scope.parent_scope_id): problems.append("Missing parent scope")
		if scope.cursor < 0 or scope.cursor > scope.ask_order.size(): problems.append("Invalid scope cursor")
	if kernel.active_scope_id() >= 0 and state.scope(kernel.active_scope_id()) == null: problems.append("Missing active scope")
	if kernel.pending_next_turn_from_seat >= 0 and state.player(kernel.pending_next_turn_from_seat) == null: problems.append("Invalid next turn anchor")
	var accepted: Array = kernel.accepted_inputs()
	if accepted.size() != state.input_seq: problems.append("Accepted input cursor mismatch")
	for cursor in range(accepted.size()):
		if not accepted[cursor] is Dictionary or accepted[cursor].get("input_seq") != cursor + 1: problems.append("Invalid accepted input sequence")
	for cursor in range(session.journal.events.size()):
		if session.journal.events[cursor].get("seq") != cursor + 1: problems.append("Invalid event sequence")
	var request: RefCounted = state.pending_request
	if request != null:
		var frame: RefCounted = kernel.stack.find(request.frame_id)
		if state.player(request.seat_id) == null or frame != kernel.stack.top() or request.owner_frame_id != request.frame_id or request.seq != state.request_seq or request.session_id != state.session_id or request.protocol_version != state.protocol_version or request.revision > state.revision:
			problems.append("Invalid pending request ownership")
		elif kernel.request_token(frame, request) != request.token: problems.append("Pending request dependency mismatch")
	if state.termination_state == 0:
		if state.victory != null or kernel.finished or state.game_finished_logged: problems.append("Running/victory conflict")
	elif state.termination_state in [1, 2]:
		if state.victory == null or not state.victory.finished: problems.append("Missing terminal victory")
		if state.termination_state == 2 and (not kernel.finished or not state.game_finished_logged or not state.frames.is_empty() or request != null): problems.append("Incomplete FINISHED state")
	else: problems.append("Invalid termination state")
	return problems

static func _immutable_cards(is_test: bool, include_story: bool = false, contract_content: bool = false) -> Dictionary:
	var errors: Array = []
	var content := Content.load_f1_content(is_test, errors)
	var result := {}
	var instances: Array = content.get("deck_instances", []) + content.get("test_instances", [])
	if include_story: instances.append_array(content.get("outside_instances", []))
	if contract_content: instances.append_array(Content.contract_tower_instances())
	for instance in instances:
		result[int(instance.instance_id)] = {"definition_id": String(instance.definition_id), "suit": instance.suit, "rank": instance.rank, "source_set": String(instance.source_set)}
	return result

static func _preflight(rule: Dictionary) -> String:
	if rule.has("story_runtime") and not rule.story_runtime is Dictionary: return "Invalid story runtime"
	for key in ["versions", "session", "counters", "rng", "turn", "zones", "cards", "players", "effect_scopes", "transient_pools", "effect_origins", "jiu_boost_used", "turn_skip_marks", "pending_request"]:
		if not rule.get(key) is Dictionary: return "Invalid rule section: " + key
	for key in ["frames", "journal_events", "pool_consistency"]:
		if not rule.get(key) is Array: return "Invalid rule array: " + key
	if not _typed_fields(rule.session, {"session_id": "", "is_test_session": false, "mode_id": "", "seat_count": 0, "started": false}): return "Invalid session values"
	if not _typed_fields(rule.turn, {"turn_seat_id": 0, "turn_number": 0, "phase": 0, "phase_index": 0, "slash_used_this_turn": 0}): return "Invalid turn values"
	if not rule.counters.get("game_finished_logged") is bool: return "Invalid terminal log flag"
	for key in ["seed", "state", "calls"]:
		if not rule.rng.get(key) is int: return "Invalid RNG integer"
	if rule.rng.calls < 0: return "Invalid RNG call count"
	for key in ["revision", "next_frame_id", "request_seq", "input_seq", "next_scope_id", "next_pool_id", "termination_state"]:
		if not rule.counters.get(key) is int or rule.counters[key] < 0: return "Invalid state counter"
	for section in ["zones", "cards", "players", "effect_scopes", "transient_pools"]:
		for key in rule[section]:
			if not key is String: return "Invalid rule row key"
			if not rule[section][key] is Dictionary: return "Invalid rule row"
	for row in rule.zones.values():
		if not row.get("card_ids") is Array: return "Invalid zone members"
		for card_id in row.card_ids:
			if not card_id is int: return "Invalid card ID"
	for row in rule.cards.values():
		if row.has("durability") and not row.durability is int: return "Invalid card durability"
		for key in ["suit", "rank", "transient_pool_id"]:
			if not row.get(key) is int: return "Invalid card value"
	for row in rule.players.values():
		if row.has("hero_runtime") and not row.hero_runtime is Dictionary: return "Invalid hero runtime"
		if not row.get("flags") is Array: return "Invalid player flags"
		if not _typed_fields(row, {"gender": 0, "identity_reveal": 0, "health": 0, "max_health": 0, "alive": false, "dying": false, "is_lord": false}): return "Invalid player values"
	for row in rule.effect_scopes.values():
		if not row.get("ask_order") is Array or not row.get("info") is Dictionary: return "Invalid scope row"
		if not _typed_fields(row, {"scope_id": 0, "owner_frame_id": 0, "parent_scope_id": 0, "source_card_id": 0, "source_seat_id": 0, "affected_seat_id": 0, "anchor_seat_id": 0, "cursor": 0, "nullified": false, "kind": "", "state": ""}): return "Invalid scope values"
		if row.kind not in ["TRICK_TARGET", "NULLIFY"] or row.state not in ["OPEN", "NULLIFIED", "RESOLVED", "RESOLVED_NO_EFFECT", "CANCELLED"]: return "Invalid scope enum"
		for seat in row.ask_order:
			if not seat is int: return "Invalid scope seat"
	for row in rule.transient_pools.values():
		if not row.get("initial_card_ids") is Array or not row.get("remaining_card_ids") is Array: return "Invalid pool row"
		if not _typed_fields(row, {"pool_id": 0, "owner_frame_id": 0, "scope_id": 0, "source_card_id": 0, "source_seat_id": 0, "closed": false}): return "Invalid pool values"
		for card in row.initial_card_ids + row.remaining_card_ids:
			if not card is int: return "Invalid pool card"
	if not rule.pending_request.is_empty():
		if not _typed_fields(rule.pending_request, {"seq": 0, "seat_id": 0, "frame_id": 0, "owner_frame_id": 0, "kind": 0, "min_count": 0, "max_count": 0, "min_targets": 0, "max_targets": 0, "revision": 0, "forced_slash_target_seat_id": 0, "actions": [], "card_candidates": [], "target_candidates": [], "options": [], "payload_whitelist": [], "can_pass": false, "context": {}, "protocol": {}, "token": "", "request_id": "", "session_id": "", "protocol_version": "", "dependency_note": ""}): return "Invalid request values"
	for event in rule.journal_events:
		if not event is Dictionary or not event.get("seq") is int: return "Invalid journal event"
	for row in rule.frames:
		if not row is Dictionary or not row.get("local") is Dictionary: return "Invalid frame row"
		for key in ["target_seat_ids", "processing_card_ids", "relinked_local_keys", "dropped_live_local_keys"]:
			if not row.get(key) is Array: return "Invalid frame array"
	return ""

static func _upgrade_shang_marks(snapshot: Dictionary) -> Dictionary:
	var actual: Variant = snapshot.get("content_fingerprint")
	var current := content_fingerprint()
	var catalog_path := "res://data/heroes/original_catalog.json"
	if not actual is Dictionary or actual.size() != current.size() or actual.get(catalog_path) != PHYSICAL_SHANG_CATALOG_SHA: return snapshot
	for path in current:
		if path != catalog_path and actual.get(path) != current[path]: return snapshot
	if not snapshot.get("rule") is Dictionary: return snapshot
	var rule: Dictionary = snapshot.rule
	if not rule.get("players") is Dictionary or not rule.get("zones") is Dictionary or not rule.get("cards") is Dictionary: return snapshot
	var discard_id := "zone:discard_pile"
	if not rule.zones.get(discard_id) is Dictionary or not rule.zones[discard_id].get("card_ids") is Array: return snapshot
	# Accept this one known rules revision only. Validate old pile/count agreement
	# before turning it into marks; release its real cards to the discard pile.
	for player in rule.players.values():
		if not player is Dictionary or not player.get("hero_runtime", {}) is Dictionary: return snapshot
		if not player.hero_runtime.get("skills", []) is Array: return snapshot
		if not player.hero_runtime.get("skills", []).has("qizong"): continue
		var zone_id := "zone:out_of_game:longgong_shang_%d" % int(player.get("seat_id", -1))
		var zone: Variant = rule.zones.get(zone_id)
		if not zone is Dictionary or not zone.get("card_ids") is Array or player.hero_runtime.get("shang_count") != zone.card_ids.size(): return snapshot
		for id in zone.card_ids:
			if not rule.cards.get(str(id)) is Dictionary or rule.cards[str(id)].get("current_zone_id") != zone_id: return snapshot
	var upgraded: Dictionary = snapshot.duplicate(true)
	upgraded.content_fingerprint = current
	for player in upgraded.rule.players.values():
		if not player.hero_runtime.get("skills", []).has("qizong"): continue
		var zone_id := "zone:out_of_game:longgong_shang_%d" % int(player.seat_id)
		for id in upgraded.rule.zones[zone_id].card_ids:
			upgraded.rule.cards[str(id)].current_zone_id = discard_id
			upgraded.rule.zones[discard_id].card_ids.append(id)
		upgraded.rule.zones[zone_id].card_ids = []
	return upgraded

static func _fingerprint_matches(snapshot: Dictionary) -> bool:
	var actual: Variant = snapshot.get("content_fingerprint")
	var current := content_fingerprint()
	if actual is Dictionary and actual.get(Content.FAIRY_CARDS_PATH) in PRE_WUSHUAI_CARDS_SHAS:
		actual = actual.duplicate()
		actual[Content.FAIRY_CARDS_PATH] = current[Content.FAIRY_CARDS_PATH]
	if Canonical.digest(actual) == Canonical.digest(current): return true
	# These previous catalogs use the same hero IDs and compatible runtime data.
	var catalog_path := "res://data/heroes/original_catalog.json"
	if actual is Dictionary and actual.size() == current.size() and actual.get(catalog_path, "") in PRE_MINGGE_SWAP_CATALOG_SHAS + PRE_FIXED_PALACE_CATALOG_SHAS + YIZHI_EXPANDED_TEXT_CATALOG_SHAS + PRE_YIZHI_DISCARD_CATALOG_SHAS + PRE_RUMENG_TREASURE_CATALOG_SHAS + PRE_YAOWEI_STACKING_CATALOG_SHAS + PRE_ANXU_DISCARD_CATALOG_SHAS + PRE_WUSHUAI_CATALOG_SHAS + OPTIONAL_HU_CATALOG_SHAS + PRE_WUSHUANG_DUEL_CATALOG_SHAS + PRE_JUEJI_VICTORY_CATALOG_SHAS + PRE_DUZUN_AWAKENING_CATALOG_SHAS + PRE_FENGJIUGE_CATALOG_SHAS + ZERO_LEVEL_MINGGE_CATALOG_SHAS + PRE_HUDAO_DRAW_ONLY_CATALOG_SHAS + PRE_MINGGE_IDENTITY_CATALOG_SHAS + PRE_MINGJIA_MIN_HEALTH_CATALOG_SHAS + PRE_XUNJI_CHARGE_CATALOG_SHAS + PRE_PRIVATE_TIANMING_CATALOG_SHAS + PRE_XUNJI_PREPARE_CATALOG_SHAS + [MOBILE_V5_CATALOG_SHA]:
		for path in current:
			if path != catalog_path and actual.get(path) != current[path]: return false
		return true
	if actual is Dictionary and actual.size() == current.size() and actual.get("res://data/heroes/original_catalog.json", "") in PRE_HONGLIAN_CATALOG_SHAS and snapshot.get("rule") is Dictionary and snapshot.rule.get("players") is Dictionary:
		var compatible := true
		for path in current:
			if path != "res://data/heroes/original_catalog.json" and actual.get(path) != current[path]: compatible = false
		for player in snapshot.rule.players.values():
			if not player is Dictionary or player.get("hero_id", "") == "honglian_mozun": compatible = false
		if compatible: return true
	# Qihai only appends content; the six existing heroes and card data are unchanged.
	# Accept the exact previous LF/CRLF catalog, never an arbitrary catalog mismatch.
	if actual is Dictionary and actual.size() == current.size() and actual.get(catalog_path, "") in PRE_QIHAI_CATALOG_SHAS and snapshot.get("rule") is Dictionary and snapshot.rule.get("players") is Dictionary:
		var compatible := true
		for path in current:
			if path != catalog_path and actual.get(path) != current[path]: compatible = false
		for player in snapshot.get("rule", {}).get("players", {}).values():
			if not player is Dictionary or player.get("hero_id", "") == "qihai_laozu": compatible = false
		if compatible: return true
	# Explicit compatibility for prior games with no original content or story state.
	if not actual is Dictionary or actual.size() != LEGACY_CONTENT_FILES.size(): return false
	for path in LEGACY_CONTENT_FILES:
		if actual.get(path) != current[path]: return false
	if not snapshot.get("rule") is Dictionary: return false
	var rule: Dictionary = snapshot.rule
	if not rule.get("cards") is Dictionary or not rule.get("players") is Dictionary or not rule.get("story_runtime", {}) is Dictionary: return false
	if rule.cards.has("10001") or not rule.get("story_runtime", {}).is_empty(): return false
	for player in rule.get("players", {}).values():
		if not player is Dictionary or not player.get("hero_runtime", {}) is Dictionary: return false
		if not player.get("hero_runtime", {}).is_empty(): return false
	return true

static func _typed_fields(row: Dictionary, defaults: Dictionary) -> bool:
	for key in defaults:
		if not row.has(key) or typeof(row[key]) != typeof(defaults[key]): return false
	return true

static func _fail(error: String) -> Dictionary:
	return {"ok": false, "session": null, "error": error}
