## 正式任务只读发行顺序表和任务包。自检可以装入独立的内存目录。
class_name C1958Missions
extends RefCounted

const ROOT := "res://missions/"
const MAIN := "rongjin"
## 作者目录决定线路，发行表只决定各线内顺序。值为收到邀请所需的主线完成数。
const SIDE_ROUTES := {"qp0901": 3, "flyto": 6}
static var _catalog: Array[Dictionary] = []
static var _loaded := false


static func list() -> Array[Dictionary]:
	if not _loaded:
		_loaded = true
		var order: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "release_order.json"))
		if not order is Array:
			push_error("发行顺序表无法读取")
			return _catalog
		var seen := {}
		for key: Variant in order:
			var mission := load_package(str(key))
			if mission.is_empty():
				continue
			if mission.get("draft", true) or seen.has(mission.id):
				push_error("发行任务仍为草稿或 ID 重复：%s" % key)
				continue
			seen[mission.id] = true
			_catalog.append(mission)
	return _catalog.duplicate(true)


static func load_package(key: String) -> Dictionary:
	var pattern := RegEx.create_from_string("^(rongjin|qp0901|flyto)/[a-z0-9]+(-[a-z0-9]+)*$")
	if key != "framework/sample" and pattern.search(key) == null:
		push_error("任务包标识无效：%s" % key)
		return {}
	var folder := ROOT + key + "/"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + "mission.json"))
	if not parsed is Dictionary or not parsed.get("id") is float or parsed.id <= 0 \
			or parsed.id != floor(parsed.id) or not ResourceLoader.exists(folder + "level.tscn", "PackedScene"):
		push_error("任务包缺少有效的描述文件或入口场景：%s" % key)
		return {}
	var mission: Dictionary = parsed
	mission["id"] = int(mission.id)
	var author := key.get_slice("/", 0)
	mission["route"] = author if SIDE_ROUTES.has(author) else MAIN
	mission["scene"] = folder + "level.tscn"
	return mission


static func use_fixture(catalog: Array[Dictionary]) -> void:
	_catalog = catalog.duplicate(true)
	_loaded = true


static func ids(route: String = "") -> Array[int]:
	if not _loaded:
		list()
	var result: Array[int] = []
	for mission in _catalog:
		if route.is_empty() or mission.get("route", MAIN) == route:
			result.append(mission.id)
	return result


static func route_for(id: int) -> String:
	return get_level(id).get("route", MAIN)


static func get_level(id: int) -> Dictionary:
	if not _loaded:
		list()
	for mission in _catalog:
		if mission.id == id:
			return mission.duplicate(true)
	return {}
