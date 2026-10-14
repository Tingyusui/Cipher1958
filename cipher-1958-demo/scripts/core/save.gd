# 《密信·1958》Godot 原型 —— 存档与队首推导
#
# 由 h5-demo/js/core/save.js 迁移而来，存档结构与 H5 完全一致（同一份 JSON 语义）：
#
#   {
#     "version": 1,
#     "maxUnlocked": 1,
#     "levels": { "1": { cleared: true, stars: 3, best: 1120, attempts: 2 } },
#     "settings": { musicVolume, sfxVolume, quality, language },
#     "stats": { shots, destroyed },
#     "updatedAt": <毫秒时间戳>
#   }
#
# 版本不符 / 解析失败一律回落到默认存档（避免脏数据），落盘失败只告警不抛错。
# 纯逻辑：不继承 Node、不引用 autoload，可被 tools/godot-check.sh 单独静态检查。
#
# 注意：本文件只提供「存档数据 + 队首推导」，**不接管** cipher-1958-demo 现有的
# GameManager 设置持久化与 UI 流程 —— 那属于 v0.2 界面返工，不在本次玩法内核迁移范围内。
class_name C1958Save
extends RefCounted

## 存档格式版本；与 H5 的 `Save.VERSION` 一致，便于两端存档互认。
const VERSION := 1

## 存档文件名（对应 H5 的 localStorage key `cipher1958.save.v1`）。
const FILE_PATH := "user://cipher1958.save.v1.json"

## 全部密信已送达时 queue_head 的返回值。
const NO_LETTER := -1

const DEFAULT_SETTINGS := {
	"musicVolume": 60,
	"sfxVolume": 80,
	"quality": "medium",
	"language": "zh",
}


## 返回一份默认存档。
static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"maxUnlocked": 1,
		"levels": {},
		"settings": DEFAULT_SETTINGS.duplicate(true),
		"stats": {"shots": 0, "destroyed": 0},
		"updatedAt": 0,
	}


## 归一化：字段缺失补默认、类型不对回默认、版本不符整份丢弃。
static func normalize(data: Variant) -> Dictionary:
	var base := defaults()
	if not (data is Dictionary):
		return base
	var source: Dictionary = data
	if int(source.get("version", -1)) != VERSION:
		return base  # 版本不符则重来，避免脏数据

	base["maxUnlocked"] = maxi(1, int(source.get("maxUnlocked", 1)))

	var levels: Variant = source.get("levels", null)
	base["levels"] = levels if levels is Dictionary else {}

	var settings: Variant = source.get("settings", null)
	if settings is Dictionary:
		for key: String in DEFAULT_SETTINGS.keys():
			if (settings as Dictionary).has(key):
				(base["settings"] as Dictionary)[key] = (settings as Dictionary)[key]

	var stats: Variant = source.get("stats", null)
	if stats is Dictionary:
		base["stats"] = {
			"shots": int((stats as Dictionary).get("shots", 0)),
			"destroyed": int((stats as Dictionary).get("destroyed", 0)),
		}

	base["updatedAt"] = int(source.get("updatedAt", 0))
	return canonicalize_numbers(base)


## 把「值上是整数」的 float 收敛回 int，并按键名排序输出。
##
## 为什么要收敛：Godot 的 `JSON.parse_string` 把所有数字都读成 float，
## 于是「H5 写入 60 → Godot 读进来再写回」会变成 60.0，存档在两端之间来回一趟就漂移。
## 为什么要排序：Godot 的 Dictionary 不保证键序，排序后落盘结果才是确定的，
## 便于 diff 与两端互认。这里在归一化与落盘前各做一次。
static func canonicalize_numbers(value: Variant) -> Variant:
	if value is Dictionary:
		var source: Dictionary = value
		var keys: Array = source.keys()
		keys.sort()
		var out := {}
		for key: Variant in keys:
			out[key] = canonicalize_numbers(source[key])
		return out
	if value is Array:
		var arr := []
		for item: Variant in (value as Array):
			arr.append(canonicalize_numbers(item))
		return arr
	if value is float:
		var number := value as float
		if is_finite(number) and number == floor(number) and absf(number) < 9.0e15:
			return int(number)
	return value


# ============================================================ 读写

## 从磁盘读取存档；文件不存在或损坏时返回默认存档。
static func load_data(path: String = FILE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return defaults()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("[C1958Save] 存档打开失败，使用默认存档：%s" % path)
		return defaults()
	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_warning("[C1958Save] 存档解析失败，使用默认存档：%s" % path)
		return defaults()
	return normalize(parsed)


## 写入存档，回填 version 与 updatedAt，返回写入后的数据。
static func save_data(data: Dictionary, path: String = FILE_PATH) -> Dictionary:
	data["version"] = VERSION
	data["updatedAt"] = now_ms()
	var canonical: Dictionary = canonicalize_numbers(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("[C1958Save] 存档写入失败：%s" % path)
		return data
	file.store_string(JSON.stringify(canonical))
	file.close()
	return data


## 删除存档并返回默认存档。
static func reset_data(path: String = FILE_PATH) -> Dictionary:
	if FileAccess.file_exists(path):
		var dir := DirAccess.open(path.get_base_dir())
		if dir != null:
			dir.remove(path)
		else:
			# 退路：用 FileAccess 打开覆盖为空文件，避免直接崩在权限问题上
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_string("")
				file.close()
	return defaults()


## 当前时间戳（毫秒），与 H5 的 `Date.now()` 语义一致。
static func now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


# ============================================================ 业务便捷方法

## 取某封密信的记录；没有记录时返回未通关的空记录。
static func level_record(data: Dictionary, level_id: int) -> Dictionary:
	var levels: Dictionary = data.get("levels", {})
	var key := str(level_id)
	if levels.has(key) and levels[key] is Dictionary:
		var record: Dictionary = levels[key]
		return {
			"cleared": bool(record.get("cleared", false)),
			"stars": int(record.get("stars", 0)),
			"best": int(record.get("best", 0)),
			"attempts": int(record.get("attempts", 0)),
		}
	return {"cleared": false, "stars": 0, "best": 0, "attempts": 0}


## 记录一次关卡结果，返回 {record, isNewBest, unlockedLevel}。
## - stars / best 取历史最好值（不清空既有成绩）
## - attempts 累加
## - 通关则解锁下一封（不超过密信总数）
static func record_result(data: Dictionary, level_id: int, result: Dictionary, path: String = FILE_PATH) -> Dictionary:
	var levels: Dictionary = data.get("levels", {})
	var key := str(level_id)
	var record := level_record(data, level_id)

	var score := int(result.get("score", 0))
	var is_new_best := score > int(record["best"])
	record["cleared"] = bool(record["cleared"]) or bool(result.get("won", false))
	record["stars"] = maxi(int(record["stars"]), int(result.get("stars", 0)))
	record["best"] = maxi(int(record["best"]), score)
	record["attempts"] = int(record["attempts"]) + 1
	levels[key] = record
	data["levels"] = levels

	var unlocked_level := 0
	if bool(result.get("won", false)):
		var next := level_id + 1
		if next <= C1958Levels.count() and int(data.get("maxUnlocked", 1)) < next:
			data["maxUnlocked"] = next
			unlocked_level = next

	save_data(data, path)
	return {"record": record, "isNewBest": is_new_best, "unlockedLevel": unlocked_level}


static func is_unlocked(data: Dictionary, level_id: int) -> bool:
	return level_id <= int(data.get("maxUnlocked", 1))


## 当前密信（队首）：存档中尚未通关的下一封。
##
## **必须**由「已完成记录」推导，而不是读 maxUnlocked —— 这样即使存档被改乱，
## 队首依然稳定可复现（README E-2 / E-17）。
## 全部密信已送达时返回 NO_LETTER（主界面据此显示空信封，M-5）。
static func queue_head(data: Dictionary) -> int:
	for id in range(1, C1958Levels.count() + 1):
		if not bool(level_record(data, id)["cleared"]):
			return id
	return NO_LETTER


static func is_all_delivered(data: Dictionary) -> bool:
	return queue_head(data) == NO_LETTER


## 已归档（已通关）的密信数量
static func cleared_count(data: Dictionary) -> int:
	var n := 0
	for id in range(1, C1958Levels.count() + 1):
		if bool(level_record(data, id)["cleared"]):
			n += 1
	return n


## 已归档密信的星级总和
static func total_stars(data: Dictionary) -> int:
	var levels: Dictionary = data.get("levels", {})
	var total := 0
	for key: String in levels.keys():
		if levels[key] is Dictionary:
			total += int((levels[key] as Dictionary).get("stars", 0))
	return total
