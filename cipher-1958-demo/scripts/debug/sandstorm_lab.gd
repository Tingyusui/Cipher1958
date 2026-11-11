# 《密信·1958》Godot 原型 —— 黑风口调试台（不进玩家流程）
#
# 与 auto_play.tscn 同职责，但装载独立场景 sandstorm.tscn（不动原 auto_play 场景）：
#   godot --headless --path . res://scenes/debug/sandstorm_lab.tscn -- --shots="45:1;50:1"
# 输出与 auto_play 相同的 OUTCOME 行；--trace=1 额外打印构件摧毁顺序。
extends Node

const LEVEL_SCENE := preload("res://scenes/game/sandstorm.tscn")
const AUTO_PLAY := preload("res://scripts/debug/auto_play.gd")
const ARGS := preload("res://scripts/debug/auto_play_scene.gd")

var level: Node = null


func _ready() -> void:
	Save.use_memory_only()
	var args := ARGS.parse_args()
	Game.level_id = int(args.get("level", 6))
	level = LEVEL_SCENE.instantiate()
	add_child(level)
	await get_tree().process_frame
	if str(args.get("trace", "0")) == "1":
		level.blocks.block_destroyed.connect(func(payload: Dictionary) -> void:
			print("DESTROY %s" % JSON.stringify(payload)))

	var shots := ARGS.parse_shots(str(args.get("shots", "45:1.0")))
	var auto := AUTO_PLAY.new()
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
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if report["won"] else 1)
