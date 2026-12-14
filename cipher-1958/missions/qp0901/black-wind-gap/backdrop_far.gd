# 《密信·1958》—— 黑风口远端观测区背景
extends Node2D

const Constants := preload("constants.gd")
const OUTPOST := preload("res://assets/art/qp0901/adobe_outpost.png")

const START_X := 1120.0
const INK := Color(0.27, 0.20, 0.14, 0.78)


func _draw() -> void:
	_draw_road()
	_draw_outpost()
	_draw_wind_poles()
	_draw_sign()
	_draw_scrub()


func _draw_road() -> void:
	draw_line(Vector2(1140, 616), Vector2(Constants.WORLD_WIDTH, 610), Color(0.33, 0.23, 0.15, 0.30), 5.0)
	draw_line(Vector2(1140, 626), Vector2(Constants.WORLD_WIDTH, 620), Color(0.96, 0.84, 0.60, 0.18), 2.0)


func _draw_outpost() -> void:
	draw_texture_rect(OUTPOST, Rect2(1998, 520, 136, 72), false)
	draw_line(Vector2(2100, 538), Vector2(2100, 492), INK, 3.0)
	draw_line(Vector2(2100, 500), Vector2(2130, 510), INK, 2.0)
	draw_circle(Vector2(2100, 490), 3.0, Color("8d2f26"))


func _draw_wind_poles() -> void:
	for x in [1304.0, 2172.0]:
		draw_line(Vector2(x, 618), Vector2(x, 480), INK, 3.0)
		draw_line(Vector2(x, 488), Vector2(x + 30, 494), INK, 2.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 30, 486), Vector2(x + 58, 494), Vector2(x + 30, 502),
		]), Color(0.77, 0.36, 0.22, 0.55))
	draw_line(Vector2(1370, 618), Vector2(1370, 432), Color(0.30, 0.23, 0.17, 0.55), 2.0)
	for offset in [-16.0, 16.0]:
		draw_line(Vector2(1370, 440), Vector2(1370 + offset, 618), Color(0.30, 0.23, 0.17, 0.20), 1.0)


func _draw_sign() -> void:
	draw_line(Vector2(1200, 618), Vector2(1200, 574), INK, 3.0)
	draw_rect(Rect2(1178, 560, 74, 20), Color(0.56, 0.42, 0.27, 0.64))
	draw_rect(Rect2(1178, 560, 74, 20), INK, false, 1.0)
	draw_string(
		ThemeDB.get_project_theme().get_font("font", "Calligraphy"),
		Vector2(1184, 575), "风口观测段", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(0.20, 0.14, 0.10, 0.82)
	)


func _draw_scrub() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19581112
	for i in 46:
		var x := rng.randf_range(START_X, Constants.WORLD_WIDTH - 30.0)
		var y := rng.randf_range(612.0, 690.0)
		var size := rng.randf_range(3.0, 7.0)
		draw_line(Vector2(x, y), Vector2(x - size, y - size * 1.8), Color(0.37, 0.27, 0.17, 0.30), 1.0)
		draw_line(Vector2(x, y), Vector2(x + size, y - size * 1.4), Color(0.37, 0.27, 0.17, 0.30), 1.0)
