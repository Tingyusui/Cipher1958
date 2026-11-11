# 《密信·1958》Godot 原型 —— 自动演示 / 无渲染自检场景
#
# 把 level.tscn 与 AutoPlay 组装起来，给「无渲染自检」和「编辑器里看自动打靶」共用。
# 参数由命令行传入：--level=N --shots="角度:力度;..." [--tries=N]
#   例：godot --headless --path . res://scenes/debug/auto_play.tscn -- --level=1 --shots="27:0.9"
#
# 注意：无渲染运行**不会快进物理** —— 一局仍按 120 Hz 的真实时间推进，
# 因此自检脚本要给它足够的墙钟时间（见 tools/godot-arena.sh）。
extends Node

const LEVEL_SCENE := preload("res://scenes/game/level.tscn")
const AUTO_PLAY := preload("res://scripts/debug/auto_play.gd")

var level: Node = null


func _ready() -> void:
	Save.use_memory_only()
	C1958Missions.use_fixture(C1958Levels.list())
	var args := parse_args()
	Game.level_id = int(args.get("level", 1))
	level = LEVEL_SCENE.instantiate()
	add_child(level)
	await get_tree().process_frame

	var shots := parse_shots(str(args.get("shots", "27:0.9")))
	var auto := AUTO_PLAY.new()
	auto.name = "AutoPlay"
	add_child(auto)
	var report: Dictionary = await auto.run(level, shots, int(args.get("tries", 1)), false)
	print("OUTCOME %s" % JSON.stringify({
		"level": report["level"],
		"won": report["won"],
		"tries": report["tries"],
		"score": report.get("score", 0),
		"stars": report.get("stars", 0),
		"targets_left": report.get("targets_left", 0),
		"shots_used": report.get("shots_used", 0),
	}))
	# 注意：`--headless` 并不会让 OS.has_feature("headless") 为真（实测 4.7.2），
	# 要靠 DisplayServer 的实际实现名判断，否则无渲染自检会一直挂着不退出。
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if report["won"] else 1)


## 解析 `--key=value` 形式的命令行参数。
static func parse_args() -> Dictionary:
	var out := {}
	for raw in OS.get_cmdline_user_args():
		var text := str(raw)
		if not text.begins_with("--") or not text.contains("="):
			continue
		var parts := text.substr(2).split("=", true, 1)
		out[parts[0]] = parts[1]
	return out


## 解析 "27:0.9;35:1.0" → [{angle, power}, ...]
static func parse_shots(spec: String) -> Array:
	var shots: Array = []
	for piece in spec.split(";", false):
		var pair := str(piece).split(":", false)
		if pair.is_empty():
			continue
		shots.append({
			"angle": float(pair[0]),
			"power": float(pair[1]) if pair.size() > 1 else 1.0,
		})
	return shots
