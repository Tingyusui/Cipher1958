extends Node2D

# 1958 校刊排字房：只负责固定碰撞、四处机关和压印状态。
# 输入、瞄准、发射与画面由 level.gd 控制，和《屋顶电台》分工一致。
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

const PLATE_LOCK := Vector2(700, 500)
const INK_CRANK := Vector2(830, 390)
const FEED_LEVER := Vector2(930, 540)
const PRESS_HANDLE := Vector2(990, 430)

const PLATE_LOCK_SIZE := Vector2(24, 30)
const INK_CRANK_SIZE := Vector2(22, 22)
const FEED_LEVER_SIZE := Vector2(20, 30)
const PRESS_HANDLE_SIZE := Vector2(24, 36)

const SHOT_TIMEOUT := 7.0
const PRINT_TIME := 1.6

var plate_locked := false
var inked := false
var paper_fed := false
var printing := false
var print_done := false
var press_failed := false
var feed_failed := false

var elapsed := 0.0
var plate_lock := 0.0
var ink_roll := 0.0
var feed_slide := 0.0
var feed_skew := 0.0
var print_time := -1.0
var handle_pull := 0.0
var platen := 0.0
var flywheel := 0.0
var sheet_out := 0.0
var press_jam := 0.0
var failure_flash := 0.0
var dust := 0.0

var targets: Dictionary = {}
var _target_bodies: Dictionary = {}
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_room()
	_build_targets()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("LeadSlug", spawn, LAYER_PROJECTILE, LAYER_SOLID)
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


## 返回 {target, ok, failure?}。不是机关则返回空字典。
func strike(body: Node) -> Dictionary:
	if body == null:
		return {}
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> String:
	elapsed += delta
	plate_lock = move_toward(plate_lock, 1.0 if plate_locked else 0.0, delta * 4.0)
	if inked:
		ink_roll = move_toward(ink_roll, 1.0, delta * 3.0)
	if paper_fed:
		feed_slide = move_toward(feed_slide, 1.0, delta * 3.2)
	if feed_failed:
		feed_skew = move_toward(feed_skew, 1.0, delta * 3.0)
	if printing:
		print_time += delta
		handle_pull = move_toward(handle_pull, 1.0, delta * 4.2)
		if print_time > 0.32:
			platen = move_toward(platen, 1.0, delta * 5.2)
		if print_time > 0.52:
			var rate := 15.0 if print_time < 1.05 else 2.2
			flywheel = fmod(flywheel + delta * rate, TAU)
		if print_time > 0.92:
			sheet_out = move_toward(sheet_out, 1.0, delta * 2.0)
		if print_time >= PRINT_TIME:
			print_done = true
	elif press_failed:
		press_jam = move_toward(press_jam, 1.0, delta * 3.0)
		handle_pull = move_toward(handle_pull, 0.42, delta * 2.0)
		platen = move_toward(platen, 0.62, delta * 2.5)
	failure_flash = move_toward(failure_flash, 0.0, delta * 1.1)
	dust = move_toward(dust, 0.0, delta * 0.8)
	return ""


func targets_left() -> int:
	var left := 0
	if not plate_locked:
		left += 1
	if not inked:
		left += 1
	if not paper_fed and not feed_failed:
		left += 1
	if not printing and not press_failed:
		left += 1
	return left


func _activate(key: String) -> Dictionary:
	match key:
		"plate":
			if plate_locked or printing or press_failed or feed_failed:
				return {}
			plate_locked = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"ink":
			if inked or printing or press_failed or feed_failed:
				return {}
			inked = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"feed":
			if paper_fed or printing or press_failed or feed_failed:
				return {}
			if not inked:
				feed_failed = true
				failure_flash = 1.0
				_remove_target(key)
				return {"target": key, "ok": false, "failure": "纸没吃准，印张歪了"}
			paper_fed = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"press":
			if printing or press_failed:
				return {}
			var failure := ""
			if not plate_locked:
				failure = "印版没锁，压下去跑了版"
			elif not inked:
				failure = "墨没上，压出来是白纸"
			elif not paper_fed:
				failure = "纸没送，压印空转"
			if not failure.is_empty():
				press_failed = true
				failure_flash = 1.0
				dust = 1.0
				_remove_target(key)
				return {"target": key, "ok": false, "failure": failure}
			printing = true
			print_time = 0.0
			_remove_target(key)
			return {"target": key, "ok": true}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)
	_target_bodies.erase(key)


func _build_room() -> void:
	# 地板、天花板和左右墙：托住打偏的空铅，不参与画面构图。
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
	_make_target("plate", PLATE_LOCK, PLATE_LOCK_SIZE)
	_make_target("ink", INK_CRANK, INK_CRANK_SIZE)
	_make_target("feed", FEED_LEVER, FEED_LEVER_SIZE)
	_make_target("press", PRESS_HANDLE, PRESS_HANDLE_SIZE)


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
