# 《密信·1958》Godot 原型 —— 黑风口（第六封密信，风力关卡）
# 风使用 Godot 坐标：ax 正数向右，ay 正数向下；数据确定，不使用随机风。
class_name C1958SandstormLevel
extends C1958Level

var _winds: Array = []
var _shot_wind := Vector2.ZERO
var _wind_layer: Node2D


func _ready() -> void:
	super._ready()
	_winds = (level.get("wind", {}) as Dictionary).get("shots", [])
	_wind_layer = preload("res://scripts/game/wind_layer.gd").new()
	_wind_layer.name = "WindLayer"
	_wind_layer.host = self
	add_child(_wind_layer)


func wind_at(index: int) -> Dictionary:
	if _winds.is_empty():
		return {}
	return _winds[clampi(index, 0, _winds.size() - 1)]


func current_wind() -> Dictionary:
	return wind_at(shots_used)


func next_wind() -> Dictionary:
	if shots_used + 1 >= _winds.size():
		return {}
	return wind_at(shots_used + 1)


func wind_ax(wind: Dictionary) -> float:
	return float(wind.get("ax", 0.0))


func wind_ay(wind: Dictionary) -> float:
	return float(wind.get("ay", 0.0))


func wind_vector(wind: Dictionary) -> Vector2:
	return Vector2(wind_ax(wind), wind_ay(wind))


func is_storm(wind: Dictionary) -> bool:
	return bool(wind.get("storm", false))


func launch() -> bool:
	var wind := wind_vector(current_wind())
	if not super.launch():
		return false
	_shot_wind = wind
	for projectile in _alive_projectiles():
		projectile.constant_force = _shot_wind * projectile.mass
	return true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if phase != "flying" and phase != "settling":
		return
	for projectile in _alive_projectiles():
		var airborne: bool = projectile.get_colliding_bodies().is_empty()
		projectile.constant_force = _shot_wind * projectile.mass if airborne else Vector2.ZERO


func _sync_guide() -> void:
	super._sync_guide()
	if is_storm(current_wind()):
		aim_guide.visible_aids = false
		aim_guide.trajectory = PackedVector2Array()
		aim_guide.hit_point = Vector2.INF
		aim_guide.queue_redraw()


func predict_trajectory() -> PackedVector2Array:
	var points := PackedVector2Array()
	_last_hit_point = Vector2.INF
	if is_storm(current_wind()):
		return points
	var velocity := launch_velocity()
	if velocity == Vector2.ZERO:
		return points
	var acceleration := wind_vector(current_wind())
	acceleration.y += float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)) * C1958Constants.GRAVITY_SCALE
	var position := aim
	var step := 0
	var limit := C1958Constants.PREDICT_POINTS * C1958Constants.PREDICT_STRIDE * 3
	var pad := C1958Constants.PROJECTILE_R * 0.9
	while step < limit and points.size() < C1958Constants.PREDICT_POINTS:
		velocity += acceleration * C1958Constants.FIXED_DT
		position += velocity * C1958Constants.FIXED_DT
		if step % C1958Constants.PREDICT_STRIDE == 0:
			points.append(position)
			if position.x < -40.0 or position.x > C1958Constants.WORLD.x + 200.0 \
					or position.y > C1958Constants.WORLD.y + 100.0:
				break
			if blocks.hit_at(position, pad) != null:
				_last_hit_point = position
				break
		step += 1
	return points
