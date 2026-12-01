extends Node2D

# 1989 合肥光源第一束光：光束线准直。
# 光脉冲不走重力，只沿直线飞、在两面 45° 反射镜上折向；
# 墙与铅砖吸收光，观察窗被打裂就失败。
const LAYER_SOLID := 1

const SIZE := Vector2(1280, 720)
const POUCH := Vector2(272, 470)
const PULL_FLOOR := 640.0
const MIN_DRAG := 22.0
const MAX_DRAG := 150.0
const LIGHT_SPEED := 1500.0
const SHOT_TIMEOUT := 3.4

const MIRROR_A := Vector2(700, 470)
const MIRROR_B := Vector2(700, 200)
const SCREEN := Vector2(500, 300)
const SHUTTER := Vector2(880, 360)
const MONO := Vector2(1030, 160)
const STATION := Vector2(1130, 212)
const PORT := Vector2(600, 520)

const SCREEN_SIZE := Vector2(30, 36)
const SHUTTER_SIZE := Vector2(28, 28)
const MONO_SIZE := Vector2(30, 24)
const STATION_SIZE := Vector2(36, 60)
const PORT_SIZE := Vector2(34, 26)

const SHIELD := Rect2(950.0, 240.0, 16.0, 392.0)

var screen_seen := false
var shutter_open := false
var mono_set := false
var station_lit := false
var port_cracked := false

var elapsed := 0.0
var screen_flash := 0.0
var shutter_turn := 0.0
var mono_turn := 0.0
var first_light := 0.0
var ring_current := 0.0
var port_crack := 0.0
var failure_flash := 0.0

var targets: Dictionary = {}
var _target_bodies: Dictionary = {}
var _absorbing: Array[Node] = []
var _mirror_shape := RectangleShape2D.new()

var photon_active := false
var photon_position := Vector2.ZERO
var photon_direction := Vector2.ZERO
var photon_trail := PackedVector2Array()
var photon_glint := 0.0
var photon_travel := 0.0
var _photon_events: Array[Dictionary] = []


func _ready() -> void:
	_mirror_shape.size = Vector2(130.0, 10.0)
	_build_room()
	_build_targets()


## 光脉冲不走刚体：按帧沿射线推进，和瞄准预览用同一套折射规则。
func launch(spawn: Vector2, velocity: Vector2) -> void:
	photon_active = true
	photon_position = spawn
	photon_direction = velocity.normalized()
	photon_trail = PackedVector2Array([spawn])
	photon_glint = 0.0
	photon_travel = 0.0
	_photon_events.clear()


func stop_photon() -> void:
	photon_active = false


func take_events() -> Array[Dictionary]:
	var events := _photon_events
	_photon_events = []
	return events


func predict(spawn: Vector2, velocity: Vector2, _step: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var query := PhysicsRayQueryParameters2D.new()
	query.collision_mask = LAYER_SOLID
	var space := get_world_2d().direct_space_state
	var from := spawn
	var direction := velocity.normalized()
	for bounce in 5:
		query.from = from
		query.to = from + direction * 2400.0
		var hit := space.intersect_ray(query)
		var end_point := from + direction * 2400.0
		if not hit.is_empty():
			end_point = hit["position"]
		var segment := end_point - from
		var count := maxi(1, int(segment.length() / 24.0))
		for index in range(1, count + 1):
			points.append(from + segment * (float(index) / float(count)))
		if hit.is_empty():
			break
		var collider: Object = hit.get("collider")
		if collider == null or not collider.has_meta("mirror"):
			break
		direction = direction.bounce(hit["normal"])
		from = end_point + direction * 0.8
	return points


## 返回 {target, ok, failure?/locked?/message?}；墙返回 {absorb:true}；镜面返回空。
func strike(body: Node) -> Dictionary:
	if body == null:
		return {}
	if _absorbing.has(body):
		return {"absorb": true}
	for key: String in targets.keys():
		if targets[key] == body:
			return _activate(key)
	return {}


func advance(delta: float) -> String:
	elapsed += delta
	screen_flash = move_toward(screen_flash, 1.0 if screen_seen else 0.0, delta * 2.4)
	shutter_turn = move_toward(shutter_turn, 1.0 if shutter_open else 0.0, delta * 2.0)
	mono_turn = move_toward(mono_turn, 1.0 if mono_set else 0.0, delta * 1.8)
	port_crack = move_toward(port_crack, 1.0 if port_cracked else 0.0, delta * 2.6)
	photon_glint = move_toward(photon_glint, 0.0, delta * 5.0)
	failure_flash = move_toward(failure_flash, 0.0, delta * 1.1)
	if station_lit:
		first_light = move_toward(first_light, 1.0, delta * 0.85)
		ring_current = move_toward(ring_current, 1.0, delta * 0.60)
	if photon_active:
		_advance_photon(delta)
	return ""


func _advance_photon(delta: float) -> void:
	var budget := LIGHT_SPEED * delta
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.new()
	query.collision_mask = LAYER_SOLID
	var guard := 0
	while budget > 0.001 and photon_active and guard < 8:
		guard += 1
		var from := photon_position
		var to := from + photon_direction * budget
		query.from = from
		query.to = to
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			photon_position = to
			photon_travel += budget
			photon_trail.append(to)
			if photon_travel > 6000.0:
				photon_active = false
				_photon_events.append({"absorb": true, "at": to})
			return
		var point: Vector2 = hit["position"]
		var body: Node = hit.get("collider")
		var travelled := from.distance_to(point)
		photon_trail.append(point)
		photon_position = point
		photon_travel += travelled
		budget -= travelled
		if body != null and body.has_meta("mirror"):
			var normal: Vector2 = hit["normal"]
			photon_direction = photon_direction.bounce(normal)
			photon_position = point + photon_direction * 0.8
			photon_trail.append(photon_position)
			photon_glint = 1.0
			_photon_events.append({"mirror": true, "at": point})
			continue
		var result := strike(body)
		if result.is_empty() or result.has("absorb"):
			photon_active = false
			_photon_events.append({"absorb": true, "at": point})
			return
		photon_active = false
		result["at"] = point
		_photon_events.append(result)
		return


func targets_left() -> int:
	var left := 0
	if not screen_seen:
		left += 1
	if not shutter_open:
		left += 1
	if not mono_set:
		left += 1
	if not station_lit:
		left += 1
	return left


func _activate(key: String) -> Dictionary:
	match key:
		"screen":
			if screen_seen or station_lit or port_cracked:
				return {}
			screen_seen = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"shutter":
			if shutter_open or station_lit or port_cracked:
				return {}
			shutter_open = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"mono":
			if mono_set or station_lit or port_cracked:
				return {}
			mono_set = true
			_remove_target(key)
			return {"target": key, "ok": true}
		"station":
			if station_lit or port_cracked:
				return {}
			if not (screen_seen and shutter_open and mono_set):
				return {
					"target": key,
					"ok": false,
					"locked": true,
					"message": "实验站还锁着：荧光靶、光闸、单色器先对好",
				}
			station_lit = true
			first_light = 0.0
			_remove_target(key)
			return {"target": key, "ok": true}
		"port":
			if port_cracked or station_lit:
				return {}
			port_cracked = true
			failure_flash = 1.0
			_remove_target(key)
			return {"target": key, "ok": false, "failure": "观察窗裂了，真空掉了，出光调试被迫停下"}
	return {}


func _remove_target(key: String) -> void:
	var body: Node = targets.get(key)
	if is_instance_valid(body):
		body.queue_free()
	targets.erase(key)
	_target_bodies.erase(key)


func _build_room() -> void:
	var floor := _static_body("Floor", _material(0.05, 0.9))
	_add_rect(floor, Rect2(-40.0, 640.0, 1360.0, 160.0))
	_absorb(floor)
	var ceiling := _static_body("Ceiling", _material(0.05, 0.9))
	_add_rect(ceiling, Rect2(-40.0, 40.0, 1360.0, 40.0))
	_absorb(ceiling)
	for x in [80.0, 1200.0]:
		var wall := _static_body("Wall", _material(0.05, 0.9))
		_add_rect(wall, Rect2(x - 10.0, 40.0, 20.0, 640.0))
		_absorb(wall)
	var shield := _static_body("LeadShield", _material(0.05, 0.9))
	_add_rect(shield, SHIELD)
	_absorb(shield)
	_make_mirror("MirrorA", MIRROR_A, -PI / 4.0)
	_make_mirror("MirrorB", MIRROR_B, -PI / 4.0)


func _build_targets() -> void:
	_make_target("screen", SCREEN, SCREEN_SIZE)
	_make_target("shutter", SHUTTER, SHUTTER_SIZE)
	_make_target("mono", MONO, MONO_SIZE)
	_make_target("station", STATION, STATION_SIZE)
	_make_target("port", PORT, PORT_SIZE)


func _make_mirror(mirror_name: String, position: Vector2, angle: float) -> void:
	var body := _static_body(mirror_name, _material(1.0, 0.0))
	body.position = position
	body.rotation = angle
	body.set_meta("mirror", true)
	_add_shape(body, _mirror_shape)
	add_child(body)


func _make_target(key: String, position: Vector2, size: Vector2) -> void:
	var body := _static_body(key, _material(0.08, 0.62))
	body.position = position
	_add_rect(body, Rect2(-size / 2.0, size))
	add_child(body)
	_target_bodies[key] = body
	targets[key] = body


func _absorb(body: Node) -> void:
	add_child(body)
	_absorbing.append(body)


func _static_body(body_name: String, material: PhysicsMaterial) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = body_name
	body.collision_layer = LAYER_SOLID
	body.collision_mask = 0
	body.physics_material_override = material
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
