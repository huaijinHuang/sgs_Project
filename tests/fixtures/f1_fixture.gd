## 测试夹具：为 F1 测试套件提供一致的会话与内容装配。
##
## 依据：A v1.6 7.8（分层测试）；B v1.0 第 9 章（测试入口与正式入口隔离）、第 11 章 F1。
##
## 测试一律经 create_default_test_session（专用测试入口）建立会话：
## 它会加载显式标记的测试宝物数据、写入测试会话标识，并照常执行 160 张牌表与区域类型校验。
extends RefCounted

const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")

## F1 测试使用的默认种子。
const DEFAULT_SEED := 20260929
## F1 测试使用的默认席位数（F1 只建立角色区域，不解释身份配置）。
const DEFAULT_SEATS := 4


## 加载内容（include_test_fixture=true 时含测试宝物）。
## 加载错误与内容加载共用同一个 Array 对象（引用类型），因此这里能读到真实错误。
static func load_content(include_test_fixture: bool) -> Dictionary:
	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(include_test_fixture, errors)
	content["load_errors"] = errors
	return content


## 断言会话已建立；未建立时记录失败并返回 false，调用方必须立即 ctx.end_test() 并 return。
## 否则后续对 session.state / zones / journal 的访问会变成 null 调用，
## 让用例在运行期异常中止而不是清楚地失败。
static func require_ready(session: RefCounted, ctx: RefCounted, label: String) -> bool:
	if session != null and session.ready:
		return true
	var reason := "session 为 null"
	if session != null:
		reason = String(session.setup_error)
	ctx.check(false, "%s：测试会话未建立（%s）" % [label, reason])
	return false


## 建立一个测试会话；失败时返回的会话 ready 为 false，可由用例断言失败原因。
static func new_test_session(seed_value: int = DEFAULT_SEED, seat_count: int = DEFAULT_SEATS) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	session.create_default_test_session(seed_value, seat_count)
	return session


## 建立一个正式会话（用于验证正式入口拒绝测试内容等行为）。
static func new_formal_session(seed_value: int = DEFAULT_SEED, seat_count: int = DEFAULT_SEATS) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	session.create_default_session(seed_value, seat_count)
	return session


## 在主牌堆中按牌名取实体牌 ID。
static func instance_ids_by_definition(instances: Array, definition_id: StringName) -> Array:
	var result: Array = []
	for instance in instances:
		if instance.definition_id == definition_id:
			result.append(instance.instance_id)
	result.sort()
	return result


## 按装备位取实体牌 ID。
static func instance_ids_by_slot(instances: Array, catalog: RefCounted, slot: int) -> Array:
	var result: Array = []
	for instance in instances:
		if catalog.equip_slot_of(instance.definition_id) == slot:
			result.append(instance.instance_id)
	result.sort()
	return result


## 按花色与点数取实体牌 ID。
static func instance_id_by_face(
	instances: Array, definition_id: StringName, suit: int, rank: int
) -> int:
	for instance in instances:
		if instance.definition_id == definition_id and instance.suit == suit and instance.rank == rank:
			return instance.instance_id
	return -1
