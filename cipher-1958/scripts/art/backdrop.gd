# 《密信·1958》Godot 原型 —— 关卡背景（美术留位）
#
# 一个脚本承担五层绘制，顺序与 h5-demo/js/engine/renderer.js 一致：
#   天空渐变 → 光源 → 三层剪影山脊 → 主题专属剪影（帐篷 / 教学楼 / 实验台 / 蘑菇云）
#   → 地面 → 旧纸质感与暗角。
#
# **换位图的唯一入口**：C1958Theme 里对应主题的 `bitmap` 字段填路径，
# 下面 `_draw()` 会整张换成贴图并跳过全部程序化绘制（美术后期接入场景图时用）。
extends Node2D

const WORLD := Vector2(1280, 720)

@export var theme_name := "gobi"
@export var ground_y := 620.0

var _bitmap: Texture2D = null


func setup(new_theme: String, new_ground_y: float) -> void:
	theme_name = new_theme
	ground_y = new_ground_y
	var path := C1958Theme.bitmap_of(theme_name)
	if not path.is_empty() and ResourceLoader.exists(path):
		_bitmap = ResourceLoader.load(path) as Texture2D
	else:
		_bitmap = null
	queue_redraw()


func _draw() -> void:
	if _bitmap != null:
		draw_texture_rect(_bitmap, Rect2(Vector2.ZERO, WORLD), false)
		_draw_ground()
		return
	_draw_sky()
	_draw_feature()
	_draw_ridges()
	_draw_ground()
	_draw_haze()
	_draw_vignette()


# ============================================================ 各层

func _draw_sky() -> void:
	var colors := C1958Theme.sky_colors(theme_name)
	for i in range(colors.size() - 1):
		var from := float(i) / float(colors.size() - 1)
		var to := float(i + 1) / float(colors.size() - 1)
		draw_rect(
			Rect2(0, WORLD.y * from, WORLD.x, WORLD.y * (to - from) + 1.0),
			(colors[i] as Color).lerp(colors[i + 1], 0.5)
		)
	# 光源：一圈光晕 + 一枚日轮（实验室主题不画日轮）
	var theme := C1958Theme.of(theme_name)
	var sun_pos: Vector2 = theme["sun_pos"]
	var sun := Color(theme["sun"])
	sun.a = float(theme["sun_alpha"])
	for ring in range(6, 0, -1):
		draw_circle(sun_pos, 46.0 * ring * 1.2, Color(sun, sun.a * 0.06 * ring))
	if theme_name != "lab":
		draw_circle(sun_pos, float(theme["sun_radius"]), sun)


func _draw_ridges() -> void:
	for index in 3:
		var base_y := 430.0 + index * 70.0
		var amplitude := 70.0 - index * 15.0
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(theme_name) + index * 977
		var color := C1958Theme.ridge_color(theme_name, index)
		color.a = [0.55, 0.75, 0.92][index]
		var points := PackedVector2Array([Vector2(-40, WORLD.y)])
		var x := -40.0
		while x <= WORLD.x + 40.0:
			points.append(Vector2(x, base_y - sin(x * 0.004 + rng.randf() * 2.0) * amplitude * rng.randf_range(0.4, 1.0)))
			x += 40.0
		points.append(Vector2(WORLD.x + 40, WORLD.y))
		draw_colored_polygon(points, color)


func _draw_feature() -> void:
	match str(C1958Theme.of(theme_name)["feature"]):
		"tents":
			_draw_tents()
		"campus":
			_draw_campus()
		"lab":
			_draw_lab()
		"mushroom":
			_draw_mushroom()


func _draw_tents() -> void:
	var color := Color("6d4636") if theme_name == "sunrise" else Color("b9a17c")
	color.a = 0.85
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


func _draw_campus() -> void:
	var near := C1958Theme.ridge_color(theme_name, 2)
	draw_rect(Rect2(360, 392, 300, 180), Color(near, 0.9))
	for row in 3:
		for column in 7:
			draw_rect(Rect2(378 + column * 40, 410 + row * 48, 22, 26), Color(0.94, 0.92, 0.84, 0.35))
	draw_rect(Rect2(486, 356, 48, 36), Color("8d3a30"))     # 门楼
	draw_rect(Rect2(504, 300, 5, 58), Color("c9c2ac"))      # 旗杆
	draw_colored_polygon(
		PackedVector2Array([Vector2(509, 302), Vector2(548, 314), Vector2(509, 326)]),
		Color("b03a2e")
	)


func _draw_lab() -> void:
	draw_rect(Rect2(0, 200, WORLD.x, 420), Color(0.11, 0.12, 0.14, 0.85))
	draw_line(Vector2(0, 250), Vector2(WORLD.x, 250), Color(0.59, 0.63, 0.67, 0.35), 12.0)
	draw_line(Vector2(120, 250), Vector2(120, 470), Color(0.59, 0.63, 0.67, 0.35), 8.0)
	draw_line(Vector2(1120, 250), Vector2(1120, 430), Color(0.59, 0.63, 0.67, 0.35), 8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var origin := Vector2(220 + i * 130, 300)
		draw_rect(Rect2(origin, Vector2(74, 54)), Color(0.16, 0.18, 0.21, 0.9))
		draw_rect(Rect2(origin, Vector2(74, 54)), Color(0.67, 0.75, 0.78, 0.5), false, 2.0)
		draw_line(
			origin + Vector2(37, 50),
			origin + Vector2(23 + rng.randf() * 28, 12 + rng.randf_range(0, 10)),
			Color(0.89, 0.75, 0.47, 0.8), 2.0
		)
	# 吊灯光锥
	draw_colored_polygon(
		PackedVector2Array([Vector2(614, 120), Vector2(666, 120), Vector2(900, 640), Vector2(380, 640)]),
		Color(1.0, 0.91, 0.71, 0.16)
	)
	draw_circle(Vector2(640, 112), 12.0, Color(1.0, 0.94, 0.78, 0.9))


func _draw_mushroom() -> void:
	var center := Vector2(900, 520)
	var top := 296.0
	var smoke := Color(0.36, 0.24, 0.19, 0.42)
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(-30, 0), center + Vector2(-62, top + 34 - center.y),
			center + Vector2(62, top + 34 - center.y), center + Vector2(30, 0),
		]),
		smoke
	)
	for blob in [Vector2(0, 0), Vector2(-72, 14), Vector2(72, 14), Vector2(-42, -18), Vector2(46, -18), Vector2(0, -30)]:
		draw_circle(Vector2(center.x + blob.x, top + blob.y), 62.0 if blob == Vector2.ZERO else 46.0, smoke)
	draw_circle(Vector2(center.x, center.y), 190.0, Color(0.36, 0.24, 0.19, 0.13))


func _draw_ground() -> void:
	var colors := C1958Theme.ground_colors(theme_name)
	var height := WORLD.y - ground_y + 60.0
	for i in range(colors.size() - 1):
		var from := float(i) / float(colors.size() - 1)
		var to := float(i + 1) / float(colors.size() - 1)
		draw_rect(
			Rect2(-40, ground_y + height * from, WORLD.x + 80, height * (to - from) + 1.0),
			(colors[i] as Color).lerp(colors[i + 1], 0.5)
		)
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
	var haze := Color(C1958Theme.of(theme_name)["haze"])
	haze.a = float(C1958Theme.of(theme_name)["haze_alpha"])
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
