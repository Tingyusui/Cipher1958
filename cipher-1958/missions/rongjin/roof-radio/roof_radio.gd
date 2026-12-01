extends Node2D

# 1958 校园屋顶广播站：只负责固定碰撞、五处机关和试播状态。
# 输入、瞄准、发射与画面由 level.gd 控制，和《机房第一夜》分工一致。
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

const BOX_LATCH := Vector2(400, 560)
const MAST_WEDGE := Vector2(800, 520)
const GUY_PIN := Vector2(1120, 560)
const GEN_LEVER := Vector2(520, 540)
const TX_KEY := Vector2(650, 420)

const BOX_LATCH_SIZE := Vector2(20, 28)
const MAST_WEDGE_SIZE := Vector2(20, 30)
const GUY_PIN_SIZE := Vector2(18, 28)
const GEN_LEVER_SIZE := Vector2(20, 38)
const TX_KEY_SIZE := Vector2(22, 36)

const SHOT_TIMEOUT := 7.0
const SIGNAL_WINDOW := 8.0

var box_open := false
var mast_up := false
var guy_anchored := false
var generator_on := false
var transmitter_on := false
var transmitter_failed := false
var wind_failed := false

var elapsed := 0.0
var mast_time := -1.0
var anchor_time := -1.0
var signal_level := 0.0
var wind_left := -1.0

var box_lid := 0.0
var mast_rise := 0.0
var mast_fall := 0.0
var mast_sway := 0.0
var gen_spin := 0.0
var needle := 0.0
var record_spin := 0.0
var broadcast := 0.0
var failure_flash := 0.0
var spark := 0.0
var dust := 0.0

var targets: Dictionary = {}
var _target_bodies: Dictionary = {}
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_roof()
	_build_targets()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("RedClay", spawn, LAYER_PROJECTILE, LAYER_SOLID)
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
	box_lid = move_toward(box_lid, 1.0 if box_open else 0.0, delta * 2.6)
	mast_rise = move_toward(mast_rise, 1.0 if mast_up else 0.0, delta * 1.5)
	mast_fall = move_toward(mast_fall, 1.0 if wind_failed else 0.0, delta * 1.2)
	if mast_up and not guy_anchored and not wind_failed and not transmitter_failed and not transmitter_on:
		var strain := clampf(1.0 - wind_left / SIGNAL_WINDOW, 0.0, 1.0)
		mast_sway = sin(elapsed * 3.4) * (0.012 + 0.032 * strain)
		wind_left -= delta
		if wind_left <= 0.0:
			wind_failed = true
			wind_left = -1.0
			failure_flash = 1.0
			dust = 1.0
			return "天线杆被风吹倒"
	else:
		mast_sway = move_toward(mast_sway, 0.0, delta * 0.16)

	if generator_on:
		gen_spin = fmod(gen_spin + delta * 18.0, TAU)
	if transmitter_on:
		broadcast = move_toward(broadcast, 1.0, delta * 1.7)
		record_spin = fmod(record_spin + delta * 7.0, TAU)

	var target_needle := signal_level if guy_anchored else 0.0
	if transmitter_on:
		target_needle = 0.88 + sin(elapsed * 7.0) * 0.03
	needle = move_toward(needle, target_needle, delta * 2.5)

	failure_flash = move_toward(failure_flash, 0.0, delta * 1.1)
	spark = move_toward(spark, 0.0, delta * 2.4)
	dust = move_toward(dust, 0.0, delta * 0.8)
	return ""


func targets_left() -> int:
	var left := 0
	if not box_open:
		left += 1
	if not mast_up:
		left += 1
	if not guy_anchored:
		left += 1
	if not generator_on:
		left += 1
	if not transmitter_on and not transmitter_failed:
		left += 1
	return left


func _activate(key: String) -> Dictionary:
	match key:
		"box":
			if box_open:
				return {}
			box_open = true
			_remove_target(key)
			_activate_target("mast")
			return {"target": key, "ok": true}
		"mast":
			if mast_up:
				return {}
			mast_up = true
			mast_time = elapsed
			wind_left = SIGNAL_WINDOW
			_remove_target(key)
			_activate_target("guy")
			return {"target": key, "ok": true}
		"guy":
			if guy_anchored:
				return {}
			guy_anchored = true
			anchor_time = maxf(0.0, elapsed - mast_time)
			signal_level = clampf(1.0 - anchor_time / SIGNAL_WINDOW, 0.0, 1.0)
			wind_left = -1.0
			_remove_target(key)
			return {"target": key, "ok": true}
		"gen":
			if generator_on:
				return {}
			generator_on = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"tx":
			if transmitter_on or transmitter_failed:
				return {}
			if not generator_on:
				return {"target": key, "ok": false, "locked": true}
			var failure := ""
			if not box_open:
				failure = "天线没接，发射机烧了"
			elif not mast_up:
				failure = "天线杆没立，信号发不出去"
			elif not guy_anchored:
				failure = "天线杆没拉稳，发射机过载"
			if not failure.is_empty():
				transmitter_failed = true
				wind_left = -1.0
				failure_flash = 1.0
				spark = 1.0
				_remove_target(key)
				return {"target": key, "ok": false, "failure": failure}
			transmitter_on = true
			wind_left = -1.0
			_remove_target(key)
			return {"target": key, "ok": true}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)
	_target_bodies.erase(key)


func _build_roof() -> void:
	# 屋顶地面、左右墙和上方挡板：托住打偏的陶丸，不参与画面构图。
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
	_make_target("box", BOX_LATCH, BOX_LATCH_SIZE, true)
	_make_target("mast", MAST_WEDGE, MAST_WEDGE_SIZE, false)
	_make_target("guy", GUY_PIN, GUY_PIN_SIZE, false)
	_make_target("gen", GEN_LEVER, GEN_LEVER_SIZE, true)
	_make_target("tx", TX_KEY, TX_KEY_SIZE, true)


func _make_target(key: String, position: Vector2, size: Vector2, active: bool) -> void:
	var body := _static_body(key, _material(0.10, 0.62))
	body.position = position
	body.collision_layer = LAYER_SOLID if active else 0
	_add_rect(body, Rect2(-size / 2.0, size))
	add_child(body)
	_target_bodies[key] = body
	if active:
		targets[key] = body


func _activate_target(key: String) -> void:
	var body: Node = _target_bodies.get(key)
	if is_instance_valid(body):
		body.collision_layer = LAYER_SOLID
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
