extends Node2D
## 《找管》房间：1960 年玉泉路 107 机机房。
## 机关顺序：拉检修闸 → 打开翻红牌机柜的模块锁 → 换管后合闸。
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

const SWITCH := Vector2(150, 430)
const SWITCH_SIZE := Vector2(34, 44)
const CABINET_X := [290.0, 406.0, 522.0, 638.0, 754.0, 870.0]
const CABINET_TOP := 250.0
const CABINET_W := 104.0
const CABINET_H := 350.0
const LATCH_Y := 560.0
const LATCH_SIZE := Vector2(28, 24)
const FAULT_INDEX := 2
const CABINET_NAMES := ["运算一", "运算二", "存储一", "存储二", "电源一", "电源二"]
const REPAIR_TIME := 1.6

var power_off := false
var module_open := false
var repairing := false
var repair_done := false
var trip_failed := false

var glow := 1.0
var switch_throw := 0.0
var drawer := 0.0
var flag_lower := 0.0
var smoke_t := 0.0
var flash := 0.0
var deny_flash := 0.0
var wrong_index := -1
var repair_time := -1.0
var elapsed := 0.0
var tape_roll := 0.0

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


## 返回 {target, state/failure/locked/wrong}。不是机关则返回空字典。
func strike(body: Node) -> Dictionary:
	if body == null:
		return {}
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> void:
	elapsed += delta
	glow = move_toward(glow, 1.0 if not power_off else 0.12, delta * 2.2)
	switch_throw = move_toward(switch_throw, 1.0 if power_off else 0.0, delta * 4.5)
	drawer = move_toward(drawer, 1.0 if module_open else 0.0, delta * 3.0)
	flag_lower = move_toward(flag_lower, 1.0 if (module_open or repairing or repair_done) else 0.0, delta * 2.2)
	smoke_t += delta
	deny_flash = move_toward(deny_flash, 0.0, delta * 2.5)
	flash = move_toward(flash, 0.0, delta * 1.4)
	if repairing:
		repair_time += delta
		tape_roll = move_toward(tape_roll, 1.0, delta * 1.3)
		if repair_time >= REPAIR_TIME:
			repair_done = true


func latch_pos(index: int) -> Vector2:
	return Vector2(CABINET_X[index] + CABINET_W / 2.0, LATCH_Y)


func cabinet_pos(index: int) -> Vector2:
	return Vector2(CABINET_X[index], CABINET_TOP)


func _activate(key: String) -> Dictionary:
	if key == "switch":
		if repairing or repair_done or trip_failed:
			return {}
		if not power_off:
			power_off = true
			return {"target": "switch", "state": "off"}
		if not module_open:
			trip_failed = true
			power_off = true
			flash = 1.0
			_remove_target("switch")
			return {"target": "switch", "ok": false, "failure": "坏管没换，合闸又跳了"}
		repairing = true
		module_open = false
		power_off = false
		repair_time = 0.0
		_remove_target("switch")
		return {"target": "switch", "state": "on"}
	if key.begins_with("latch_"):
		var index := int(key.get_slice("_", 1))
		if module_open or repairing or repair_done or trip_failed:
			return {}
		if not power_off:
			deny_flash = 1.0
			wrong_index = index
			return {"target": "latch", "locked": true}
		if index != FAULT_INDEX:
			deny_flash = 1.0
			wrong_index = index
			return {"target": "latch", "wrong": true}
		module_open = true
		var keys := targets.keys()
		for latch_key in keys:
			if String(latch_key).begins_with("latch_"):
				_remove_target(latch_key)
		return {"target": "latch", "state": "open"}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)


func _build_room() -> void:
	# 地板、天花板和左右墙：托住打偏的螺帽，不参与画面构图。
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
	_make_target("switch", SWITCH, SWITCH_SIZE)
	for i in range(CABINET_X.size()):
		_make_target("latch_%d" % i, latch_pos(i), LATCH_SIZE)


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
