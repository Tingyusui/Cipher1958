# 《密信·1958》—— 黑风口戈壁背景
extends Node2D

const Constants := preload("constants.gd")
const StageArt := preload("res://scripts/mission_stage/stage_art.gd")

const WORLD := Vector2(Constants.WORLD_WIDTH, Constants.WORLD.y)

var ground_y := Constants.DEFAULT_GROUND_Y


func _draw() -> void:
	StageArt.draw_distance(self, WORLD)
	_draw_tents()
	StageArt.draw_ground(self, WORLD, ground_y)


# ============================================================ 各层


func _draw_tents() -> void:
	for tent in [Vector2(520, 566), Vector2(600, 570), Vector2(1080, 562)]:
		var half := 46.0 if tent.x < 1000.0 else 40.0
		StageArt.draw_tent(self, Rect2(tent - Vector2(half, half * 0.82), Vector2(half * 2.0, half * 0.82)))
	StageArt.draw_wood(self, Rect2(200, 470, 10, 100))
	StageArt.draw_wood(self, Rect2(232, 470, 10, 100))
	StageArt.draw_wood(self, Rect2(196, 466, 52, 8))
