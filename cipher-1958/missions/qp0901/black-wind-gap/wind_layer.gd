# 《密信·1958》Godot 原型 —— 黑风口的风向旗与沙尘视觉（W-3）
extends Node2D

const Constants := preload("constants.gd")
const WORLD_SIZE := Vector2(Constants.WORLD_WIDTH, Constants.WORLD.y)
const SAND_MARGIN := Vector2(120.0, 100.0)
const SAND_PERIOD := WORLD_SIZE + SAND_MARGIN * 2.0
const FLAG_INK := Color(0.29, 0.17, 0.10, 0.92)

@onready var host: Node2D = get_parent()
@onready var _haze: ColorRect = $StormHaze
@onready var _haze_material: ShaderMaterial = _haze.material
@onready var _wind_flag: Control = %WindFlag

var _wind: Dictionary = {}
var _storm := false
var _sand_strength := 0.0
var _sand_velocity := Vector2.ZERO
var _sand_offset := Vector2.ZERO


func _ready() -> void:
	_haze.size = WORLD_SIZE
	_haze_material.set_shader_parameter("rect_size", WORLD_SIZE)
	_wind_flag.draw.connect(_draw_flag)
	_wind_flag.resized.connect(_wind_flag.queue_redraw)


func _process(delta: float) -> void:
	if host.phase == "won" or host.phase == "lost":
		hide()
		_wind_flag.hide()
		set_process(false)
		return
	var wind: Dictionary = host.current_wind()
	if not is_same(wind, _wind):
		_wind = wind
		var vector: Vector2 = host.wind_vector(wind)
		_sand_strength = clampf(vector.length() / 520.0, 0.0, 1.0)
		_sand_velocity = vector.normalized() * (136.0 + 340.0 * _sand_strength)
		_storm = host.is_storm(wind)
		if _storm:
			_haze_material.set_shader_parameter("sling_anchor", host.anchor)
		_haze.visible = _storm
		_wind_flag.queue_redraw()
		queue_redraw()
	if not _sand_velocity.is_zero_approx():
		# 整段背景用同一个累计位移。镜头外的沙线照常移动，换风时从原位置继续。
		_sand_offset = (_sand_offset + _sand_velocity * delta).posmodv(SAND_PERIOD)
		queue_redraw()


func _draw() -> void:
	if _sand_velocity.is_zero_approx():
		return
	var direction := _sand_velocity.normalized()
	var anchor: Vector2 = host.anchor
	var count_per_screen := lerpf(18.0, 44.0, _sand_strength) + (32.0 if _storm else 0.0)
	var count := roundi(count_per_screen * WORLD_SIZE.x / Constants.WORLD.x)
	# 一帧内所有沙线的颜色与粗细一致，合并成一次 draw_multiline，避免几十次独立绘制。
	var segments := PackedVector2Array()
	for i in count:
		var start := Vector2(i * 173.0, i * 97.0)
		var point := (start + _sand_offset).posmodv(SAND_PERIOD) - SAND_MARGIN
		var length := 16.0 + 44.0 * _sand_strength + 8.0 * (i % 4)
		var end := point + direction * length
		if _storm and Geometry2D.get_closest_point_to_segment(anchor, point, end).distance_squared_to(anchor) < 180.0 * 180.0:
			continue
		segments.append(point)
		segments.append(end)
	if segments.is_empty():
		return
	var alpha := 0.18 + 0.18 * _sand_strength + (0.06 if _storm else 0.0)
	draw_multiline(segments, Color(0.52, 0.42, 0.28, alpha), 1.0 + 1.5 * _sand_strength)


func _draw_flag() -> void:
	var top := Vector2(_wind_flag.size.x / 2.0, 22.0)
	_wind_flag.draw_line(top, top + Vector2(0, 44), FLAG_INK, 2.0, true)
	var direction := _sand_velocity.normalized() if not _sand_velocity.is_zero_approx() else Vector2.RIGHT
	var across := Vector2(-direction.y, direction.x)
	var base := top + Vector2(0, 10)
	var color := Color(0.86, 0.42, 0.26) if _storm else Color(0.92, 0.80, 0.55)
	var flag := PackedVector2Array([base - across * 8.0, base + across * 8.0, base + direction * 26.0])
	_wind_flag.draw_colored_polygon(flag, color)
	flag.append(flag[0])
	_wind_flag.draw_polyline(flag, FLAG_INK, 1.0, true)
