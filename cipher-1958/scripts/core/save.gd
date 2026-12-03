## 正式版存档。稳定任务 ID 保留旧记录，投递顺序由当前目录推导。
extends Node

const PATH := "user://save.json"
const LEGACY_FOLDER := "密信·1958（原型）"
const VERSION := 1
const QUALITY_FILTERS := [
	Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST,
	Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR,
	Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
]

## 关卡结果落盘、进度变化后发出，界面据此刷新
signal progress_changed
signal setting_changed(key: String)

var data: Dictionary = {}
## 自检、导航探针与截图必须只改内存，不能覆盖玩家的正式存档。
var persistence_enabled := true


func use_memory_only() -> void:
	persistence_enabled = false
	data = defaults()
	_apply_quality()
	progress_changed.emit()


func _ready() -> void:
	data = load_data()
	_apply_quality()


# ============================================================ 读写

static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"levels": {},
		"settings": {
			"music_volume": 60,
			"sfx_volume": 80,
			"quality": 1,
			"language": 0,
		},
		"stats": {"shots": 0, "destroyed": 0},
	}


func load_data() -> Dictionary:
	var old_path := ProjectSettings.globalize_path(PATH).get_base_dir().get_base_dir() \
		.path_join(LEGACY_FOLDER).path_join("save.json")
	for candidate in [PATH, PATH + ".bak", old_path]:
		var loaded := _read_save(candidate)
		if not loaded.is_empty():
			return loaded
	return defaults()


static func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return normalize(json.data)


static func normalize(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var version: Variant = raw.get("version")
	if not (version is int or version is float) or version != VERSION:
		return {}
	var base := defaults()
	var levels: Variant = raw.get("levels")
	if levels is Dictionary:
		for key: Variant in levels:
			if not key is String or not key.is_valid_int() or int(key) <= 0 or str(int(key)) != key:
				continue
			var rec: Variant = levels[key]
			if rec is Dictionary:
				var cleared: Variant = rec.get("cleared")
				base.levels[key] = {
					"cleared": cleared is bool and cleared,
					"stars": _bounded_int(rec.get("stars"), 0, 3),
					"best": _bounded_int(rec.get("best")),
					"attempts": _bounded_int(rec.get("attempts")),
				}
	var options: Variant = raw.get("settings")
	if options is Dictionary:
		base.settings.music_volume = _bounded_int(options.get("music_volume"), 60, 100)
		base.settings.sfx_volume = _bounded_int(options.get("sfx_volume"), 80, 100)
		base.settings.quality = _bounded_int(options.get("quality"), 1, 2)
		base.settings.language = _bounded_int(options.get("language"), 0, 1)
	var stats: Variant = raw.get("stats")
	if stats is Dictionary:
		for key in ["shots", "destroyed"]:
			base.stats[key] = _bounded_int(stats.get(key))
	return base


static func _bounded_int(value: Variant, fallback: int = 0, limit: int = 2147483647) -> int:
	if value is int or value is float:
		if is_finite(float(value)):
			return int(clampf(float(value), 0, limit))
	return fallback


func save_data(reset_backup: bool = false) -> void:
	if not persistence_enabled:
		return
	var previous := _read_save(PATH)
	if not reset_backup and not previous.is_empty() and not _write_atomic(PATH + ".bak", previous):
		push_warning("无法更新存档备份")
	if not _write_atomic(PATH, data):
		push_warning("无法写入存档：%s" % PATH)
		return
	if (reset_backup or _read_save(PATH + ".bak").is_empty()) and not _write_atomic(PATH + ".bak", data):
		push_warning("无法写入存档备份")


static func _write_atomic(path: String, contents: Dictionary) -> bool:
	var target := ProjectSettings.globalize_path(path)
	var temp := "%s.%d.tmp" % [target, OS.get_process_id()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify(contents, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if written and error == OK and DirAccess.rename_absolute(temp, target) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false


func reset() -> void:
	var settings: Dictionary = data.get("settings", defaults()["settings"])
	data = defaults()
	data["settings"] = settings     # 清进度保留音效偏好
	save_data(true)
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
	for id in C1958Missions.ids():
		if not bool(record(id).get("cleared", false)):
			return id
	return 0


func all_delivered() -> bool:
	return queue_head() == 0


## 已归档（已通关）的密信数量
func cleared_count() -> int:
	var n := 0
	for id in C1958Missions.ids():
		if bool(record(id).get("cleared", false)):
			n += 1
	return n


## 已归档密信的星级合计
func total_stars() -> int:
	var sum := 0
	for id in C1958Missions.ids():
		sum += int(record(id).get("stars", 0))
	return sum


func settings() -> Dictionary:
	return data.get("settings", defaults()["settings"])


# ============================================================ 写回

## 记录一次密信结果。返回 {is_new_best, unlocked_level}。
func record_result(level_id: int, result: Dictionary) -> Dictionary:
	var previous_head := queue_head()
	var key := str(level_id)
	var levels: Dictionary = data["levels"]
	var rec: Dictionary = levels.get(key, {"cleared": false, "stars": 0, "best": 0, "attempts": 0})
	var score := _bounded_int(result.get("score"))
	var is_new_best := score > int(rec.get("best", 0))
	rec["cleared"] = bool(rec.get("cleared", false)) or bool(result.get("won", false))
	rec["stars"] = maxi(int(rec.get("stars", 0)), _bounded_int(result.get("stars"), 0, 3))
	rec["best"] = maxi(int(rec.get("best", 0)), score)
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	levels[key] = rec
	data["levels"] = levels

	# 通关即推进队首：这一封写进 cleared 之后，队首自然前移到下一封（E-16）
	var unlocked := 0
	if bool(result.get("won", false)):
		var next_head := queue_head()
		if next_head != previous_head:
			unlocked = next_head

	var stats: Dictionary = data.get("stats", {"shots": 0, "destroyed": 0})
	stats["shots"] = int(stats.get("shots", 0)) + int(result.get("shots_used", 0))
	stats["destroyed"] = int(stats.get("destroyed", 0)) \
		+ int(result.get("targets_destroyed", 0)) + int(result.get("blocks_destroyed", 0))
	data["stats"] = stats

	save_data()
	progress_changed.emit()
	return {"is_new_best": is_new_best, "unlocked_level": unlocked}


func set_setting(key: String, value: Variant) -> void:
	var options: Dictionary = data["settings"]
	var changed: bool = options.get(key) != value
	options[key] = value
	if key == "quality":
		_apply_quality()
	save_data()
	if changed:
		setting_changed.emit(key)


func _apply_quality() -> void:
	var quality := int(settings().get("quality", 1))
	get_tree().root.canvas_item_default_texture_filter = QUALITY_FILTERS[quality]
