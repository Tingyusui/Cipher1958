# 《密信·1958》Godot 原型 —— 黑风口的风向预告与沙尘视觉（W-3）
extends Node2D

const Constants := preload("constants.gd")

@onready var host: Node2D = get_parent()
var _time := 0.0
var _storm_mask: Texture2D

const INK := Color(0.96, 0.90, 0.78)
const PANEL := Color(0.12, 0.08, 0.05, 0.55)
const MASK_SIZE := Vector2i(320, 180)


func _ready() -> void:
	_build_storm_mask()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if host == null or host.phase == "won" or host.phase == "lost":
		return
	var wind: Dictionary = host.current_wind()
	if host.is_storm(wind):
		draw_texture_rect(_storm_mask, Rect2(Vector2.ZERO, Constants.WORLD), false)
	_draw_sand(wind)
	_draw_forecast(wind, host.next_wind())


func _build_storm_mask() -> void:
	var image := Image.create(MASK_SIZE.x, MASK_SIZE.y, false, Image.FORMAT_RGBA8)
	for y in MASK_SIZE.y:
		for x in MASK_SIZE.x:
			var point := Vector2(
				(float(x) + 0.5) / MASK_SIZE.x * Constants.WORLD.x,
				(float(y) + 0.5) / MASK_SIZE.y * Constants.WORLD.y
			)
			var edge_distance := minf(minf(point.x, Constants.WORLD.x - point.x), minf(point.y, Constants.WORLD.y - point.y))
			var edge := 1.0 - clampf(edge_distance / 260.0, 0.0, 1.0)
			var clear := smoothstep(110.0, 300.0, point.distance_to(host.anchor))
			var alpha := (0.07 + 0.50 * edge * edge) * clear
			image.set_pixel(x, y, Color(0.76, 0.61, 0.38, alpha))
	_storm_mask = ImageTexture.create_from_image(image)


func _draw_sand(wind: Dictionary) -> void:
	var vector: Vector2 = host.wind_vector(wind)
	if vector.is_zero_approx():
		return
	var storm: bool = host.is_storm(wind)
	var strength := clampf(vector.length() / 520.0, 0.0, 1.0)
	var direction := vector.normalized()
	var count := roundi(lerpf(18.0, 44.0, strength)) + (32 if storm else 0)
	for i in count:
		var speed := 100.0 + 340.0 * strength + 18.0 * (i % 5)
		var start := Vector2(fmod(i * 173.0, 1500.0) - 110.0, fmod(i * 97.0, 840.0) - 60.0)
		var drift := direction * (_time * speed + i * 37.0)
		var point := Vector2(
			fposmod(start.x + drift.x + 120.0, 1520.0) - 120.0,
			fposmod(start.y + drift.y + 100.0, 920.0) - 100.0
		)
		var length := 16.0 + 44.0 * strength + 8.0 * (i % 4)
		var end := point + direction * length
		if storm and Geometry2D.get_closest_point_to_segment(host.anchor, point, end).distance_to(host.anchor) < 180.0:
			continue
		var alpha := 0.18 + 0.18 * strength + (0.06 if storm else 0.0)
		draw_line(point, end, Color(0.52, 0.42, 0.28, alpha), 1.0 + 1.5 * strength, true)


func _draw_forecast(wind: Dictionary, next: Dictionary) -> void:
	var rect := Rect2(430, 10, 420, 58)
	draw_rect(rect, PANEL)
	draw_rect(rect, Color(0.86, 0.70, 0.45, 0.6), false, 1.0)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(448, 34), "本发  " + _wind_text(wind), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	var next_text := "本发为最后一次机会" if next.is_empty() else "下一发  " + _wind_text(next)
	draw_string(font, Vector2(448, 57), next_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, 0.8))
	_draw_sock(Vector2(814, 16), host.wind_vector(wind), host.is_storm(wind))


func _draw_sock(top: Vector2, wind: Vector2, storm: bool) -> void:
	draw_line(top, top + Vector2(0, 44), INK, 2.0, true)
	var direction := wind.normalized() if not wind.is_zero_approx() else Vector2.RIGHT
	var across := Vector2(-direction.y, direction.x)
	var base := top + Vector2(0, 10)
	var color := Color(0.86, 0.42, 0.26) if storm else Color(0.92, 0.80, 0.55)
	draw_colored_polygon(PackedVector2Array([base - across * 8.0, base + across * 8.0, base + direction * 26.0]), color)


func _wind_text(wind: Dictionary) -> String:
	var vector: Vector2 = host.wind_vector(wind)
	if vector.is_zero_approx():
		return "无风"
	var arrow := ""
	var labels: Array[String] = []
	if vector.x > 5.0:
		arrow += "→"
		labels.append("顺风")
	elif vector.x < -5.0:
		arrow += "←"
		labels.append("逆风")
	if vector.y < -5.0:
		arrow += "↑"
		labels.append("上升")
	elif vector.y > 5.0:
		arrow += "↓"
		labels.append("下沉")
	var level := clampi(int(round(vector.length() / 50.0)), 1, 6)
	var text := "%s %d 级 · %s" % [arrow, level, " / ".join(labels)]
	if host.is_storm(wind):
		text += " · 沙尘暴"
	return text
