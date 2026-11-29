extends RefCounted
## Display summaries from rules A v1.10, sections 3.5.1–3.5.3.
const DESCRIPTIONS := {
	"zhugeliannu": "锁定技：你于出牌阶段内使用杀无次数限制。",
	"cixiongshuangguijian": "使用杀指定异性角色为目标后，你可先决定发动；发动后由其选择弃置一张手牌，或令你摸一张牌。目标无手牌时令你摸牌。",
	"qinggangjian": "锁定技：你使用杀指定目标后，无视其防具。",
	"hanbingjian": "你使用杀造成伤害时，若目标有可弃置的牌，你可防止此伤害，改为弃置目标两张牌。只有一张可弃置的牌时，弃置该牌。",
	"gudingdao": "锁定技：你使用杀造成伤害时，若目标没有手牌，此伤害加1。",
	"qinglongyanyuedao": "你使用杀被闪抵消后，可对其继续使用一张杀。",
	"zhangbashemao": "你可将两张手牌当一张杀使用或打出。",
	"guanshifu": "你使用杀被闪抵消后，可弃置两张牌，令此杀依然造成伤害。",
	"fangtianhuaji": "使用杀时，若此为你最后的手牌，可在声明时额外指定至多两个合法目标，共1至3名目标。",
	"zhuqueyushan": "你可将一张普通杀当火焰杀使用。",
	"qilingong": "你使用杀造成伤害时，可弃置目标装备区的一匹坐骑。",
	"baguazhen": "需要使用或打出闪时，可进行判定；若为红色，视为你使用或打出了一张闪。",
	"tengjia": "锁定技：南蛮入侵、万箭齐发与普通杀对你无效；你受到火焰伤害时，此伤害加1。",
	"renwangdun": "锁定技：黑色的杀对你无效。",
	"baiyinshizi": "锁定技：受到大于1点的伤害时，防止多余伤害；失去装备区里的此牌后，回复1点体力。",
}

static func describe(definition: Dictionary) -> String:
	var id := str(definition.get("definition_id", ""))
	if DESCRIPTIONS.has(id): return DESCRIPTIONS[id]
	if definition.get("equip_slot", "") == "mount_plus": return "其他角色计算与你的距离时加1。"
	if definition.get("equip_slot", "") == "mount_minus": return "你计算与其他角色的距离时减1。"
	return ""
