# 《密信·1958》Godot 原型 —— 存档（autoload 名：Save）
#
# 与 h5-demo/js/core/save.js 同一套语义：
#   { version, levels: {"1": {cleared, stars, best, attempts}}, settings: {...}, stats: {...} }
# 落盘在 user://save.json（H5 用 localStorage，两者互不干扰）。
#
# 「当前密信（队首）」由**已完成记录**推导，而不是读 maxUnlocked —— 这样即使存档被改乱，
# 队首依然稳定可复现（README E-2 / E-17）；全部送达时返回 0（主界面据此显示空信封，M-5）。
extends Node

const PATH := "user://save.json"
const VERSION := 1

## 关卡结果落盘、进度变化后发出，界面据此刷新
signal progress_changed

var data: Dictionary = {}
## 自检、导航探针与截图必须只改内存，不能覆盖玩家的正式存档。
var persistence_enabled := true


func use_memory_only() -> void:
	persistence_enabled = false
	data = defaults()


func _ready() -> void:
	data = load_data()


# ============================================================ 读写

static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"levels": {},
		"settings": {
			"music_volume": 60,
			"sfx_volume": 80,
			"quality": 1,      # 0 低 / 1 中 / 2 高
			"language": 0,     # 0 中文 / 1 English
		},
		"stats": {"shots": 0, "destroyed": 0},
	}


func load_data() -> Dictionary:
	var base := defaults()
	if not FileAccess.file_exists(PATH):
		return base
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return base
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary) or int((parsed as Dictionary).get("version", 0)) != VERSION:
		return base        # 版本不符则重来，避免脏数据
	var raw := parsed as Dictionary
	base["levels"] = raw.get("levels", {})
	for key: String in (base["settings"] as Dictionary).keys():
		if (raw.get("settings", {}) as Dictionary).has(key):
			base["settings"][key] = raw["settings"][key]
	var stats: Dictionary = raw.get("stats", {})
	base["stats"] = {"shots": int(stats.get("shots", 0)), "destroyed": int(stats.get("destroyed", 0))}
	return base


func save_data() -> void:
	if not persistence_enabled:
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("存档写入失败：%s" % PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))


func reset() -> void:
	var settings: Dictionary = data.get("settings", defaults()["settings"])
	data = defaults()
	data["settings"] = settings     # 清进度不清设置（与 H5「设置界面里重置进度」一致）
	save_data()
	progress_changed.emit()


# ============================================================ 便捷读取

## 某一封密信的通关记录
func record(level_id: int) -> Dictionary:
	var levels: Dictionary = data.get("levels", {})
	var found: Variant = levels.get(str(level_id), null)
	if found is Dictionary:
		return found
	return {"cleared": false, "stars": 0, "best": 0, "attempts": 0}


## 当前密信（队首）：尚未通关的下一封；全部送达返回 0。
func queue_head() -> int:
	for id in range(1, C1958Levels.count() + 1):
		if not bool(record(id).get("cleared", false)):
			return id
	return 0


func all_delivered() -> bool:
	return queue_head() == 0


## 已归档（已通关）的密信数量
func cleared_count() -> int:
	var n := 0
	for id in range(1, C1958Levels.count() + 1):
		if bool(record(id).get("cleared", false)):
			n += 1
	return n


## 已归档密信的星级合计
func total_stars() -> int:
	var sum := 0
	for id in range(1, C1958Levels.count() + 1):
		sum += int(record(id).get("stars", 0))
	return sum


func settings() -> Dictionary:
	return data.get("settings", defaults()["settings"])


# ============================================================ 写回

## 记录一次密信结果。返回 {is_new_best, unlocked_level}（与 H5 `recordResult` 同义）。
func record_result(level_id: int, result: Dictionary) -> Dictionary:
	var key := str(level_id)
	var levels: Dictionary = data["levels"]
	var rec: Dictionary = levels.get(key, {"cleared": false, "stars": 0, "best": 0, "attempts": 0})
	var score := int(result.get("score", 0))
	var is_new_best := score > int(rec.get("best", 0))
	rec["cleared"] = bool(rec.get("cleared", false)) or bool(result.get("won", false))
	rec["stars"] = maxi(int(rec.get("stars", 0)), int(result.get("stars", 0)))
	rec["best"] = maxi(int(rec.get("best", 0)), score)
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	levels[key] = rec
	data["levels"] = levels

	# 通关即推进队首：这一封写进 cleared 之后，队首自然前移到下一封（E-16）
	var unlocked := 0
	if bool(result.get("won", false)):
		var head := queue_head()
		if head != 0:
			unlocked = head

	var stats: Dictionary = data.get("stats", {"shots": 0, "destroyed": 0})
	stats["shots"] = int(stats.get("shots", 0)) + int(result.get("shots_used", 0))
	stats["destroyed"] = int(stats.get("destroyed", 0)) \
		+ int(result.get("targets_destroyed", 0)) + int(result.get("blocks_destroyed", 0))
	data["stats"] = stats

	save_data()
	progress_changed.emit()
	return {"is_new_best": is_new_best, "unlocked_level": unlocked}


func set_setting(key: String, value: Variant) -> void:
	(data["settings"] as Dictionary)[key] = value
	save_data()
