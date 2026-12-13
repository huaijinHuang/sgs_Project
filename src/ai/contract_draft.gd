extends RefCounted

const Modes = preload("res://src/data/mode_repository.gd")
enum Revision { ORIGINAL, ARMOR_AND_REACH, TONGFENG_TRIAL, TONGFENG, FENGJIUGE, WUSHUAI }

## Relative draft priorities for a short, public-camp match. Only the offered
## skills, the owner's hero and the public mode/seat enter the comparison.
static func choose(offer: Array, hero: Dictionary, mode: StringName, seat: int, revision := Revision.WUSHUAI) -> String:
	var native: Array = hero.get("skills", []).map(func(skill: Dictionary): return skill.skill_id)
	var chosen := ""
	var best := -INF
	for skill in offer:
		var id := str(skill.skill_id)
		var value := _priority(id, native, mode, seat, revision)
		if value > best:
			chosen = id
			best = value
	return chosen

static func _priority(id: String, native: Array, mode: StringName, seat: int, revision: Revision) -> float:
	var landlord := mode == &"landlord_contract_3" and seat == 1
	if revision >= Revision.FENGJIUGE and native.has("feng_mingjia"):
		match id:
			"qizong": return 89.0 if Modes.is_team_mode(mode) else 85.0
			"chunqiu": return 84.0 # A safety net after level three, behind strong skills that work while armored.
	if revision >= Revision.WUSHUAI and native.has("longming"):
		match id:
			"boqing_quanjian": return 92.0 # Each Slash draws a batch (+10 Daoxin) and fuels alternating Longxing Slashes.
			"longya": return 75.0 if Modes.is_team_mode(mode) else 68.0 # Pierces Baiyin/Tengjia and unlocks range for Yaowei loot.
			"wushuang": return 78.0 if landlord else 67.0
			"jianmei": return 63.0
			"quanjian": return 28.0 # Dropping from 8 HP to 1 HP sacrifices 7 HP without triggering damage or Yizhi.
			"longzu": return 0.0 # Duplicate heroes do not occur, so no enemy starts as Longren.
	match id:
		"chunqiu": return 100.0
		"fanghua": return 91.0
		"shilian": return 87.0
		"boqing_quanjian": return 95.0 if native.has("wuliang") or native.has("qizong") else 86.0
		"wuliang": return 90.0 if native.has("boqing_quanjian") else 76.0
		"qizong": return 82.0 if native.has("mingjie") else 70.0
		"xianling": return 64.0
		"wushuang": return 78.0 if landlord else 57.0
		"huang": return 78.0 if native.has("fanghua") or native.has("shilian") else 53.0
		"qinggui_guanghuan", "zunya", "longjia": return 69.0 if landlord else 60.0
		"quanjian": return 77.0 if native.has("chunqiu") or native.has("qizong") else 52.0
		"longya", "jianmei":
			if revision == Revision.ORIGINAL: return 62.0 if native.has("wushuang") else 42.0
			return _slash_upgrade(id, native, mode)
		"tongfeng":
			if revision < Revision.TONGFENG_TRIAL or not Modes.is_contract_mode(mode): return 35.0
			if landlord: return 0.0 # The lord's death bypasses death skills.
			# Chunqiu averts death; Jueji's forced death has no killer to punish.
			if native.has("chunqiu") or native.has("jueji"): return 20.0
			# In landlord pairs, trading an active skill for retaliation often
			# left the second farmer no time to finish. Keep the usual priority.
			if mode == Modes.MODE_ID_LANDLORD_CONTRACT:
				return 55.0 if revision == Revision.TONGFENG_TRIAL else 35.0
			return 46.0
		"yinren", "xiongxin", "jiandun", "huijian", "hunya": return 35.0
		"qihai": return 65.0 if landlord else 25.0
		"duzun": return 15.0
		"mingjie", "benghuai": return -40.0
	return 10.0

static func _slash_upgrade(id: String, native: Array, mode: StringName) -> float:
	# Qin's five played Slashes inherit skill piercing, including against Vine.
	var piercing := 64.0 if native.has("quanjian") else 42.0
	if native.has("longya") or native.has("jianmei"): piercing = 0.0
	if id == "jianmei": return piercing
	# At base range the opposite enemy is out of reach in 2v2. With three
	# players all enemies are adjacent, but horses and skills can add distance.
	if piercing == 0.0: return 48.0 if mode == Modes.MODE_ID_CONTRACT else 18.0
	return piercing + (12.0 if mode == Modes.MODE_ID_CONTRACT else 1.0)
