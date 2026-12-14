extends Control

const ART_BACKGROUND = preload("res://assets/art/missions/red-brick-cart/bg_brickworks_1958.webp")
const ART_TERRAIN = preload("res://assets/art/missions/red-brick-cart/terrain_brickworks_1958.webp")
const ART_CLAY = preload("res://assets/art/missions/red-brick-cart/prop_clay.png")
const ART_BRICK = preload("res://assets/art/missions/red-brick-cart/prop_brick.png")
const ART_KILN = preload("res://assets/art/missions/red-brick-cart/prop_kiln.png")
const ART_CART = preload("res://assets/art/missions/red-brick-cart/prop_cart.png")
const ART_WHEEL = preload("res://assets/art/missions/red-brick-cart/prop_wheel.png")
const ART_BRIDGE = preload("res://assets/art/missions/red-brick-cart/prop_bridge.png")
const ART_SLING_STAND = preload("res://assets/art/missions/red-brick-cart/prop_sling_stand.png")

const Worksite = preload("./worksite.gd")
const WORKSITE := Worksite.SIZE
const POUCH := Worksite.POUCH
const NEAR_BANK := Worksite.NEAR_BANK
const FAR_BANK := Worksite.FAR_BANK
const PULL_FLOOR := 565.0 - Worksite.PROJECTILE_R - 1.0
const UNLOADING := 920.0
const REST_SPEED := 26.0
const MECHANISM_HIT_SPEED := 550.0
const SHOT_TIMEOUT := 8.0
const FINAL_DELIVERY_TIMEOUT := 18.0
const SETTLE_TIME := 0.45

enum ShotState { READY, AIMING, ACTIVE, FINISHED, SETTLING }

var _state := ShotState.READY
var _remaining := 3
var _pointer := -1
var _pull := POUCH
var _velocity := Vector2.ZERO
var _incoming_speed := 0.0
var _projectile: RigidBody2D
var _aim := PackedVector2Array()
var _trail := PackedVector2Array()
var _previous := PackedVector2Array()
var _guide_dirty := false
var _flight_time := 0.0
var _rest_time := 0.0
var _settle_time := 0.0
var _pending_failure := ""
var _next_trail_dot := 0.0
var _waiting_for_bridge := false
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _backdrop := Node2D.new()

@onready var _worksite: Worksite = $Worksite
@onready var _stock: Label = %Stock
@onready var _result: C1958MissionResult = $Result
@onready var _soundscape := Sfx.attach_soundscape(
	self,
	preload("res://assets/audio/bgm/bgm_early_campus.ogg")
)


func _ready() -> void:
	%Restart.pressed.connect(_restart)
	%Desk.pressed.connect(_leave)
	_result.retry_requested.connect(_restart)
	_result.desk_requested.connect(_leave)
	_backdrop.show_behind_parent = true
	add_child(_backdrop)
	_backdrop.draw.connect(_draw_backdrop)
	resized.connect(_fit_worksite)
	get_window().focus_exited.connect(_cancel_aim)
	_fit_worksite()
	_show_stock()


func _fit_worksite() -> void:
	_scene_scale = minf(size.x / WORKSITE.x, size.y / WORKSITE.y)
	_scene_offset = (size - WORKSITE * _scene_scale) * 0.5
	_backdrop.queue_redraw()
	queue_redraw()


func _input(event: InputEvent) -> void:
	var handled := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			handled = _pointer_button(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		handled = _pointer_motion(-1, event.position)
	elif event is InputEventScreenTouch:
		handled = _pointer_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		handled = _pointer_motion(event.index, event.position)
	if handled:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()
	elif not event.is_echo() and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		_restart()


func _pointer_button(pointer: int, position: Vector2, pressed: bool, canceled := false) -> bool:
	if _scene_scale <= 0.0:
		return false
	var point := (position - _scene_offset) / _scene_scale
	if pressed:
		if _state != ShotState.READY or point.distance_to(POUCH) > 42.0:
			return false
		_state = ShotState.AIMING
		_pointer = pointer
		_aim_at(point)
		Sfx.play("stretch")
	elif _state == ShotState.AIMING and pointer == _pointer:
		if canceled:
			_cancel_aim()
		else:
			_aim_at(point)
			_release()
	else:
		return false
	return true


func _pointer_motion(pointer: int, position: Vector2) -> bool:
	if _state != ShotState.AIMING or pointer != _pointer or _scene_scale <= 0.0:
		return false
	_aim_at((position - _scene_offset) / _scene_scale)
	return true


func _cancel_aim() -> void:
	if _state != ShotState.AIMING:
		return
	_state = ShotState.READY
	_pull = POUCH
	_aim.clear()
	queue_redraw()


func _aim_at(point: Vector2) -> void:
	_pull = POUCH + (point - POUCH).limit_length(Worksite.MAX_DRAG)
	_pull.y = minf(_pull.y, PULL_FLOOR)
	_velocity = (POUCH - _pull) * (Worksite.MAX_SPEED / Worksite.MAX_DRAG)
	_guide_dirty = true
	queue_redraw()


func _release() -> void:
	if _velocity.x <= 0.0 or _pull.distance_to(POUCH) < Worksite.MIN_DRAG:
		_cancel_aim()
		return
	_projectile = _worksite.launch(_pull, _velocity)
	_projectile.body_entered.connect(_on_projectile_contact)
	_incoming_speed = _velocity.length()
	_state = ShotState.ACTIVE
	_flight_time = 0.0
	_rest_time = 0.0
	_next_trail_dot = 0.0
	_aim.clear()
	_trail.clear()
	_remaining -= 1
	_show_stock()
	Sfx.play("launch")


func _on_projectile_contact(body: Node) -> void:
	if not is_instance_valid(_projectile) or _state == ShotState.FINISHED:
		return
	if body == _worksite.latch and _incoming_speed >= MECHANISM_HIT_SPEED:
		_drop_bridge.call_deferred()
	elif body == _worksite.chock and _incoming_speed >= MECHANISM_HIT_SPEED:
		_release_cart.call_deferred()
	elif _projectile.linear_velocity.length() > REST_SPEED:
		Sfx.play("impact_stone", 0.65)


func _drop_bridge() -> void:
	if _state == ShotState.FINISHED or _worksite.latch == null:
		return
	_waiting_for_bridge = true
	_worksite.release_bridge()
	Sfx.play("break_wood")


func _release_cart() -> void:
	if _state == ShotState.FINISHED or _worksite.chock == null:
		return
	_worksite.release_cart()
	_rest_time = 0.0
	Sfx.play("break_wood")


func _physics_process(delta: float) -> void:
	queue_redraw()
	if _state == ShotState.FINISHED:
		return
	if _state == ShotState.ACTIVE or _state == ShotState.SETTLING:
		_flight_time += delta
		_sample_projectile()
	if _pending_failure != "有红砖掉落" and _worksite.has_dropped_brick():
		_wait_to_fail("有红砖掉落")
	if _check_settlement(delta):
		return
	if _state == ShotState.AIMING and _guide_dirty:
		_guide_dirty = false
		_aim.clear()
		if _velocity.x > 0.0 and _pull.distance_to(POUCH) >= Worksite.MIN_DRAG:
			_aim = _worksite.predict(_pull, _velocity, delta)
		return
	if _state != ShotState.ACTIVE:
		return
	if _waiting_for_bridge:
		var bridge := _worksite.bridge
		if absf(bridge.rotation - _worksite.landing_angle) < 0.045 and absf(bridge.angular_velocity) < 0.5:
			_waiting_for_bridge = false
			Sfx.play("impact")
			if _worksite.cart.freeze:
				_end_shot()
				return
		elif _flight_time < SHOT_TIMEOUT:
			return
	if _remaining == 0 and not _worksite.cart.freeze and _worksite.latch == null:
		if _flight_time >= FINAL_DELIVERY_TIMEOUT:
			_wait_to_fail("板车未能抵达")
		return
	var projectile_still := not is_instance_valid(_projectile) or _projectile.linear_velocity.length() < REST_SPEED
	var quiet := projectile_still and (_worksite.cart.freeze or _worksite.cart_is_still())
	_rest_time = _rest_time + delta if quiet else 0.0
	if _rest_time >= 0.35 or _flight_time >= SHOT_TIMEOUT:
		_end_shot()


func _sample_projectile() -> void:
	if not is_instance_valid(_projectile):
		return
	_incoming_speed = _projectile.linear_velocity.length()
	var center := _projectile.position
	if center.x < -120.0 or center.x > WORKSITE.x + 120.0 or center.y > WORKSITE.y + 100.0:
		_clear_projectile()
	elif _flight_time >= _next_trail_dot:
		if _trail.is_empty() or center.distance_squared_to(_trail[-1]) > 16.0:
			_trail.append(center)
		_next_trail_dot = _flight_time + 0.04


func _has_delivered_cargo() -> bool:
	var center := _worksite.cart.position
	return center.x >= UNLOADING and center.y < FAR_BANK.y + 20.0 and _worksite.cargo_is_loaded()


func _check_settlement(delta: float) -> bool:
	var failed := not _pending_failure.is_empty()
	if not failed and not _has_delivered_cargo():
		_settle_time = 0.0
		return false
	var projectile_still := not is_instance_valid(_projectile) or _projectile.linear_velocity.length() < REST_SPEED
	var still := _worksite.cart_has_settled() and projectile_still and (failed or _worksite.cargo_has_settled())
	_settle_time = _settle_time + delta if still else 0.0
	if _settle_time >= SETTLE_TIME:
		_finish(not failed, _pending_failure)
	return true


func _wait_to_fail(title: String) -> void:
	_pending_failure = title
	_state = ShotState.SETTLING
	_settle_time = 0.0


func _clear_projectile() -> void:
	if is_instance_valid(_projectile):
		_projectile.queue_free()
	_projectile = null


func _end_shot() -> void:
	_clear_projectile()
	_waiting_for_bridge = false
	_previous = _trail.duplicate()
	if _remaining == 0:
		_wait_to_fail("红陶丸用完了，红砖还没送到")
	else:
		_state = ShotState.READY
		queue_redraw()


func _finish(won: bool, failure_title: String) -> void:
	_state = ShotState.FINISHED
	set_physics_process(false)
	queue_redraw()
	_clear_projectile()
	_worksite.stop_cart(won)
	queue_redraw()
	var outcome := Game.finish_mission(self, won)
	if outcome.is_empty():
		return
	outcome.merge({"won": won, "scored": false, "failure_title": failure_title}, true)
	Sfx.play("win" if won else "lose")
	_soundscape.settle()
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "红陶丸  ·  %d" % _remaining


func _restart() -> void:
	Game.restart_mission(self)


func _leave() -> void:
	Game.leave_mission(self)


func _draw() -> void:
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	_draw_bridge()
	_draw_cart()
	_draw_chock()
	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.2, Color(0.31, 0.19, 0.12, 0.36), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 3.1, Color("fff0c6"), true, -1.0, true)
	_draw_sling()
	if _state == ShotState.ACTIVE or _state == ShotState.SETTLING:
		for point in _trail:
			draw_circle(point, 2.0, Color(0.51, 0.26, 0.17, 0.32))
		if is_instance_valid(_projectile):
			_draw_clay(_projectile.position)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.072, 0.049, 0.032, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.70, 0.52, 0.32, 0.50), 1.5)


func _draw_backdrop() -> void:
	_backdrop.draw_rect(Rect2(Vector2.ZERO, size), Color("37271e"))
	_backdrop.draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	_backdrop.draw_texture_rect(ART_BACKGROUND, Rect2(Vector2.ZERO, WORKSITE), false)
	var terrain := PackedVector2Array(Worksite.TERRAIN_POINTS)
	var uv := PackedVector2Array()
	for point in terrain:
		uv.append(Vector2(point.x / WORKSITE.x, (point.y - 480.0) / (WORKSITE.y - 480.0)))
	_backdrop.draw_polygon(terrain, PackedColorArray([Color.WHITE]), uv, ART_TERRAIN)
	_backdrop.draw_polyline(PackedVector2Array([Vector2(0, 565), Vector2(355, 565), Vector2(400, 480), NEAR_BANK]), Color("bd925d"), 3, true)
	_backdrop.draw_polyline(PackedVector2Array([
		FAR_BANK, Vector2(Worksite.FAR_LIP.x, FAR_BANK.y), Worksite.FAR_LIP, Worksite.FAR_APRON, Vector2(1280, 560),
	]), Color("bd925d"), 3, true)
	for x in range(int(UNLOADING), int(UNLOADING) + 165, 20):
		_backdrop.draw_line(Vector2(x, FAR_BANK.y + 5), Vector2(x + 11, FAR_BANK.y + 5), Color("e3c398"), 2)
	for mark in range(52):
		var x := float((mark * 113 + 29) % 1275)
		if x > NEAR_BANK.x and x < FAR_BANK.x:
			continue
		var bank_top := FAR_BANK.y
		if x <= NEAR_BANK.x:
			bank_top = lerpf(565.0, 480.0, clampf((x - 355.0) / 45.0, 0.0, 1.0))
			if x >= 400.0:
				bank_top = lerpf(480.0, NEAR_BANK.y, (x - 400.0) / (NEAR_BANK.x - 400.0))
		elif x >= Worksite.FAR_LIP.x and x < Worksite.FAR_APRON.x:
			bank_top = lerpf(Worksite.FAR_LIP.y, Worksite.FAR_APRON.y, (x - Worksite.FAR_LIP.x) / (Worksite.FAR_APRON.x - Worksite.FAR_LIP.x))
		var y := bank_top + 7 + float((mark * 47) % 89)
		if y < WORKSITE.y:
			_backdrop.draw_line(Vector2(x, y), Vector2(x + 7 + mark % 19, y + 3), Color("947052"), 2)
	_backdrop.draw_texture_rect(ART_KILN, Worksite.KILN_BODY.merge(Worksite.KILN_CHIMNEY), false)
	for index in _worksite.masonry_bricks.size():
		_draw_brick(_backdrop, _worksite.masonry_bricks[index], index * 7)
	for bar in Worksite.SCAFFOLD_BARS:
		_backdrop.draw_line(bar[0], bar[1], bar[3], bar[2], true)


func _draw_chock() -> void:
	if not is_instance_valid(_worksite.chock):
		var bounds := Rect2(-Worksite.SPLINTER_SIZE / 2.0, Worksite.SPLINTER_SIZE)
		for piece in _worksite.splinters:
			draw_set_transform(_scene_offset + piece.position * _scene_scale, piece.rotation, Vector2.ONE * _scene_scale)
			draw_rect(bounds, Color("9e6740"))
			draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, 2)), Color("cb9560"))
		draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
		return
	var pose := _worksite.chock.transform
	var foot := pose.origin
	var tip := pose * (Worksite.CHOCK_TOP - Worksite.CHOCK_FOOT)
	var shoe := pose * (Worksite.CHOCK_SHOE - Worksite.CHOCK_FOOT)
	draw_line(shoe, foot, Color("6e412c"), 11, true)
	draw_line(foot, tip, Color("6e412c"), 15, true)
	draw_line(foot + Vector2(2, 0), tip + Vector2(2, 0), Color("bd8050"), 7, true)
	draw_line(tip, tip.lerp(foot, 0.19), Color("a24b31"), 16, true)
	draw_circle(tip.lerp(foot, 0.05), 3, Color("eec99c"), true, -1.0, true)
	draw_circle(foot, 9, Color("633c29"), true, -1.0, true)


func _draw_brick(canvas: CanvasItem, bounds: Rect2, shade: int) -> void:
	var tint := Color.WHITE.darkened(0.03 * float(shade % 6))
	canvas.draw_texture_rect(ART_BRICK, bounds, false, tint)


func _draw_bridge() -> void:
	var pivot := _worksite.bridge.position
	var rotation := _worksite.bridge.rotation
	draw_set_transform(_scene_offset + pivot * _scene_scale, rotation, Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_BRIDGE, Rect2(0.0, -Worksite.BRIDGE_WIDTH / 2.0, Worksite.BRIDGE_LENGTH, Worksite.BRIDGE_WIDTH), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	draw_circle(pivot, 10, Color("633c29"), true, -1.0, true)
	draw_circle(pivot, 4, Color("cab19a"), true, -1.0, true)
	if is_instance_valid(_worksite.latch):
		var latch := _worksite.latch.position
		draw_rect(Rect2(latch - Worksite.LATCH_SIZE / 2.0, Worksite.LATCH_SIZE), Color("663b26"))
		draw_rect(Rect2(latch - Vector2(20, 8), Vector2(40, 15)), Color("b75b3b"))
		for side in [-14, 14]:
			draw_circle(latch + Vector2(side, 0), 2.8, Color("eed4a3"))


func _draw_cart() -> void:
	var pose := _worksite.cart.transform
	draw_set_transform(_scene_offset + pose.origin * _scene_scale, pose.get_rotation(), Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_CART, Rect2(-74.0, -49.0, 150.0, 35.0), false)
	var brick_bounds := Rect2(-Worksite.BRICK_SIZE / 2.0, Worksite.BRICK_SIZE)
	for index in _worksite.cargo.size():
		var brick := _worksite.cargo[index]
		draw_set_transform(_scene_offset + brick.position * _scene_scale, brick.rotation, Vector2.ONE * _scene_scale)
		_draw_brick(self, brick_bounds, index * 7)
	draw_set_transform(_scene_offset + pose.origin * _scene_scale, pose.get_rotation(), Vector2.ONE * _scene_scale)
	draw_line(Worksite.CART_HANDLE[0], Worksite.CART_HANDLE[1], Color("65432b"), 6, true)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	for wheel in _worksite.wheels:
		var center := wheel.position
		draw_circle(center, Worksite.WHEEL_RADIUS, Color("4d3425"), true, -1.0, true)
		draw_circle(center, 12, Color("bb925e"), true, -1.0, true)
		draw_set_transform(_scene_offset + wheel.position * _scene_scale, wheel.rotation,
			Vector2.ONE * _scene_scale)
		draw_texture_rect(ART_WHEEL, Rect2(-15.0, -15.0, 30.0, 30.0), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in range(24):
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.20, 0.12, 0.08, 0.22))


func _draw_sling() -> void:
	var fork_left := Vector2(192, 428)
	var fork_right := Vector2(231, 430)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(215, 564), Vector2(33, 5))
	draw_texture_rect(ART_SLING_STAND, Rect2(186.0, 424.0, 52.0, 134.0), false)
	draw_polyline(PackedVector2Array([fork_left, cup, fork_right]), Color("793f2b"), 5, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		_draw_clay(cup)


func _draw_clay(center: Vector2) -> void:
	draw_texture_rect(ART_CLAY, Rect2(center - Vector2.ONE * Worksite.PROJECTILE_R, Vector2.ONE * Worksite.PROJECTILE_R * 2.0), false)
