extends "res://scripts/mission_stage/throw_stage.gd"

const WAREHOUSE := preload("res://assets/art/qp0901/warehouse.png")
const SPREAD_TIME := 8.0
const HOUSE_X := 790.0
const PAPERS := ["upper_paper", "lower_paper"]
## 房体上的火光与烟独立于会烧到图纸的木架。
const HOUSE_FLAMES := [
	Vector3(394, 566, 0.85), Vector3(394, 408, 0.7), Vector3(404, 237, 0.8),
	Vector3(443, 156, 1.05), Vector3(567, 155, 0.8), Vector3(710, 155, 1.35),
	Vector3(866, 155, 0.95), Vector3(1024, 155, 1.45), Vector3(1193, 156, 1.0),
	Vector3(1232, 340, 0.9), Vector3(1232, 504, 0.95),
	Vector3(447, 608, 1.0), Vector3(588, 612, 0.85), Vector3(746, 608, 1.2),
	Vector3(891, 612, 0.8), Vector3(1044, 611, 1.1), Vector3(1198, 609, 1.3),
]
const LINKS := [
	["hearth", "upper_joint"], ["upper_joint", "upper_beam"], ["upper_beam", "upper_shelf"],
	["upper_shelf", "upper_paper"],
	["hearth", "lower_joint"], ["lower_joint", "lower_beam"], ["lower_beam", "lower_shelf"],
	["lower_shelf", "lower_paper"],
]

var burning := {"hearth": true, "upper_joint": true, "lower_joint": true}
var _spread_in := SPREAD_TIME
var _steps_to_paper := 3
var _fire_age := 0.0
var _fire: Node2D
var _soft_light: GradientTexture2D


func _configure() -> void:
	mission_title = "抢图纸"
	throws_left = 4
	notice = "拆开着火的两路木架"
	add_piece("hearth", Rect2(HOUSE_X + 489, 372, 76, 62), "wood")
	add_piece("upper_joint", Rect2(HOUSE_X + 638, 290, 78, 48), "wood")
	add_piece("upper_beam", Rect2(HOUSE_X + 795, 290, 95, 48), "wood")
	add_piece("upper_shelf", Rect2(HOUSE_X + 945, 284, 68, 55), "wood")
	add_piece("upper_paper", Rect2(HOUSE_X + 1090, 274, 103, 65), "paper")
	add_piece("lower_joint", Rect2(HOUSE_X + 628, 478, 92, 60), "wood")
	add_piece("lower_beam", Rect2(HOUSE_X + 793, 483, 95, 50), "wood")
	add_piece("lower_shelf", Rect2(HOUSE_X + 941, 483, 72, 55), "wood")
	add_piece("lower_paper", Rect2(HOUSE_X + 1090, 476, 103, 62), "paper")
	_steps_to_paper = _arrival_steps()
	_create_fire_layer()


func _create_fire_layer() -> void:
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.0)])
	_soft_light = GradientTexture2D.new()
	_soft_light.gradient = falloff
	_soft_light.fill = GradientTexture2D.FILL_RADIAL
	_soft_light.fill_from = Vector2(0.5, 0.5)
	_soft_light.fill_to = Vector2(1.0, 0.5)
	_fire = Node2D.new()
	_fire.name = "Fire"
	_fire.z_index = 1
	add_child(_fire)
	_fire.draw.connect(_draw_fire)


func _animate_effects(delta: float) -> void:
	_fire_age += delta
	_fire.queue_redraw()


func _status() -> String:
	if _steps_to_paper < 0:
		return "图纸保全  ·  机会 %d" % throws_left
	var seconds := ceili(maxf(0.0, _spread_in + float(_steps_to_paper - 1) * SPREAD_TIME))
	return "图纸余时 %d 秒  ·  机会 %d" % [seconds, throws_left]


func _rule_tick(delta: float) -> void:
	_spread_in -= delta
	if _spread_in > 0.0:
		return
	_spread_in += SPREAD_TIME
	burning = _spread(burning)
	if burning.has(PAPERS[0]) or burning.has(PAPERS[1]):
		_spread_in = 0.0
		_steps_to_paper = 1
		finish(false, "图纸被焚")
		return
	_steps_to_paper = _arrival_steps()
	notice = "火势又进了一格"
	queue_redraw()


func _spread(from: Dictionary) -> Dictionary:
	var next := from.duplicate()
	for link: Array in LINKS:
		var a: String = link[0]
		var b: String = link[1]
		if not pieces.has(a) or not pieces.has(b):
			continue
		if from.has(a):
			next[b] = true
		if from.has(b):
			next[a] = true
	return next


func _arrival_steps() -> int:
	var frontier := burning
	var steps := 0
	while not frontier.has(PAPERS[0]) and not frontier.has(PAPERS[1]):
		var expanded := _spread(frontier)
		if expanded.size() == frontier.size():
			return -1
		frontier = expanded
		steps += 1
	return steps


func _hit_piece(key: String) -> void:
	if key in PAPERS:
		finish(false, "图纸受损")
	else:
		pieces.erase(key)
		burning.erase(key)
		_steps_to_paper = _arrival_steps()
		if _steps_to_paper < 0:
			notice = "图纸保住了"
			finish(true)
		else:
			notice = "木架已断，留意余下的火路"


func _draw_backdrop_details(landscape: CanvasItem) -> void:
	landscape.draw_texture_rect(WAREHOUSE, Rect2(HOUSE_X + 356, 106, 909, GROUND - 106.0), false)


func _draw_details() -> void:
	for link: Array in LINKS:
		if pieces.has(link[0]) and pieces.has(link[1]):
			var a := piece_rect(link[0]).get_center()
			var b := piece_rect(link[1]).get_center()
			var color := Color("d17f3c") if burning.has(link[0]) and burning.has(link[1]) else WOOD
			draw_line(a, b, Color("5b3a1c"), 12.0, true)
			draw_line(a, b, color, 8.0, true)
			draw_line(a - Vector2(0, 2), b - Vector2(0, 2), Color(PAPER, 0.23), 1.0, true)


func _draw_piece_details(key: String, rect: Rect2) -> void:
	if not burning.has(key):
		return
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 10.0)), Color(INK, 0.39))
	if key == "hearth":
		_label("火源", rect.get_center() + Vector2(0, 9), 17, PAPER)


func _draw_fire() -> void:
	for i in HOUSE_FLAMES.size():
		var site: Vector3 = HOUSE_FLAMES[i]
		_draw_fire_cluster(Vector2(HOUSE_X + site.x, site.y), site.z, float(i) * 2.37, 0.68)
	for key: String in burning:
		var bounds := piece_rect(key)
		var at := Vector2(bounds.get_center().x, bounds.position.y + 7.0)
		_draw_fire_cluster(at, 1.14, at.x * 0.071, 1.0)


func _draw_fire_cluster(at: Vector2, size: float, phase: float, intensity: float) -> void:
	for i in 7:
		var seed := phase + i * 1.73
		var progress := fposmod(_fire_age / 3.1 + float(i) / 7.0 + phase, 1.0)
		var drift := sin(progress * 3.0 + seed) * 19.0 * progress + 53.0 * progress
		var center := at + Vector2(drift, -22.0 - 146.0 * progress) * size
		var puff := Vector2(52.0, 53.0) * size * (0.55 + 1.5 * progress + 0.13 * sin(seed))
		var opacity := sin(progress * PI) * intensity * 0.54
		_fire.draw_texture_rect(_soft_light, Rect2(center - puff * 0.5, puff), false, Color(0.09, 0.07, 0.065, opacity))
	var glow := Vector2(106, 92) * size
	_fire.draw_texture_rect(_soft_light, Rect2(at - glow * Vector2(0.5, 0.62), glow), false,
		Color(1.0, 0.41, 0.10, (0.27 + sin(_fire_age * 8.0 + phase) * 0.07) * intensity))
	for i in 2:
		var life := fposmod(_fire_age * 0.9 + i * 0.5 + phase, 1.0)
		var ember := at + Vector2(i * 12.0 + life * 31.0, -24.0 - life * 65.0) * size
		_fire.draw_circle(ember, (2.1 - life) * size, Color(1.0, 0.59, 0.22, (1.0 - life) * intensity), true, -1.0, true)
	for i in 3:
		var wave := _fire_age * (8.0 + i * 1.2) + phase + i * 2.1
		var height := (30.0 + sin(wave) * 8.0 + sin(wave * 0.47) * 7.0) * size
		var sway := (sin(wave * 0.7) * 11.0 + 6.0) * size
		var base := at + Vector2(float(i - 1) * 13.0 * size, 4.0)
		_draw_flame(base, 13.0 * size, height, sway, wave, Color(0.88, 0.25, 0.07, intensity))
		_draw_flame(base, 7.5 * size, height * 0.68, sway * 0.48, wave, Color(1.0, 0.72, 0.24, intensity))


func _draw_flame(base: Vector2, width: float, height: float, sway: float, wave: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 15:
		var y := 1.0 - absf(float(i - 7) / 7.0)
		var side := -1.0 if i < 7 else 1.0
		var edge := width * (1.0 - y) * (0.7 + sin(y * PI) * 0.44)
		var bend := sway * y * y + sin(y * TAU + wave) * sin(y * PI) * width * 0.46
		points.append(base + Vector2(bend + edge * side, -height * y))
	_fire.draw_colored_polygon(points, tint)
