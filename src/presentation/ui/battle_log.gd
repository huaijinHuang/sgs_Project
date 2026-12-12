extends RefCounted
## Formats detached, visibility-filtered events only; never reads the rule store.
const Cards = preload("res://src/data/card_enums.gd")
const SKILLS := {"wuliang": "无量", "qihai": "气海", "huang": "乎昂", "jueji": "绝计", "xianling": "仙灵", "quanjian": "拳剑", "fanghua": "芳华", "sanqi": "三气归来", "sanqi_rescue": "三气归来", "tongfeng": "同风", "longgong_longzu": "龙祖", "longjia": "龙甲", "baguazhen": "八卦阵", "longgong_longjia": "龙甲", "longgong_sanqi": "三气归来", "zhangbashemao": "丈八蛇矛"}
const REASONS := {
	"hudao": "护道", "xunji": "寻己", "mingge": "命歌", "mingge_prepare": "命歌", "mingge_bonus_draw": "命歌",
	"mingge_extra_discard": "命歌", "weilaishen": "未来身",
	"qihai_cost": "气海", "qihai_clear": "气海清空", "qihai_hu": "乎昂扣置", "huang_cost": "乎昂", "huang_boost": "乎昂增伤", "jueji_cost": "绝计", "jueji": "绝计",
	"boqing_quanjian_draw": "拳剑", "boqing_quanjian_end": "拳剑回合结束", "jiandun": "剑遁",
	"honglian_zhouli_clear": "【宙离】",
	"yinren": "隐忍", "yinren_draw": "隐忍", "songyoufeng": "送友风", "songyoufeng_decay": "送友风", "wuxianfeng_draw": "无限风", "wuxianfeng_discard": "无限风", "wuxianfeng_cost": "无限风", "tiewan_borrow": "铁腕", "tiewan_return": "铁腕",
	"initial_hand": "开局发牌", "opening_hand": "开局发牌", "draw_phase": "摸牌阶段",
	"trick_draw_two": "无中生有", "trick_wuzhongshengyou": "无中生有", "recast_draw": "重铸",
	"cixiongshuangguijian": "雌雄双股剑", "fanghua_extra_draw": "芳华", "xianling_finish_draw": "仙灵追加效果",
	"sanqi_draw": "三气归来", "kill_rebel_reward": "击杀反贼奖励", "death_reward": "击杀奖励",
	"liuli_gain": "琉璃白玉屐", "lianbu": "莲步", "fanghua_gain": "芳华", "fanghua_chosen": "芳华",
	"fanghua_random_suit": "芳华", "sanqi_gain": "三气归来", "sanqi_take": "三气归来", "sanqi": "三气归来", "longgong_shang": "殇",
	"hunya_cost": "魂压", "quanjian_cost": "拳剑", "guanshifu_discard_two": "贯石斧",
	"huogong_discard": "火攻", "jinghun_clear_region": "净魂仙气", "sanqi_rescue": "三气归来",
	"starting_hand": "开局发牌", "phase_draw": "摸牌阶段", "rebel_reward": "击杀反贼奖励",
	"trick_snatch": "顺手牵羊", "trick_dismantle": "过河拆桥", "lord_punish": "主公误杀忠臣的惩罚",
	"qinbaisheng_hunya": "魂压", "huogong_discard_finished": "火攻",
	"hunya": "魂压", "benghuai": "崩坏", "quanjian": "拳剑",
	"cixiongshuangguijian_draw": "雌雄双股剑",
	"landlord_feiyang": "跋扈", "landlord_bahu_cost": "飞扬", "landlord_farmer_death_reward": "农民队友阵亡",
}
var observation: Dictionary
var names: Dictionary

func _init(view: Dictionary, text_names: Dictionary) -> void:
	observation = view
	names = text_names

func actor(seat: int) -> String:
	if seat <= 0: return "无来源"
	var number: int = observation.get("seat_order", []).find(seat) + 1
	for player in observation.get("players", []):
		if int(player.seat_id) == seat:
			return "%d号位（%s）" % [number, player.get("label", "角色")] if number > 0 else str(player.get("label", "角色"))
	return "%d号位" % number if number > 0 else "角色"

func targets(ids: Array) -> String:
	var labels: Array = []
	for id in ids: labels.append(actor(int(id)))
	return "、".join(labels)

func card(face: Dictionary, definition: String = "") -> String:
	var id := str(face.get("definition_id", definition))
	var name := str(names.get("card." + id, "牌"))
	if face.is_empty(): return "【%s】" % name
	var suit := int(face.get("suit", -1))
	var rank := int(face.get("rank", -1))
	var mark: String = ["♠黑桃", "♥红桃", "♣梅花", "♦方块"][suit] if suit in range(4) else "无花色"
	var point := {1: "A", 11: "J", 12: "Q", 13: "K"}.get(rank, str(rank)) as String
	return "【%s·%s%s】" % [name, mark, point if rank > 0 else "·无点数"]

func card_list(faces: Array) -> String:
	var labels: Array = []
	for face in faces: labels.append(card(face))
	return "、".join(labels)

func health(p: Dictionary) -> String:
	var before: Variant = p.get("health_before", p.get("before"))
	var after: Variant = p.get("health_after", p.get("after"))
	return "（体力 %d→%d）" % [int(before), int(after)] if before != null and after != null else ""

func reason(value: String) -> String:
	return str(REASONS.get(value, SKILLS.get(value, "")))

func line(event: Dictionary) -> String:
	var p: Dictionary = event.get("payload", {})
	var who := actor(int(p.get("seat_id", p.get("source_seat_id", -1))))
	var target := actor(int(p.get("target_seat_id", p.get("seat_id", -1))))
	match str(event.get("type", "")):
		"TURN_STARTED": return "%s开始回合。" % who
		"CARD_USED", "CARD_RESPONDED": return _use(p, str(event.type) == "CARD_RESPONDED")
		"DAMAGE_APPLIED":
			var attribute: String = {Cards.DamageAttribute.FIRE: "火焰", Cards.DamageAttribute.THUNDER: "雷电"}.get(int(p.get("attribute", 0)), "普通")
			var source := actor(int(p.get("source_seat_id", -1)))
			var cause := card(p.card_face) if not p.get("card_face", {}).is_empty() else reason(str(p.get("cause", "")))
			return "%s%s对%s造成%d点%s伤害%s。" % [source, "以" + cause if cause != "" else "", target, int(p.get("amount", 0)), attribute, health(p)]
		"HEALTH_RECOVERED":
			var cause := card(p.card_face) if not p.get("card_face", {}).is_empty() else reason(str(p.get("cause", "")))
			var source := int(p.get("source_seat_id", -1))
			var credit := "；%s%s令其回复" % [actor(source), "的" + cause if cause != "" else "帮助"] if source > 0 else "；来源：" + cause if cause != "" else ""
			return "%s回复%d点体力%s%s。" % [target, int(p.get("amount", 0)), health(p), credit]
		"HEALTH_LOST": return "%s%s流失%d点体力%s。" % [who, "因" + reason(str(p.get("cause", ""))) if reason(str(p.get("cause", ""))) != "" else "", int(p.get("amount", 0)), health(p)]
		"CARDS_DRAWN":
			if p.get("draw_summary_duplicate", false): return ""
			var count := int(p.get("count", 0))
			var context := reason(str(p.get("reason", "")))
			return "%s%s摸了%d张牌%s。" % [who, "因" + context if context != "" else "", count, "（应摸%d张，牌堆不足）" % int(p.requested) if int(p.get("requested", count)) > count else ""]
		"HAND_DISCARDED": return "%s在弃牌阶段弃置%d张牌：%s；剩余手牌%d张。" % [who, int(p.get("count", 0)), card_list(p.get("public_card_faces", [])), int(p.get("hand_size_after", 0))]
		"SLASH_DODGED": return "%s的%s被%s的闪抵消。" % [actor(int(p.get("source_seat_id", -1))), card(p.get("card_face", {}), "sha"), who]
		"DAMAGE_TIMING":
			if p.get("timing", "") == "HUDAO_TRANSFERRED":
				return "%s将%d点伤害转移给%s（护道）。" % [actor(int(p.get("original_target_seat_id", -1))), int(p.get("amount", 0)), target]
			if p.get("timing", "") == "DAMAGE_PREVENTED":
				var cause: String = {"jiandun": "剑遁", "longjia": "龙甲", "longjia_black": "龙甲", "renwangdun_immune_black_slash": "仁王盾免疫黑色杀", "tengjia_immune_trick": "藤甲免疫锦囊", "tengjia_immune_normal_slash": "藤甲免疫普通杀", "hanbingjian_damage_prevented": "寒冰剑以弃牌替代伤害", "fairy_immunity": "清贵光环或尊雅", "target_dead": "目标已阵亡", "chain_target_no_longer_chained": "目标已解除横置", "weapon_damage_alternative": "武器替代效果"}.get(str(p.get("prevent_reason", "")), "防止效果")
				return "%s对%s的伤害被防止（%s）。" % [actor(int(p.get("source_seat_id", -1))), target, cause]
			match str(p.get("action", "")):
				"fire_damage_bonus": return "%s的【藤甲】令本次火焰伤害+1，伤害变为%d点。" % [target, int(p.get("amount_after", 0))]
				"excess_damage_prevented": return "%s的【白银狮子】防止多余伤害，本次伤害由%d点减至%d点。" % [target, int(p.get("amount_before", 0)), int(p.get("amount_after", 1))]
		"DYING_STARTED": return "%s进入濒死，开始求桃。" % who
		"DYING_RESCUED": return "%s脱离濒死。" % who
		"ON_DEATH": return "%s阵亡。" % who
		"IDENTITY_REVEALED": return "%s亮出身份：%s。" % [who, {"lord": "主公", "loyalist": "忠臣", "rebel": "反贼", "spy": "内奸"}.get(str(p.get("identity_id", "")), "未知")]
		"GAME_FINISHED":
			if str(p.get("winning_camp", "")).begins_with("camp_ambitious_"): return "对局结束，野心家独自存活，获胜。"
			return "对局结束，%s获胜。" % {"camp_lord": "主公方", "camp_rebel": "反贼方", "camp_spy": "内奸", "camp_landlord": "地主", "camp_farmer": "农民"}.get(str(p.get("winning_camp", "")), "胜利阵营")
		"ZONE_MOVE": return _move(p)
		"PHASE_ACTION": return _effect(p, who, target)
	return ""

func _use(p: Dictionary, response: bool) -> String:
	var who := actor(int(p.get("seat_id", -1)))
	var face := card(p.get("card_face", {}), str(p.get("definition_id", "")))
	var skill: String = SKILLS.get(str(p.get("skill_id", p.get("vision_weapon", p.get("cause", "")))), "")
	if p.get("skill_id", "") == "xianling" and p.has("xianling_level"):
		skill = ("二级" if int(p.xianling_level) >= 2 else "一级") + "仙灵"
	var prefix := who + ("发动【%s】" % skill if skill != "" else "")
	if p.has("energy_cost"): prefix += "，消耗%d点仙气" % int(p.energy_cost)
	var recipients := targets(p.get("targets", []))
	if int(p.get("dying_seat_id", -1)) > 0: recipients = actor(int(p.dying_seat_id))
	var action := "打出" if response else "使用"
	if recipients != "": prefix += "对" + recipients
	var result := prefix + action + face
	if p.get("virtual", false) or skill != "": result += "（视为牌）"
	if not p.get("material_faces", []).is_empty(): result += "，使用材料：" + card_list(p.material_faces)
	if p.has("effect_target"):
		result += "，响应%s的%s" % [actor(int(p.effect_target.get("seat_id", -1))), card(p.get("effect_target_face", {}), str(p.effect_target.get("definition_id", "")))]
	elif response and not p.get("against_face", {}).is_empty():
		result += "，响应%s的%s" % [actor(int(p.get("source_seat_id", -1))), card(p.against_face)]
		if p.against_face.get("definition_id", "") in ["nanmanruqin", "wanjianqifa"]: result += "，抵消对自己的效果"
	if p.get("context", "") == "juedou": result += "，继续决斗"
	if p.has("slash_index"): result += "，第%d张杀" % int(p.slash_index)
	if p.get("uncounterable", false): result += "，不可被无懈可击抵消"
	if int(p.get("forced_slash_target_seat_id", -1)) > 0: result += "，令其对%s出杀" % actor(int(p.forced_slash_target_seat_id))
	return result + "。"

func _move(p: Dictionary) -> String:
	var source := int(p.get("source_owner", -1))
	var target := int(p.get("target_owner", -1))
	var sk := int(p.get("source_kind", -1))
	var tk := int(p.get("target_kind", -1))
	var count := int(p.get("count", 0))
	var why := str(p.get("reason", ""))
	if why in ["landlord_feiyang", "landlord_bahu_judgment", "landlord_qiangyi_take", "landlord_qiangyi_return"]: return ""
	# Uses, draws, responses and end-of-use cleanup have their own semantic events.
	if why in ["card_use", "card_play", "card_played_finished", "rescue_card_finished", "rescue_play", "discard_phase", "harvest_gain", "recast", "jinghun_use", "jinghun_finished", "judgment_reveal", "judgment_discard"] or why.ends_with("finished") and why != "huogong_discard_finished": return ""
	var context := reason(why)
	var detail := card_list(p.get("public_card_faces", []))
	var suffix := "：" + detail if detail != "" else ""
	if tk == Cards.ZoneKind.HAND:
		if why in ["draw_phase", "initial_hand", "opening_hand", "trick_draw_two", "recast_draw", "cixiongshuangguijian", "fanghua_extra_draw", "xianling_finish_draw", "sanqi_draw", "sanqi", "death_reward", "kill_rebel_reward", "starting_hand", "phase_draw", "rebel_reward", "yinren_draw"]: return ""
		# All ordinary deck draws have a CARDS_DRAWN event; only skill gains are logged here.
		if sk == Cards.ZoneKind.MAIN_DECK and context == "": return ""
		return "%s%s获得%s%d张牌%s。" % [actor(target), "通过【%s】" % context if context != "" else "", actor(source) + "的" if source > 0 and source != target else "", count, suffix]
	if tk == Cards.ZoneKind.DISCARD_PILE and source > 0:
		if why in ["death_discard", "death_settlement_step4"]: return "%s的%d张牌因阵亡进入弃牌堆%s。" % [actor(source), count, suffix]
		var initiator := int(p.get("actor_seat_id", p.get("source_seat_id", -1)))
		if initiator < 1: initiator = int(p.get("source_seat_id", p.get("seat_id", source)))
		return "%s%s弃置%s%d张牌%s。" % [actor(initiator) if initiator > 0 else actor(source), "因" + context if context != "" else "", actor(source) + "的" if initiator > 0 and initiator != source else "", count, suffix]
	if tk in [Cards.ZoneKind.EQUIPMENT, Cards.ZoneKind.TREASURE, Cards.ZoneKind.JUDGMENT] and target > 0:
		var region: String = {Cards.ZoneKind.EQUIPMENT: "装备区", Cards.ZoneKind.TREASURE: "宝物区", Cards.ZoneKind.JUDGMENT: "判定区"}[tk]
		var replacement := "；替换%s，旧装备进入弃牌堆" % card_list(p.displaced_faces) if not p.get("displaced_faces", []).is_empty() else ""
		return "%s的%s置入%d张牌%s%s。" % [actor(target), region, count, suffix, replacement]
	return ""

func _effect(p: Dictionary, who: String, target: String) -> String:
	match str(p.get("action", "")):
		"longming": return "%s的道心增加%d点，当前%d/99。" % [who, p.amount, p.total]
		"wu_grant": return "%s获得【%s】。" % [who, p.skill]
		"wu_nu": return "%s获得一个“奴”，现有%d个。" % [who, p.total]
		"wu_mark": return "%s的一张手牌被【龙庭】标记。" % who
		"wu_invalid": return "%s使用或打出的牌因【龙庭】失效。" % who
		"wu_palace": return "%s移除%s的一个“奴”，令此牌失效。" % [who, target]
		"wu_used": return "%s发动【%s】。" % [who, p.skill]
		"wu_jimo": return "%s发动【赍殁】，立即执行最后一个回合。" % who
		"wu_rumeng": return "%s发动【如梦】，%s继承龙宫与【%s】，成为野心家。" % [who, target, p.skill]
		"landlord_bahu": return "%s发动【飞扬】，弃置判定区的%s。" % [who, card(p.get("card_face", {}))]
		"landlord_qiangyi": return "%s发动【强易】，与%s暗换一张手牌。" % [who, target]
		"huijian_immune": return "%s的【慧剑】免疫乐不思蜀。" % who
		"jiandun_prevented": return "%s发动【剑遁】，弃置两张杀，防止本次%d点伤害。" % [who, int(p.get("damage_amount", 0))]
		"hunya_activated": return "%s发动【魂压】，弃置%d张手牌，接下来%d张使用的牌不可响应。" % [who, int(p.get("count", 0)), int(p.get("count", 0))]
		"hunya_consumed": return "%s的【魂压】生效，剩余%d张牌不可响应。" % [who, int(p.get("remaining", 0))]
		"quanjian_activated": return "%s对%s发动【拳剑】，连续打出五张杀。" % [who, target]
		"quanjian_hit": return "%s的【拳剑】已命中%d次，下一张杀基础伤害%d。" % [who, int(p.get("hits", 0)), int(p.get("next_damage", 1))]
		"honglian_mingjie": return "%s触发【命劫】，承受%d点雷电伤害。" % [who, int(p.get("amount", 0))]
		"honglian_mingjie_weights": return "%s的【命劫】下一轮概率更新为%s（1/2/3点）。" % [who, str(p.get("weights", []))]
		"honglian_mingjia": return "%s触发【命枷】，与所选同阵营角色永久连环。" % who
		"honglian_chunqiu": return "%s发动【春秋】，恢复至%d体力；气运剩%d。" % [who, int(p.get("health", 0)), int(p.get("fortune", 0))]
		"honglian_huiwu_awakened": return "%s因同阵营角色死于命劫而觉醒【悔悟】。" % who
		"honglian_shilian_awakened": return "%s觉醒【石莲】，失去石莲并获得宙离、光阴。" % who
		"honglian_duzun_awakened": return "%s在第十轮开始时觉醒，获得【独尊】。" % who
		"honglian_huiwu_record": return "%s发动【悔悟】，记录%d手牌、%d体力。" % [who, int(p.get("hand_count", 0)), int(p.get("health", 0))]
		"honglian_huiwu_restored": return "%s发动【悔悟】，恢复至%d手牌、%d体力。" % [who, int(p.get("hand_count", 0)), int(p.get("health", 0))]
		"honglian_shilian_judged": return "%s【石莲】获得判定牌，本次已判出%d张红色牌。" % [who, int(p.get("hearts", 0))]
		"honglian_zhouli": return "%s发动【宙离】，对%s所在阵营声明%s。" % [who, target, card(p)]
		"honglian_zhouli_next": return "%s因【宙离】自动弃置本次获得的%d张同名牌。" % [who, int(p.get("count", 0))]
		"honglian_guangyin": return "%s发动【光阴】，令%s执行额外回合%s。" % [who, target, "，结束后再次阵亡" if p.get("temporary", false) else ""]
		"qihai_hu_added": return "%s获得%d张【乎】，现有%d张。" % [who, int(p.get("count", 0)), int(p.get("remaining", 0))]
		"qihai_cleared": return "%s发动【气海】，弃置%s的全部手牌和装备。" % [who, target]
		"jueji_activated": return "%s发动【绝计】，弃置全部%d张乎，对所有其他角色造成按距离计算的伤害。" % [who, int(p.get("count", 0))]
		"tongfeng_resolved": return "%s发动【同风】，令%s体力变为%d，%s。" % [actor(int(p.get("source_seat_id", -1))), who, int(p.get("health_after", 1)), "翻至背面" if p.get("flipped", false) else "翻回正面"]
		"siming_loss": return "%s发动【司命】，体力上限减至%d；%s。" % [who, int(p.get("max_health", 0)), "防止监天塔失去" if p.get("prevented", false) else "监天塔耐久归零，自动入堆"]
		"mingbai_consumed": return "%s发动【命败】，消耗1点耐久，使本次伤害牌强制命中原目标；监天塔剩余耐久%d/5。" % [who, int(p.get("durability", 0))]
		"jiantian_viewed": return "%s发动【监天】，观看%s（共%d张，仅发动者可见）。" % [who, "牌堆顶的牌" if p.get("view_kind", "") == "before_turn" else target + "的手牌", int(p.get("count", 0))]
		"hudao_mark": return "%s获得【天命】标记。" % who
		"xunji_charge": return "%s触发【寻己】，获得%d个蓄力点（当前%d/%d）。" % [who, int(p.get("amount", 1)), int(p.get("charges", 0)), int(p.get("charge_max", 3))]
		"xunji_expand": return "%s发动【寻己】，消耗全部%d个蓄力点，蓄力上限提升至%d。" % [who, int(p.get("cost", 0)), int(p.get("charge_max", 4))]
		"xunji_upgrade": return "%s发动【寻己】，消耗%d个蓄力点（剩余%d/%d）。" % [who, int(p.get("cost", 0)), int(p.get("charges", 0)), int(p.get("charge_max", 3))]
		"mingge_level":
			if int(p.get("level", 0)) == 3: return "%s的【命歌】升至三级，转为命运势力并转换阵营。" % who
			return "%s的【命歌】升至%d级。" % [who, int(p.get("level", 0))]
		"longgong_shang_added": return "%s触发【气宗·龙御上宾】，增加1点殇标记，当前共%d点。" % [who, int(p.get("count", 0))]
		"longjia_resolved": return "%s发动【龙甲】，%s。" % [who, "黑色判定，防止本次伤害" if p.get("prevented", false) else "判定未满足黑色，未防止伤害"]
		"sangong_response_supplied": return "%s通过【三公】替%s打出响应牌。" % [who, target]
		"tiewan_response_supplied": return "%s受【铁腕】强制，为%s打出响应牌。" % [who, target]
		"tiewan_collected": return "%s发动【铁腕】，收取%d名武家角色的手牌。" % [who, int(p.get("count", 0))]
		"yinren_added": return "%s发动【隐忍】，扣置%d张牌作为枭。" % [who, int(p.get("count", 1))]
		"qibing_awakened": return "%s触发【起兵】觉醒，获得送友风和无限风。" % who
		"songyoufeng_sent": return "%s发动【送友风】，将%d张枭移至%s武将牌上。" % [who, int(p.get("count", 0)), target]
		"max_health_reduced":
			if p.get("reason", "") == "songyoufeng":
				return "%s因【送友风】体力上限减至%d。" % [who, int(p.get("max_health", 0))]
			return ""
		"wuxianfeng_activated": return "%s发动【无限风】，手牌数维持在当前体力上限，持续自己10个回合。" % who
		"wuxianfeng_tick": return "%s的【无限风】剩余%d个自己的回合。" % [who, int(p.get("remaining", 0))]
		"sanqi_resolved":
			var count := int(p.get("suit_count", 0))
			return "%s发动【三气归来】，判定得到%d种花色；%s。" % [who, count, {0: "无判定结果", 1: "本轮技能失效", 2: "结算回复1点体力、摸2张牌", 3: "可获得三名其他角色指定花色的全部手牌"}.get(count, "结算技能效果")]
		"zunya_activated": return "%s发动【尊雅】，本轮免疫其他角色的牌效及技能效果。" % who
		"longzu_activated": return "%s发动【龙祖·龙人寂灭】，令%s体力变为%d并进入濒死，无法回复体力。" % [who, target, int(p.get("health_after", 0))]
		"fanghua_resolved": return "%s发动【芳华】，顶牌共%d种花色，完成取牌%s；当前仙气%d，仙灵等级%d。" % [who, int(p.get("suit_count", 0)), "，回复%d点仙气" % int(p.get("energy_restored", 0)) if p.has("energy_restored") else "", int(p.get("energy", 0)), int(p.get("level", 1))]
		"fairy_effect_prevented": return "%s的【%s】生效，免疫%s的%s效果。" % [who, "尊雅" if p.get("protection_skill", "") == "zunya" else "清贵光环", actor(int(p.get("source_seat_id", -1))), "技能" if p.get("effect_kind", "") == "skill" else "牌"]
		"mingbai_pierced_fairy": return "%s的【%s】被【命败】强制穿透，未能防止本次伤害。" % [who, "尊雅" if p.get("protection_skill", "") == "zunya" else "清贵光环"]
		"liuli_loss_prevented": return "%s的【琉璃白玉屐】防止该宝物失去，并移除一张牌堆或弃牌堆中的净魂仙气。" % who
		"jinghun_states_cleared": return "%s受净魂仙气影响，解除横置并恢复正面。" % who
		"chain_toggle": return "%s的铁索连环令%s%s。" % [actor(int(p.get("source_seat_id", -1))), who, "横置" if p.get("chained_after", false) else "解除横置"]
		"chain_damaged_and_reset", "conduct_chain_reset": return "%s受到属性伤害后解除横置。" % who
		"harvest_gained": return "%s通过五谷丰登获得%s。" % [who, card(p.get("gained_face", {}))]
		"huogong_reveal": return "%s为火攻展示%s。" % [who, card({"definition_id": p.get("definition_id", ""), "suit": p.get("suit", -1), "rank": p.get("rank", -1)})]
		"recast": return "%s重铸%s，结算摸1张牌。" % [who, card(p.get("card_face", {}))]
		"judgment_effective": return "%s的%s判定生效：%s。" % [who, reason(str(p.get("reason", ""))) if reason(str(p.get("reason", ""))) != "" else card(p.get("trick_face", {}), ""), card({"definition_id": p.get("definition_id", ""), "suit": p.get("suit", -1), "rank": p.get("rank", -1)})]
		"judgment_no_result": return "%s的判定未获得结果（牌堆不足）。" % who
		"pin_dian_reveal":
			var entries: Array = []
			for entry in p.get("revealed", []): entries.append("%s展示%s（%s）" % [actor(int(entry.seat_id)), card(entry), "赢" if p.get("results", {}).get(int(entry.seat_id), "") == "WIN" else "没赢"])
			return "拼点结果：" + "；".join(entries) + "。"
		"trick_nullify_window_closed":
			var window: Dictionary = p.get("window", {})
			if window.get("trick_nullified", false): return "%s对%s的%s被无懈可击抵消。" % [actor(int(window.get("trick_source_seat_id", -1))), actor(int(window.get("target_seat_id", -1))), card(window.get("trick_face", {}))]
		"zhuqueyushan_convert_to_fire": return "%s发动【朱雀羽扇】，将本次普通杀视为火杀。" % who
		"qinggangjian_ignore_armor": return "%s发动【青釭剑】，本次杀无视%s的防具。" % [who, target]
		"tengjia_immune_normal_slash", "tengjia_immune_aoe": return "%s的【藤甲】生效，免疫本次牌的效果。" % target
		"guanshifu_force_damage": return "%s发动【贯石斧】，弃置两张牌，令本次杀仍造成伤害。" % who
		"qinglongyanyuedao_continue_slash": return "%s发动【青龙偃月刀】，对%s继续出杀。" % [who, target]
		"gudingdao_bonus": return "%s的【古锭刀】生效，目标无手牌，本次杀伤害+1。" % who
		"fangtianhuaji_last_hand_card_declared": return "%s发动【方天画戟】，最后一张手牌杀指定%d个目标：%s。" % [who, int(p.get("target_count", 0)), targets(p.get("targets", []))]
		"wine_damage_boost": return "%s的酒生效，本回合下一张杀伤害+1。" % who
		"baguazhen_judgment": return "%s发动【八卦阵】，%s。" % [who, "红色判定，视为打出闪" if p.get("is_red", false) else "黑色判定，未产生闪"]
		"turn_skipped": return "%s翻回正面，跳过本回合。" % who
		"indulgence_judgment": return "%s的乐不思蜀判定结束，%s。" % [who, "不跳过出牌阶段" if p.get("passed", false) else "跳过出牌阶段"]
		"supply_shortage_judgment": return "%s的兵粮寸断判定结束，%s。" % [who, "不跳过摸牌阶段" if p.get("passed", false) else "跳过摸牌阶段"]
	return ""
