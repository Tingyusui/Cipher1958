extends Node2D

# 与 Godot Demo 的投射物、弹弓参数和碰撞层一致。
const GRAVITY_SCALE := 1560.0 / 980.0
const MAX_DRAG := 132.0
const MAX_SPEED := 1280.0
const MIN_DRAG := 10.0
const PROJECTILE_R := 16.0
const LAYER_STRUCTURE := 1
const LAYER_PROJECTILE := 2
const LAYER_TERRAIN := 4
const LAYER_CART := 8
const LAYER_CARGO := 16
const PROJECTILE_MASK := LAYER_STRUCTURE | LAYER_TERRAIN | LAYER_CART | LAYER_CARGO

const SIZE := Vector2(1280, 720)
const POUCH := Vector2(205, 448)
const NEAR_BANK := Vector2(640, 516)
const HINGE := Vector2(640, 524)
const FAR_BANK := Vector2(831, 560)
const FAR_LIP := Vector2(843, 542)
const FAR_APRON := Vector2(918, 560)
const UNLOADING_GROUND := Rect2(1000, 455, 105, 130)
const STOP_SPEED := 3.0
const BRIDGE_START := -PI / 2.0 + 0.035
const BRIDGE_LENGTH := 201.0
const BRIDGE_INSET := 14.0
const BRIDGE_WIDTH := 18.0
const LATCH_CENTER := Vector2(644, 316)
const LATCH_SIZE := Vector2(46, 24)
const CHOCK_TOP := Vector2(562, 359)
const CHOCK_FOOT := Vector2(537, 500)
const CHOCK_SHOE := Vector2(514, 498)
const SPLINTER_SIZE := Vector2(11, 5)
const CART_START := Vector2(455, 471)
const CART_SLOPE := 0.15
const CART_CARGO_ORIGIN := Vector2(-59, -26)
const CART_CARGO_ROWS := 3
const CART_CARGO_COLUMNS := 5
const CART_BED := Rect2(-74, -26, 150, 12)
const CART_RAILS := [Rect2(-74, -49, 7, 23), Rect2(69, -46, 7, 20)]
const CART_HANDLE := [Vector2(-65, -19), Vector2(-92, -5)]
const CART_AXLES := [Vector2(-44, 0), Vector2(46, 0)]
const WHEEL_RADIUS := 17.0
const BRICK_SIZE := Vector2(22, 14)
const KILN_BODY := Rect2(0, 443, 50, 122)
const KILN_CHIMNEY := Rect2(9, 416, 33, 27)
const KILN_DOOR := Rect2(14, 493, 22, 72)
const SLING_FORK := Vector2(213, 484)
const SLING_FOOT := Vector2(215, 555)
const YARD_BRICKS := Vector2(275, 565)
const WALL_BRICKS := Vector2(1114, 560)
const SCAFFOLD_BARS := [
	[Vector2(1128, 560), Vector2(1128, 306), 10.0, Color("694628")],
	[Vector2(1262, 560), Vector2(1262, 306), 10.0, Color("694628")],
	[Vector2(1112, 388), Vector2(1275, 388), 12.0, Color("906d45")],
	[Vector2(1128, 529), Vector2(1262, 392), 7.0, Color("83603d")],
]
const TERRAIN_POINTS := [
	Vector2(0, 565), Vector2(355, 565), Vector2(400, 480), NEAR_BANK,
	Vector2(654, 658), Vector2(815, 666), FAR_BANK, Vector2(FAR_LIP.x, FAR_BANK.y),
	FAR_LIP, FAR_APRON, Vector2(1280, 560),
	SIZE, Vector2(0, 720),
]

var terrain: StaticBody2D
var latch: StaticBody2D
var bridge: RigidBody2D
var chock: RigidBody2D
var splinters: Array[RigidBody2D] = []
var cart: RigidBody2D
var wheels: Array[RigidBody2D] = []
var cargo: Array[RigidBody2D] = []
var masonry_bricks: Array[Rect2] = []
var landing_angle := 0.0
var _projectile_shape := CircleShape2D.new()


func _ready() -> void:
	_projectile_shape.radius = PROJECTILE_R
	_build_terrain()
	_build_unloading_ground()
	_build_foreground()
	_build_bridge()
	_build_cart()


func launch(spawn: Vector2, velocity: Vector2) -> RigidBody2D:
	var shot := _rigid_body("RedClay", spawn, LAYER_PROJECTILE, PROJECTILE_MASK)
	shot.mass = PI * PROJECTILE_R * PROJECTILE_R * 0.005
	shot.physics_material_override = _material(0.34, 0.50)
	shot.linear_damp = 0.0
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
	query.collision_mask = PROJECTILE_MASK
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
		if fraction < 1.0 or position.x > SIZE.x or position.y > SIZE.y:
			break
	return points


func release_bridge() -> void:
	if latch == null:
		return
	latch.queue_free()
	latch = null
	bridge.freeze = false
	bridge.sleeping = false


func release_cart() -> void:
	if chock == null:
		return
	chock.queue_free()
	chock = null
	_split_chock(CHOCK_FOOT, CHOCK_TOP, 10)
	_split_chock(CHOCK_SHOE, CHOCK_FOOT, 2)
	_set_cart_frozen(false)


func _split_chock(start: Vector2, end: Vector2, count: int) -> void:
	var angle := (end - start).angle()
	for index in count:
		var center := start.lerp(end, (float(index) + 0.5) / float(count))
		var piece := _rigid_body("Splinter", center, LAYER_STRUCTURE, PROJECTILE_MASK | LAYER_PROJECTILE)
		piece.rotation = angle
		piece.mass = 0.035
		piece.physics_material_override = _material(0.10, 0.38)
		_add_rect(piece, Rect2(-SPLINTER_SIZE / 2.0, SPLINTER_SIZE))
		piece.linear_velocity = Vector2(300.0 + index * 15.0, -135.0 - index * 9.0)
		piece.angular_velocity = 2.0 + index * 0.15
		add_child(piece, true)
		splinters.append(piece)


func stop_cart(secure_cargo: bool) -> void:
	_set_cart_frozen(true)
	if secure_cargo:
		for brick in cargo:
			brick.freeze = true


func cart_is_still() -> bool:
	return cart.linear_velocity.length_squared() < 26.0 * 26.0 and absf(cart.angular_velocity) < 0.4


func cart_has_settled() -> bool:
	return _is_settled(cart, 40.0) and wheels.all(func(wheel: RigidBody2D) -> bool: return _is_settled(wheel, WHEEL_RADIUS))


func cargo_has_settled() -> bool:
	return cargo.all(func(brick: RigidBody2D) -> bool: return _is_settled(brick, BRICK_SIZE.x / 2.0))


static func _is_settled(body: RigidBody2D, radius: float) -> bool:
	return body.freeze or body.sleeping or (body.linear_velocity.length_squared() <= STOP_SPEED * STOP_SPEED \
		and absf(body.angular_velocity) * radius <= STOP_SPEED)


func cargo_is_loaded() -> bool:
	var height := BRICK_SIZE.y * (CART_CARGO_ROWS + 1)
	var bed := Rect2(CART_BED.position - Vector2(0, height), Vector2(CART_BED.size.x, height))
	return cargo.all(func(brick: RigidBody2D) -> bool: return bed.has_point(cart.to_local(brick.global_position)))


func has_dropped_brick() -> bool:
	for brick in cargo:
		var center := brick.position
		var local := cart.to_local(brick.global_position)
		if center.x < -BRICK_SIZE.x or center.x > SIZE.x + BRICK_SIZE.x or center.y > SIZE.y + BRICK_SIZE.y:
			return true
		if local.y > CART_BED.position.y + BRICK_SIZE.y / 2.0:
			return true
		if local.x >= CART_BED.position.x and local.x <= CART_BED.end.x:
			continue
		# 还在车斗里的砖擦到竖板时仍算装载，落到车斗外的地面才算丢失。
		for body in brick.get_colliding_bodies():
			if body == bridge or (body is PhysicsBody2D and bool(body.collision_layer & LAYER_TERRAIN)):
				return true
	return false


func _set_cart_frozen(frozen: bool) -> void:
	cart.freeze = frozen
	for wheel in wheels:
		wheel.freeze = frozen
		wheel.sleeping = frozen
	cart.sleeping = frozen


func _build_terrain() -> void:
	terrain = StaticBody2D.new()
	terrain.name = "Earth"
	terrain.collision_layer = LAYER_TERRAIN
	terrain.collision_mask = 0
	terrain.physics_material_override = _material(0.05, 0.70)
	var profile := CollisionPolygon2D.new()
	profile.polygon = PackedVector2Array(TERRAIN_POINTS)
	terrain.add_child(profile)
	add_child(terrain)


func _build_unloading_ground() -> void:
	var apron := Area2D.new()
	apron.name = "UnloadingGround"
	apron.collision_layer = 0
	apron.collision_mask = LAYER_CART
	apron.linear_damp_space_override = Area2D.SPACE_OVERRIDE_COMBINE
	apron.linear_damp = 1.6
	apron.angular_damp_space_override = Area2D.SPACE_OVERRIDE_COMBINE
	apron.angular_damp = 0.35
	var shape := RectangleShape2D.new()
	shape.size = UNLOADING_GROUND.size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = UNLOADING_GROUND.get_center()
	apron.add_child(collider)
	add_child(apron)


func _build_foreground() -> void:
	var kiln := _static_body("Kiln", _material(0.06, 0.78))
	_add_rect(kiln, KILN_BODY)
	_add_rect(kiln, KILN_CHIMNEY)
	add_child(kiln)

	var masonry := _static_body("Masonry", _material(0.06, 0.78))
	masonry_bricks = brick_rects(YARD_BRICKS, 3, 2)
	masonry_bricks.append_array(brick_rects(WALL_BRICKS, 7, 11, true))
	for bounds in masonry_bricks:
		_add_rect(masonry, bounds)
	add_child(masonry)

	var timber := _static_body("Scaffolding", _material(0.16, 0.62))
	for bar in SCAFFOLD_BARS:
		_add_bar(timber, bar[0], bar[1], bar[2])
	add_child(timber)

	var base := _static_body("SlingBase", _material(0.16, 0.62))
	_add_bar(base, SLING_FORK, SLING_FOOT, 14.0)
	add_child(base)


func _build_bridge() -> void:
	var anchor := StaticBody2D.new()
	anchor.name = "Abutment"
	anchor.position = HINGE
	anchor.collision_layer = 0
	anchor.collision_mask = 0
	add_child(anchor)

	bridge = _rigid_body("Bridge", HINGE, LAYER_STRUCTURE, LAYER_CART | LAYER_PROJECTILE | LAYER_TERRAIN)
	bridge.rotation = BRIDGE_START
	bridge.mass = 8.0
	bridge.angular_damp = 1.9
	bridge.freeze = true
	bridge.physics_material_override = _material(0.04, 0.60)
	_add_rect(bridge, Rect2(BRIDGE_INSET, -BRIDGE_WIDTH / 2.0, BRIDGE_LENGTH - BRIDGE_INSET, BRIDGE_WIDTH))
	add_child(bridge)
	# 桥板落在实画的对岸，铰链端留出转动空间。
	landing_angle = (FAR_BANK - Vector2(0, BRIDGE_WIDTH / 2.0) - HINGE).angle()
	_pin(anchor, bridge, HINGE)

	latch = StaticBody2D.new()
	latch.name = "Latch"
	latch.position = LATCH_CENTER
	latch.collision_layer = LAYER_STRUCTURE
	latch.collision_mask = 0
	latch.physics_material_override = _material(0.16, 0.62)
	_add_rect(latch, Rect2(-LATCH_SIZE / 2.0, LATCH_SIZE))
	add_child(latch)


func _build_cart() -> void:
	var cart_mask := LAYER_STRUCTURE | LAYER_TERRAIN | LAYER_PROJECTILE | LAYER_CARGO
	cart = _rigid_body("Cart", CART_START, LAYER_CART, cart_mask)
	cart.rotation = atan(CART_SLOPE)
	cart.mass = 12.0
	cart.angular_damp = 1.5
	cart.freeze = true
	cart.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	cart.center_of_mass = Vector2(0, -15)
	cart.physics_material_override = _material(0.10, 0.55)
	_add_rect(cart, CART_BED)
	for rail: Rect2 in CART_RAILS:
		_add_rect(cart, rail)
	_add_bar(cart, CART_HANDLE[0], CART_HANDLE[1], 6.0)
	add_child(cart)
	for axle: Vector2 in CART_AXLES:
		var center := cart.transform * axle
		var wheel := _rigid_body("Wheel", center, LAYER_CART, cart_mask)
		wheel.mass = 1.25
		wheel.freeze = true
		wheel.physics_material_override = _material(0.04, 0.65)
		var circle := CircleShape2D.new()
		circle.radius = WHEEL_RADIUS
		_add_shape(wheel, circle)
		add_child(wheel, true)
		_pin(cart, wheel, center)
		wheels.append(wheel)
	_build_cargo()

	chock = _rigid_body("Chock", CHOCK_FOOT, LAYER_STRUCTURE, cart_mask | LAYER_CART)
	chock.mass = 1.4
	chock.freeze = true
	chock.physics_material_override = _material(0.16, 0.62)
	_add_bar(chock, Vector2.ZERO, CHOCK_TOP - CHOCK_FOOT, 16.0)
	_add_bar(chock, Vector2.ZERO, CHOCK_SHOE - CHOCK_FOOT, 11.0)
	add_child(chock)


func _build_cargo() -> void:
	var bounds := Rect2(-BRICK_SIZE / 2.0, BRICK_SIZE)
	var brick_material := _material(0.04, 0.86)
	for rect in brick_rects(CART_CARGO_ORIGIN, CART_CARGO_COLUMNS, CART_CARGO_ROWS):
		var brick := _rigid_body("CargoBrick", cart.transform * rect.get_center(), LAYER_CARGO, PROJECTILE_MASK | LAYER_PROJECTILE)
		brick.mass = BRICK_SIZE.x * BRICK_SIZE.y * 0.0011
		brick.rotation = cart.rotation
		brick.physics_material_override = brick_material
		brick.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
		brick.contact_monitor = true
		brick.max_contacts_reported = 8
		_add_rect(brick, bounds)
		add_child(brick, true)
		cargo.append(brick)


static func brick_offset(column: int, row: int) -> Vector2:
	return Vector2(column * BRICK_SIZE.x + (row % 2) * 7, -(row + 1) * BRICK_SIZE.y)


static func brick_rects(origin: Vector2, columns: int, rows: int, window := false) -> Array[Rect2]:
	var bricks: Array[Rect2] = []
	for row in rows:
		for column in columns:
			if window and row > 4 and row < 10 and column > 2 and column < 6:
				continue
			bricks.append(Rect2(origin + brick_offset(column, row), BRICK_SIZE))
	return bricks


func _static_body(body_name: String, material: PhysicsMaterial) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = body_name
	body.collision_layer = LAYER_TERRAIN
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


func _pin(first: PhysicsBody2D, second: PhysicsBody2D, position: Vector2) -> PinJoint2D:
	var pin := PinJoint2D.new()
	pin.position = position
	pin.disable_collision = true
	add_child(pin)
	pin.node_a = pin.get_path_to(first)
	pin.node_b = pin.get_path_to(second)
	return pin


func _add_rect(body: PhysicsBody2D, bounds: Rect2) -> void:
	var rectangle := RectangleShape2D.new()
	rectangle.size = bounds.size
	_add_shape(body, rectangle, bounds.get_center())


func _add_bar(body: PhysicsBody2D, start: Vector2, end: Vector2, width: float) -> void:
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(start.distance_to(end), width)
	_add_shape(body, rectangle, (start + end) * 0.5, (end - start).angle())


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
