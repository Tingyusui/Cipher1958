extends Node2D

# 1978 少年班第一课：只负责固定碰撞、五处机关和教室里的状态。
# 输入、瞄准、发射与画面由 level.gd 控制，和《创刊号》《屋顶电台》分工一致。
const GRAVITY_SCALE := 1560.0 / 980.0
const MAX_DRAG := 132.0
const MAX_SPEED := 1280.0
const MIN_DRAG := 10.0
const PROJECTILE_R := 13.0
const LAYER_SOLID := 1
const LAYER_PROJECTILE := 2

const SIZE := Vector2(1280, 720)
const POUCH := Vector2(250, 480)
const PULL_FLOOR := 602.0
const FLOOR_Y := 620.0

const WINDOW_LATCH := Vector2(155, 320)
const CLOCK_KEY := Vector2(1050, 228)
const RULER_NAIL := Vector2(720, 118)
const BELL_HANDLE := Vector2(410, 455)
const INK_BOTTLE := Vector2(360, 505)

const WINDOW_LATCH_SIZE := Vector2(26, 16)
const CLOCK_KEY_SIZE := Vector2(18, 20)
const RULER_NAIL_SIZE := Vector2(14, 14)
const BELL_HANDLE_SIZE := Vector2(18, 28)
const INK_BOTTLE_SIZE := Vector2(16, 26)

const SHOT_TIMEOUT := 7.0

var window_open := false
var clock_set := false
var ruler_set := false
var bell_rung := false
var ink_spilled := false

var elapsed := 0.0
var clock_time := 0.0
var window_swing := 0.0
var ruler_fall := 0.0
var bell_time := 0.0
var bell_swing := 0.0
var door_open := 0.0
var sound_ring := 0.0
var ink_tilt := 0.0
var failure_flash := 0.0

var targets: Dictionary = {}
var _target_bodies: Dictionary = {}
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_room()
	_build_targets()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("Chalk", spawn, LAYER_PROJECTILE, LAYER_SOLID)
	shot.mass = PI * PROJECTILE_R * PROJECTILE_R * 0.005
	shot.physics_material_override = _material(0.28, 0.55)
	shot.linear_damp = 0.0
	shot.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	shot.angular_damp = 1.4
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


## 返回 {target, ok, failure?/locked?/message?}。不是机关则返回空字典。
func strike(body: Node) -> Dictionary:
	if body == null:
		return {}
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> String:
	elapsed += delta
	window_swing = move_toward(window_swing, 1.0 if window_open else 0.0, delta * 3.2)
	if clock_set:
		clock_time += delta
	ruler_fall = move_toward(ruler_fall, 1.0 if ruler_set else 0.0, delta * 3.6)
	if bell_rung:
		bell_time += delta
		bell_swing = sin(bell_time * 24.0) * 0.45 * exp(-bell_time * 2.2)
		door_open = move_toward(door_open, 1.0, delta * 1.25)
		sound_ring = move_toward(sound_ring, 1.0, delta * 1.8)
	else:
		bell_swing = move_toward(bell_swing, 0.0, delta * 6.0)
	ink_tilt = move_toward(ink_tilt, 1.0 if ink_spilled else 0.0, delta * 3.0)
	failure_flash = move_toward(failure_flash, 0.0, delta * 1.1)
	return ""


func targets_left() -> int:
	var left := 0
	if not window_open:
		left += 1
	if not clock_set:
		left += 1
	if not ruler_set:
		left += 1
	if not bell_rung:
		left += 1
	return left


func _activate(key: String) -> Dictionary:
	match key:
		"window":
			if window_open or ink_spilled or bell_rung:
				return {}
			window_open = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"clock":
			if clock_set or ink_spilled or bell_rung:
				return {}
			clock_set = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"ruler":
			if ruler_set or ink_spilled or bell_rung:
				return {}
			ruler_set = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"bell":
			if bell_rung or ink_spilled:
				return {}
			if not (window_open and clock_set and ruler_set):
				return {
					"target": key,
					"ok": false,
					"locked": true,
					"message": "铃绳还锁着，先把窗、钟、尺收拾好",
				}
			bell_rung = true
			bell_time = 0.0
			_remove_target(key)
			return {"target": key, "ok": true}
		"ink":
			if ink_spilled or bell_rung:
				return {}
			ink_spilled = true
			failure_flash = 1.0
			_remove_target(key)
			return {"target": key, "ok": false, "failure": "墨水瓶打翻了，备课笔记湿了一片"}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)
	_target_bodies.erase(key)


func _build_room() -> void:
	# 地板、天花板和左右墙：托住打偏的粉笔头，不参与画面构图。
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
	_make_target("window", WINDOW_LATCH, WINDOW_LATCH_SIZE)
	_make_target("clock", CLOCK_KEY, CLOCK_KEY_SIZE)
	_make_target("ruler", RULER_NAIL, RULER_NAIL_SIZE)
	_make_target("bell", BELL_HANDLE, BELL_HANDLE_SIZE)
	_make_target("ink", INK_BOTTLE, INK_BOTTLE_SIZE)


func _make_target(key: String, position: Vector2, size: Vector2) -> void:
	var body := _static_body(key, _material(0.10, 0.62))
	body.position = position
	_add_rect(body, Rect2(-size / 2.0, size))
	add_child(body)
	_target_bodies[key] = body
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
