extends Node

const SCENES := {
	"main_menu": "res://scenes/main_menu.tscn",
	"level_select": "res://scenes/level_select.tscn",
	"story_archive": "res://scenes/story_archive.tscn",
	"settings": "res://scenes/settings.tscn",
	"game_level": "res://scenes/game_level.tscn",
}

const LEVELS := [
	{
		"title": "第一关：戈壁滩的呼唤",
		"story": "1958年，一群科学家踏上了戈壁滩这片荒芜之地。他们肩负着国家的重托，要在这片不毛之地上创造奇迹……",
		"mechanic": "核心机制：学会基础发射，命中目标",
	},
	{
		"title": "第二关：校园初建",
		"story": "中科大初建，百废待兴。先辈们一边建设校园，一边推进科研攻关……",
		"mechanic": "核心机制：利用反弹，击碎木板",
	},
	{
		"title": "第三关：实验室风云",
		"story": "实验室里灯火通明，数据与图纸堆满桌面。关键实验的成败在此一举……",
		"mechanic": "核心机制：借助机关，连环命中",
	},
	{
		"title": "第四关：蘑菇云升起",
		"story": "戈壁深处，一声巨响震撼天地。蘑菇云升起，举世皆惊……",
		"mechanic": "核心机制：精准发射，一锤定音",
	},
	{
		"title": "第五关：密信传承",
		"story": "时光流转，那封密信再次被打开。先辈的精神，将由你传承下去……",
		"mechanic": "核心机制：综合考验，致敬先辈",
	},
]

const SETTINGS_PATH := "user://settings.cfg"

var current_level := 1
var max_unlocked_level := 1
var score := 0
var shots := 3
var settings := {
	"music_volume": 70,
	"sfx_volume": 80,
	"graphics_quality": 1,
	"language": 0,
}


func _ready() -> void:
	load_settings()


func switch_scene(scene_name: String) -> void:
	if not SCENES.has(scene_name):
		push_error("未知场景: %s" % scene_name)
		return
	get_tree().change_scene_to_file(SCENES[scene_name])


func get_level(level: int) -> Dictionary:
	return LEVELS[clampi(level, 1, LEVELS.size()) - 1]


func start_level(level: int) -> void:
	current_level = level
	score = 0
	shots = 3
	switch_scene("game_level")


func reset_level() -> void:
	score = 0
	shots = 3


func complete_level() -> void:
	max_unlocked_level = maxi(max_unlocked_level, current_level + 1)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for key in settings:
		settings[key] = config.get_value("settings", key, settings[key])


func save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("settings", key, settings[key])
	config.save(SETTINGS_PATH)
