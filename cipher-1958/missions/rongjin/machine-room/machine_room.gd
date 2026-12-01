extends Node2D

# 107 机机房：只负责固定碰撞、五处机关和机房状态。
# 输入、瞄准、发射与画面由 level.gd 控制，和《一车红砖》的 worksite.gd 分工一致。
const GRAVITY_SCALE := 1560.0 / 980.0
const MAX_DRAG := 132.0
const MAX_SPEED := 1280.0
const MIN_DRAG := 10.0
const PROJECTILE_R := 16.0
const LAYER_SOLID := 1
const LAYER_PROJECTILE := 2

const SIZE := Vector2(1280, 720)
const POUCH := Vector2(250, 480)
const PULL_FLOOR := 602.0
const FLOOR_Y := 620.0

const WINDOW_PIN := Vector2(730, 222)
const FAN_PIN := Vector2(180, 390)
const MEMORY_PIN := Vector2(720, 420)
const POWER_HANDLE := Vector2(990, 405)
const TAPE_LEVER := Vector2(1010, 540)

const WINDOW_PIN_SIZE := Vector2(16, 30)
const FAN_PIN_SIZE := Vector2(18, 28)
const MEMORY_PIN_SIZE := Vector2(18, 26)
const POWER_HANDLE_SIZE := Vector2(22, 40)
const TAPE_LEVER_SIZE := Vector2(22, 46)

const SHOT_TIMEOUT := 7.0

var window_open := false
var fan_on := false
var memory_unlocked := false
var power_on := false
var power_failed := false
var switch_failed := false
var tape_running := false
var tape_done := false
var heat_failed := false

var heat := 0.32
var elapsed := 0.0
var glow := 0.0
var shutter_open := 0.0
var blade_angle := 0.0
var switch_progress := 0.0
var spark := 0.0
var memory_phase := 0.0
var bar_fall := 0.0
var tape_feed := 0.0
var failure_flash := 0.0

var targets: Dictionary = {}
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_room()
	_build_targets()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("SteelNut", spawn, LAYER_PROJECTILE, LAYER_SOLID)
	shot.mass = PI * PROJECTILE_R * PROJECTILE_R * 0.005
	shot.physics_material_override = _material(0.34, 0.50)
	shot.linear_damp = 0.0
	shot.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	shot.angular_damp = 1.2
	shot.can_sleep = false
	shot.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	shot.contact_monitor = true
	shot.max_contacts_reported = 4
	_add_shape(shot, _projectile_shape)
	shot.linear_velocity = velocity
	add_child(shot)
	return shot


func predict(spawn: Vector2, velocity: Vector2, step: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _projectile_shape
	query.collision_mask = LAYER_SOLID
	var space := get_world_2d().direct_space_state
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)) * GRAVITY_SCALE
	var position := spawn
	for index in range(1, ceili(1.7 / step)):
		velocity.y += gravity * step
		query.transform = Transform2D(0.0, position)
		query.motion = velocity * step
		var travel := space.cast_motion(query)
		var fraction := travel[0] if not travel.is_empty() else 1.0
		position += query.motion * fraction
		if index % 4 == 0 or fraction < 1.0:
			points.append(position)
		if fraction < 1.0 or position.x < -40.0 or position.x > SIZE.x + 40.0 or position.y > SIZE.y + 40.0:
			break
	return points


## 返回 {target, ok, failure?, locked?}。不是机关则返回空字典。
func strike(body: Node) -> Dictionary:
	if body == null:
		return {}
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> String:
	elapsed += delta
	shutter_open = move_toward(shutter_open, 1.0 if window_open else 0.0, delta * 1.7)
	blade_angle = fmod(blade_angle + delta * (22.0 if fan_on else 0.0), TAU)
	switch_progress = move_toward(switch_progress, 1.0 if power_on else (0.16 if switch_failed else 0.0), delta * 4.0)
	memory_phase = fmod(memory_phase + delta * (6.5 if (power_on and memory_unlocked) else 0.0), TAU)
	if memory_unlocked:
		bar_fall = minf(1.0, bar_fall + delta * 3.2)
	if tape_running:
		tape_feed = minf(1.0, tape_feed + delta / 1.4)
		if tape_feed >= 1.0:
			tape_done = true
	spark = maxf(0.0, spark - delta * 2.4)
	failure_flash = maxf(0.0, failure_flash - delta * 1.1)

	if power_on:
		glow = move_toward(glow, 1.0, delta * 1.8)
		if window_open:
			heat = maxf(0.26, heat - delta * 0.045)
		else:
			heat = minf(1.0, heat + delta * 0.075)
	else:
		glow = move_toward(glow, 0.0, delta * 1.8)
		heat = lerpf(heat, 0.32, minf(1.0, delta * 0.35))

	if heat >= 1.0 and not heat_failed:
		heat_failed = true
		failure_flash = 1.0
		return "机房过热，电子管烧毁"
	return ""


func targets_left() -> int:
	var left := 0
	if not window_open:
		left += 1
	if not fan_on:
		left += 1
	if not memory_unlocked:
		left += 1
	if not power_on and not power_failed:
		left += 1
	if not tape_running and not tape_done:
		left += 1
	return left


func _activate(key: String) -> Dictionary:
	match key:
		"window":
			if window_open:
				return {}
			window_open = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"fan":
			if fan_on:
				return {}
			fan_on = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"memory":
			if memory_unlocked:
				return {}
			memory_unlocked = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"power":
			if power_on or power_failed:
				return {}
			if not fan_on:
				power_failed = true
				switch_failed = true
				failure_flash = 1.0
				spark = 1.0
				_remove_target(key)
				return {"target": key, "ok": false, "failure": "风扇未转，保险丝烧断"}
			if not memory_unlocked:
				power_failed = true
				switch_failed = true
				failure_flash = 1.0
				spark = 1.0
				_remove_target(key)
				return {"target": key, "ok": false, "failure": "运输锁未拆，磁芯存储器卡死"}
			power_on = true
			spark = 1.0
			_remove_target(key)
			return {"target": key, "ok": true}
		"tape":
			if tape_running or tape_done:
				return {}
			if not power_on:
				return {"target": key, "ok": false, "locked": true}
			tape_running = true
			_remove_target(key)
			return {"target": key, "ok": true}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)


func _build_room() -> void:
	# 地面、左右墙和天花板：托住打偏的螺帽，不参与画面构图。
	var floor := _static_body("Floor", _material(0.06, 0.78))
	_add_rect(floor, Rect2(640.0 - 700.0, FLOOR_Y, 1400.0, 200.0))
	add_child(floor)
	var ceiling := _static_body("Ceiling", _material(0.06, 0.78))
	_add_rect(ceiling, Rect2(-60.0, -40.0, 1400.0, 40.0))
	add_child(ceiling)
	for x in [-20.0, SIZE.x + 20.0]:
		var wall := _static_body("Wall", _material(0.06, 0.78))
		_add_rect(wall, Rect2(x - 20.0, -100.0, 40.0, 900.0))
		add_child(wall)


func _build_targets() -> void:
	_add_target("window", WINDOW_PIN, WINDOW_PIN_SIZE)
	_add_target("fan", FAN_PIN, FAN_PIN_SIZE)
	_add_target("memory", MEMORY_PIN, MEMORY_PIN_SIZE)
	_add_target("power", POWER_HANDLE, POWER_HANDLE_SIZE)
	_add_target("tape", TAPE_LEVER, TAPE_LEVER_SIZE)


func _add_target(key: String, position: Vector2, size: Vector2) -> void:
	var body := _static_body(key, _material(0.10, 0.62))
	body.position = position
	_add_rect(body, Rect2(-size / 2.0, size))
	add_child(body)
	targets[key] = body


func _static_body(body_name: String, material: PhysicsMaterial) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = body_name
	body.collision_layer = LAYER_SOLID
	body.collision_mask = 0
	body.physics_material_override = material
	return body


func _rigid_body(body_name: String, position: Vector2, layer: int, mask: int) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = body_name
	body.position = position
	body.collision_layer = layer
	body.collision_mask = mask
	body.gravity_scale = GRAVITY_SCALE
	return body


func _add_rect(body: PhysicsBody2D, bounds: Rect2) -> void:
	var rectangle := RectangleShape2D.new()
	rectangle.size = bounds.size
	_add_shape(body, rectangle, bounds.get_center())


func _add_shape(body: PhysicsBody2D, shape: Shape2D, position := Vector2.ZERO, angle := 0.0) -> void:
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = position
	collider.rotation = angle
	body.add_child(collider)


static func _material(bounce: float, friction: float) -> PhysicsMaterial:
	var physics := PhysicsMaterial.new()
	physics.bounce = bounce
	physics.friction = friction
	physics.rough = true
	return physics
