extends Node2D
## 《护芯》房间：1970 年南迁前夕的小机场，把 107 机的磁芯体装进二层木箱。
## 机关顺序：松左右两组斜拉弹簧 → 磁芯落进内箱 → 合盖 → 扣锁 → 关舱门。
## 只负责固定碰撞、机关目标与状态；输入、瞄准、发射和界面在 level.gd。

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

const CORE_X := 620.0
const CORE_HANG_Y := 372.0
const CORE_SETTLED_Y := 520.0
const CORE_SIZE := Vector2(84, 54)
const CRATE := Rect2(520, 460, 200, 140)
const LID := Rect2(520, 446, 200, 16)

const LEFT_PIN := Vector2(468, 276)
const RIGHT_PIN := Vector2(772, 300)
const PIN_SIZE := Vector2(30, 36)
const LID_CRANK := Vector2(505, 532)
const CRANK_SIZE := Vector2(34, 30)
const LOCK := Vector2(490, 520)
const LOCK_SIZE := Vector2(32, 26)
const HATCH := Vector2(852, 472)
const HATCH_SIZE := Vector2(34, 40)
const PLANE_BODY := Rect2(900, 392, 312, 116)
const SETTLE_TIME := 0.9

var left_released := false
var right_released := false
var settled := false
var lid_closed := false
var lid_locked := false
var hatch_closed := false
var lid_failed := false
var failed := false
var damaged := false
var core_hit := false

var core_y := CORE_HANG_Y
var core_tilt := 0.0
var settle_t := 0.0
var lid_progress := 0.0
var lock_t := 0.0
var hatch_t := 0.0
var prop_t := 0.0
var flash := 0.0
var deny_flash := 0.0
var deny_pos := Vector2.ZERO
var jolt := 0.0
var elapsed := 0.0

var targets: Dictionary = {}
var _core_body: AnimatableBody2D
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_room()
	_build_targets()
	_build_core()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("BallBearing", spawn, LAYER_PROJECTILE, LAYER_SOLID)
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


## 返回 {target, state/failure/wrong}。不是机关则返回空字典。
func strike(body: Node) -> Dictionary:
	if body == null or failed:
		return {}
	if _core_body != null and is_instance_valid(_core_body) and body == _core_body:
		return _hit_core()
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> void:
	elapsed += delta
	flash = move_toward(flash, 0.0, delta * 1.2)
	deny_flash = move_toward(deny_flash, 0.0, delta * 2.4)
	jolt = move_toward(jolt, 0.0, delta * 1.8)

	var tilt_target := 0.0
	if left_released and not right_released:
		tilt_target = -0.13
		core_y = move_toward(core_y, CORE_HANG_Y + 12.0, delta * 90.0)
	elif right_released and not left_released:
		tilt_target = 0.13
		core_y = move_toward(core_y, CORE_HANG_Y + 12.0, delta * 90.0)
	elif left_released and right_released and not settled:
		settle_t = minf(1.0, settle_t + delta / SETTLE_TIME)
		var eased := 1.0 - pow(1.0 - settle_t, 3.0)
		core_y = lerpf(CORE_HANG_Y, CORE_SETTLED_Y, eased)
		if settle_t >= 1.0:
			settled = true
	core_tilt = move_toward(core_tilt, tilt_target, delta * 0.7)

	var lid_target := 0.0
	if lid_closed:
		lid_target = 1.0
	elif lid_failed:
		lid_target = 0.34
	lid_progress = move_toward(lid_progress, lid_target, delta * 2.2)
	lock_t = move_toward(lock_t, 1.0 if lid_locked else 0.0, delta * 4.0)
	hatch_t = move_toward(hatch_t, 1.0 if hatch_closed else 0.0, delta * 2.1)
	if hatch_closed and lid_locked:
		prop_t += delta

	if _core_body != null and is_instance_valid(_core_body):
		_core_body.position = Vector2(CORE_X, core_y)


func _act_spring(key: String) -> Dictionary:
	if key == "spring_left":
		if left_released:
			return {}
		left_released = true
	else:
		if right_released:
			return {}
		right_released = true
	_remove_target(key)
	return {"target": "spring", "state": "left" if key == "spring_left" else "right"}


func _activate(key: String) -> Dictionary:
	if key == "spring_left" or key == "spring_right":
		return _act_spring(key)
	if key == "lid":
		if lid_closed or lid_failed:
			return {}
		if not (left_released and right_released):
			lid_failed = true
			failed = true
			damaged = true
			flash = 1.0
			_remove_target("lid")
			return {"target": "lid", "ok": false, "failure": "磁芯还悬着，箱盖压坏了芯体"}
		lid_closed = true
		settled = true
		settle_t = 1.0
		core_y = CORE_SETTLED_Y
		_remove_target("lid")
		_remove_target("core")
		_install_lid.call_deferred()
		return {"target": "lid", "state": "closed"}
	if key == "lock":
		if not lid_closed or lid_locked:
			return {}
		lid_locked = true
		_remove_target("lock")
		return {"target": "lock", "state": "locked"}
	if key == "hatch":
		if hatch_closed:
			return {}
		if not lid_locked:
			hatch_closed = true
			failed = true
			damaged = true
			flash = 1.0
			jolt = 1.0
			_remove_target("hatch")
			return {"target": "hatch", "ok": false, "failure": "箱盖没锁，舱门一关震坏了磁芯"}
		hatch_closed = true
		_remove_target("hatch")
		return {"target": "hatch", "state": "closed"}
	return {}


func _install_lid() -> void:
	if not lid_closed:
		return
	_add_lid_body()
	_make_target("lock", LOCK, LOCK_SIZE)


func _hit_core() -> Dictionary:
	core_hit = true
	failed = true
	damaged = true
	flash = 1.0
	return {"target": "core", "ok": false, "failure": "滚珠撞了磁芯体"}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	if key == "core":
		_core_body = null
	targets.erase(key)


func _build_room() -> void:
	var floor := _static_body("Tarmac", _material(0.06, 0.80))
	_add_rect(floor, Rect2(-700.0, FLOOR_Y, 2680.0, 200.0))
	add_child(floor)
	for x in [-20.0, SIZE.x + 20.0]:
		var wall := _static_body("Wall", _material(0.06, 0.78))
		_add_rect(wall, Rect2(x - 20.0, -100.0, 40.0, 900.0))
		add_child(wall)

	# 外层木箱：左右箱板和箱底；箱口敞开，球可以从上面进。
	var left := _static_body("CrateLeft", _material(0.10, 0.65))
	_add_rect(left, Rect2(CRATE.position.x, CRATE.position.y + 10.0, 14.0, CRATE.size.y - 10.0))
	add_child(left)
	var right := _static_body("CrateRight", _material(0.10, 0.65))
	_add_rect(right, Rect2(CRATE.end.x - 14.0, CRATE.position.y + 10.0, 14.0, CRATE.size.y - 10.0))
	add_child(right)
	var bottom := _static_body("CrateBottom", _material(0.10, 0.65))
	_add_rect(bottom, Rect2(CRATE.position.x, CRATE.end.y - 14.0, CRATE.size.x, 14.0))
	add_child(bottom)

	var plane := _static_body("PlaneBody", _material(0.08, 0.60))
	_add_rect(plane, PLANE_BODY)
	add_child(plane)


func _build_targets() -> void:
	_make_target("spring_left", LEFT_PIN, PIN_SIZE)
	_make_target("spring_right", RIGHT_PIN, PIN_SIZE)
	_make_target("lid", LID_CRANK, CRANK_SIZE)
	_make_target("hatch", HATCH, HATCH_SIZE)


func _build_core() -> void:
	var body := AnimatableBody2D.new()
	body.name = "MagneticCore"
	body.sync_to_physics = false
	body.collision_layer = LAYER_SOLID
	body.collision_mask = 0
	body.position = Vector2(CORE_X, CORE_HANG_Y)
	_add_rect(body, Rect2(-CORE_SIZE / 2.0, CORE_SIZE))
	add_child(body)
	_core_body = body
	targets["core"] = body


func _add_lid_body() -> void:
	var lid := _static_body("CrateLid", _material(0.12, 0.62))
	_add_rect(lid, LID)
	add_child(lid)


func _make_target(key: String, position: Vector2, size: Vector2) -> void:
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
