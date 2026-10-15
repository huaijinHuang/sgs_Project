extends RefCounted
## Stable setting IDs shared by the UI model and sound bank.
const DEFAULT := "paper"
const STYLES := [
	{"id": "paper", "label": "清脆牌感", "note": "短促牌张轻拍，清楚利落的点击与落牌声。"},
	{"id": "qin", "label": "古琴雅韵", "note": "温润拨弦与弦音收束，偏国风、少金属感。"},
	{"id": "jade", "label": "玉石清音", "note": "明亮玉磬与玻璃般的短铃，清透、有余韵。"},
	{"id": "arcade", "label": "街机电玩", "note": "复古电子脉冲与滑音，反馈鲜明、节奏轻快。"},
	{"id": "wood", "label": "静木疏鼓", "note": "保留木质轻响、低鼓和低音乐句这一套音色。"},
	{"id": "development2", "label": "墨韵交锋", "note": "纸牌落桌、刀鸣与火雷，搭配清亮回复和胜负乐句。"},
]

static func resolve(value: String) -> String:
	for item in STYLES:
		if item.id == value: return value
	return DEFAULT
