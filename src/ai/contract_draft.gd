extends RefCounted

## Relative draft priorities for a short, public-camp match. Only the offered
## skills, the owner's hero and the public mode/seat enter the comparison.
static func choose(offer: Array, hero: Dictionary, mode: StringName, seat: int) -> String:
	var native: Array = hero.get("skills", []).map(func(skill: Dictionary): return skill.skill_id)
	var chosen := ""
	var best := -INF
	for skill in offer:
		var id := str(skill.skill_id)
		var value := _priority(id, native, mode, seat)
		if value > best:
			chosen = id
			best = value
	return chosen

static func _priority(id: String, native: Array, mode: StringName, seat: int) -> float:
	var landlord := mode == &"landlord_contract_3" and seat == 1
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
		"longya", "jianmei": return 62.0 if native.has("wushuang") else 42.0
		"yinren", "xiongxin", "jiandun", "huijian", "tongfeng", "hunya": return 35.0
		"qihai": return 65.0 if landlord else 25.0
		"duzun": return 15.0
		"mingjie", "benghuai": return -40.0
	return 10.0
