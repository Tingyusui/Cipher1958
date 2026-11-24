# 《密信·1958》—— 黑风口戈壁背景
extends Node2D

const Constants := preload("constants.gd")

const WORLD := Constants.WORLD
const SKY := [Color("f4dfae"), Color("eec97f"), Color("e0ae62")]
const RIDGES := [Color("c9a06a"), Color("b58753"), Color("9d7043")]

var ground_y := Constants.DEFAULT_GROUND_Y


func _draw() -> void:
	_draw_sky()
	_draw_tents()
	_draw_ridges()
	_draw_ground()
	_draw_haze()
	_draw_vignette()


# ============================================================ 各层

func _draw_sky() -> void:
	var colors := SKY
	for i in range(colors.size() - 1):
		var from := float(i) / float(colors.size() - 1)
		var to := float(i + 1) / float(colors.size() - 1)
		draw_rect(
			Rect2(0, WORLD.y * from, WORLD.x, WORLD.y * (to - from) + 1.0),
			(colors[i] as Color).lerp(colors[i + 1], 0.5)
		)
	var sun_pos := Vector2(1010, 190)
	var sun := Color(Color("ffecbe"), 0.95)
	for ring in range(6, 0, -1):
		draw_circle(sun_pos, 46.0 * ring * 1.2, Color(sun, sun.a * 0.06 * ring))
	draw_circle(sun_pos, 46.0, sun)


func _draw_ridges() -> void:
	for index in 3:
		var base_y := 430.0 + index * 70.0
		var amplitude := 70.0 - index * 15.0
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("gobi") + index * 977
		var color: Color = RIDGES[index]
		color.a = [0.55, 0.75, 0.92][index]
		var points := PackedVector2Array([Vector2(-40, WORLD.y)])
		var x := -40.0
		while x <= WORLD.x + 40.0:
			points.append(Vector2(x, base_y - sin(x * 0.004 + rng.randf() * 2.0) * amplitude * rng.randf_range(0.4, 1.0)))
			x += 40.0
		points.append(Vector2(WORLD.x + 40, WORLD.y))
		draw_colored_polygon(points, color)


func _draw_tents() -> void:
	var color := Color(Color("b9a17c"), 0.85)
	for tent in [Vector2(520, 566), Vector2(600, 570), Vector2(1080, 562)]:
		var half := 46.0 if tent.x < 1000.0 else 40.0
		draw_colored_polygon(
			PackedVector2Array([tent + Vector2(-half, 0), tent + Vector2(0, -half * 0.82), tent + Vector2(half, 0)]),
			color
		)
	# 观测塔
	draw_rect(Rect2(200, 470, 10, 100), Color(0.27, 0.20, 0.14, 0.8))
	draw_rect(Rect2(232, 470, 10, 100), Color(0.27, 0.20, 0.14, 0.8))
	draw_rect(Rect2(196, 466, 52, 8), Color(0.27, 0.20, 0.14, 0.8))


func _draw_ground() -> void:
	var height := WORLD.y - ground_y + 60.0
	var ground := Color("c79a5f").lerp(Color("a97c44"), 0.5)
	draw_rect(Rect2(-40, ground_y, WORLD.x + 80, height + 1.0), ground)
	draw_line(Vector2(-40, ground_y), Vector2(WORLD.x + 40, ground_y), Color(0.35, 0.25, 0.16, 0.55), 3.0)
	# 地表纹理
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 90:
		draw_rect(
			Rect2(rng.randf() * WORLD.x, ground_y + 6 + rng.randf() * 80, 12 + rng.randf() * 26, 2),
			Color(0.35, 0.25, 0.16, 0.18)
		)


func _draw_haze() -> void:
	var haze := Color(Color("f4dfae"), 0.55)
	for i in 14:
		var t := float(i) / 13.0
		draw_rect(Rect2(0, 380 + t * 280, WORLD.x, 22), Color(haze, haze.a * t * 0.12))


func _draw_vignette() -> void:
	# 旧纸质感：一层稀薄纸色 + 四角压暗（对应 H5 的 paper pattern + vignette）
	draw_rect(Rect2(Vector2.ZERO, WORLD), Color(0.96, 0.90, 0.83, 0.06))
	for i in 10:
		var t := float(i) / 10.0
		var inset := t * 90.0
		draw_rect(
			Rect2(inset, inset, WORLD.x - inset * 2, WORLD.y - inset * 2),
			Color(0.24, 0.16, 0.10, 0.05), false, 12.0
		)
