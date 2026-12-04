extends RefCounted
enum CardClass {
	BASIC ,
	TRICK ,
	EQUIPMENT ,
	TREASURE ,
}
enum TrickTiming {
	NOT_APPLICABLE ,
	INSTANT ,
	DELAYED ,
}
enum EquipSlot {
	NOT_APPLICABLE ,
	WEAPON ,
	ARMOR ,
	MOUNT_PLUS ,
	MOUNT_MINUS ,
}
enum DamageAttribute {
	NONE ,
	NORMAL ,
	FIRE ,
	THUNDER ,
}
enum Suit {
	SPADE ,
	HEART ,
	CLUB ,
	DIAMOND ,
}
const SUIT_NONE := -1
const RANK_NONE := -1
const RANK_MIN := 1
const RANK_MAX := 13
enum ZoneKind {
	MAIN_DECK ,
	DISCARD_PILE ,
	PROCESSING ,
	OUT_OF_GAME ,
	HAND ,
	EQUIPMENT ,
	TREASURE ,
	JUDGMENT ,
}
const EQUIPMENT_SLOT_COUNT := 4
const CAPACITY_UNLIMITED := -1
const CARD_CLASS_TOKENS := {
	'basic' : CardClass . BASIC ,
	'trick' : CardClass . TRICK ,
	'equipment' : CardClass . EQUIPMENT ,
	'treasure' : CardClass . TREASURE ,
}
const TRICK_TIMING_TOKENS := {
	'instant' : TrickTiming . INSTANT ,
	'delayed' : TrickTiming . DELAYED ,
}
const EQUIP_SLOT_TOKENS := {
	'weapon' : EquipSlot . WEAPON ,
	'armor' : EquipSlot . ARMOR ,
	'mount_plus' : EquipSlot . MOUNT_PLUS ,
	'mount_minus' : EquipSlot . MOUNT_MINUS ,
}
const DAMAGE_ATTRIBUTE_TOKENS := {
	'none' : DamageAttribute . NONE ,
	'normal' : DamageAttribute . NORMAL ,
	'fire' : DamageAttribute . FIRE ,
	'thunder' : DamageAttribute . THUNDER ,
}
const ZONE_KIND_TOKENS := {
	'main_deck' : ZoneKind . MAIN_DECK ,
	'discard_pile' : ZoneKind . DISCARD_PILE ,
	'processing' : ZoneKind . PROCESSING ,
	'out_of_game' : ZoneKind . OUT_OF_GAME ,
	'hand' : ZoneKind . HAND ,
	'equipment' : ZoneKind . EQUIPMENT ,
	'treasure' : ZoneKind . TREASURE ,
	'judgment' : ZoneKind . JUDGMENT ,
}
const SUIT_TOKENS := {
	'黑桃' : Suit . SPADE ,
	'红桃' : Suit . HEART ,
	'梅花' : Suit . CLUB ,
	'方块' : Suit . DIAMOND ,
}
const RANK_TOKENS := {
	'A' : 1 ,
	'2' : 2 ,
	'3' : 3 ,
	'4' : 4 ,
	'5' : 5 ,
	'6' : 6 ,
	'7' : 7 ,
	'8' : 8 ,
	'9' : 9 ,
	'10' : 10 ,
	'J' : 11 ,
	'Q' : 12 ,
	'K' : 13 ,
}
const SUIT_LABELS := [ '黑桃' , '红桃' , '梅花' , '方块' ]
const CARD_CLASS_LABELS := [ '基本牌' , '锦囊牌' , '装备牌' , '宝物牌' ]
const EQUIP_SLOT_LABELS := [ '不适用' , '武器' , '防具' , '加一马' , '减一马' ]
const ZONE_KIND_LABELS := [
	'主牌堆' , '弃牌堆' , '处理区' , '场外牌堆' , '手牌区' , '装备区' , '宝物区' , '判定区' ,
]
const TARGET_KIND_TOKENS := [
	'none' , 'self' , 'one' , 'one_other' , 'one_or_two' , 'all' , 'all_others' , 'one_effect' ,
]
const TARGET_RANGE_TOKENS := [
	'none' , 'distance_1' , 'attack_range' ,
]
const TARGET_REQUIRE_TOKENS := [
	'alive' ,
	'wounded' ,
	'has_cards' ,
	'has_hand_cards' ,
	'has_equipped_weapon' ,
	'has_legal_slash_target' ,
	'trick_effect_in_response_window' ,
]
static func card_class_from_token ( token : String ) -> int :
	return int ( CARD_CLASS_TOKENS . get ( token , -1 ) )
static func trick_timing_from_token ( token : String ) -> int :
	return int ( TRICK_TIMING_TOKENS . get ( token , -1 ) )
static func equip_slot_from_token ( token : String ) -> int :
	return int ( EQUIP_SLOT_TOKENS . get ( token , -1 ) )
static func damage_attribute_from_token ( token : String ) -> int :
	return int ( DAMAGE_ATTRIBUTE_TOKENS . get ( token , -1 ) )
static func zone_kind_from_token ( token : String ) -> int :
	return int ( ZONE_KIND_TOKENS . get ( token , -1 ) )
static func suit_from_token ( token : String ) -> int :
	return int ( SUIT_TOKENS . get ( token , SUIT_NONE ) )
static func rank_from_token ( token : String ) -> int :
	return int ( RANK_TOKENS . get ( token , RANK_NONE ) )
static func is_valid_suit ( suit : int ) -> bool :
	return suit >= Suit . SPADE and suit <= Suit . DIAMOND
static func is_valid_rank ( rank : int ) -> bool :
	return rank >= RANK_MIN and rank <= RANK_MAX
static func is_character_zone ( kind : int ) -> bool :
	return kind == ZoneKind . HAND or kind == ZoneKind . EQUIPMENT or kind == ZoneKind . TREASURE or kind == ZoneKind . JUDGMENT
static func card_class_label ( card_class : int ) -> String :
	if card_class < 0 or card_class >= CARD_CLASS_LABELS . size ( ) :
		return '未知大类(%d)' % card_class
	return CARD_CLASS_LABELS [ card_class ]
static func zone_kind_label ( kind : int ) -> String :
	if kind < 0 or kind >= ZONE_KIND_LABELS . size ( ) :
		return '未知区域(%d)' % kind
	return ZONE_KIND_LABELS [ kind ]
static func suit_label ( suit : int ) -> String :
	if not is_valid_suit ( suit ) :
		return '无花色'
	return SUIT_LABELS [ suit ]
static func rank_label ( rank : int ) -> String :
	if not is_valid_rank ( rank ) :
		return '无点数'
	for token in RANK_TOKENS . keys ( ) :
		if int ( RANK_TOKENS [ token ] ) == rank :
			return String ( token )
	return '?%d' % rank
