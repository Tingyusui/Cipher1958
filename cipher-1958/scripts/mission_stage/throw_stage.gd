## 横向投掷场地。场景保有自己的目标、节奏与胜负规则。
extends Node2D

const StageArt := preload("stage_art.gd")
const HudScene := preload("throw_hud.tscn")
const ResultScene := preload("res://scenes/menu/mission_result.tscn")
const FIELD_SIZE := Vector2(2240, 720)
const SLING_VIEW := Vector2(640, 360)
const OVERVIEW := Vector2(1400, 360)
const OVERVIEW_ZOOM := Vector2(0.78, 0.78)
const INTRO_HOLD := 5.0
const INTRO_PAN_TIME := 1.6
const RETURN_TIME := 0.9
const FOLLOW_SPEED := 8.0
const BACKDROP_PARALLAX := 0.17
const ANCHOR := Vector2(176, 526)
const GROUND := 618.0
const GRAVITY := 730.0
const MAX_SPEED := 1650.0
const MAX_PULL := 148.0
const RADIUS := 8.0
const GROUND_CONTACT := GROUND - RADIUS
const GROUND_RESTITUTION := 0.46
const PIECE_RESTITUTION := 0.40
const BOUNCE_FRICTION := 0.68
const REST_SPEED := 62.0
const FLIGHT_LIMIT := 7.0
const INK := Color("3e2723")
const PAPER := Color("f5e6d3")
const WOOD := Color("8b5a2b")
const BRASS := Color("c59b57")

var mission_title := ""
var sling_caption_color := INK
var notice := ""
var throws_left := 0
var pieces := {}
var finished := false
var locked := false

var _dragging := false
var _paused := false
var _intro := true
var _aim := ANCHOR
var _flying := false
var _settling := false
var _ball := ANCHOR
var _velocity := Vector2.ZERO
var _flight_time := 0.0
var _hit_any_piece := false
var _camera: Camera2D
var _camera_pan: Tween
var _distance_layer: Node2D
var _controls: Control
var _pause_menu: Control
var _notice_label: Label
var _status_label: Label
var _result: C1958MissionResult
var _layer: CanvasLayer
var _body_font: Font
var _title_font: Font


func _ready() -> void:
	_body_font = C1958Fonts.body()
	_title_font = C1958Fonts.calligraphy()
	_configure()
	_build_controls()
	_distance_layer = Node2D.new()
	_distance_layer.z_index = -3
	add_child(_distance_layer)
	_distance_layer.draw.connect(_draw_distance.bind(_distance_layer))
	var landscape := Node2D.new()
	landscape.z_index = -2
	add_child(landscape)
	landscape.draw.connect(_draw_landscape.bind(landscape))
	_camera = Camera2D.new()
	_camera.name = "Camera"
	_camera.position = OVERVIEW
	_camera.zoom = OVERVIEW_ZOOM
	add_child(_camera)
	_camera.make_current()
	_camera_pan = create_tween()
	_camera_pan.tween_interval(INTRO_HOLD)
	_pan_to_sling(INTRO_PAN_TIME)


func _configure() -> void:
	pass


func _rule_tick(_delta: float) -> void:
	pass


func _status() -> String:
	return "投掷机会  %d" % throws_left


func _hit_piece(_key: String) -> void:
	pass


func _has_pending_action() -> bool:
	return false


func _draw_backdrop_details(_landscape: CanvasItem) -> void:
	pass


func _draw_details() -> void:
	pass


func _draw_piece_details(_key: String, _rect: Rect2) -> void:
	pass


func _animate_effects(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if _paused:
		return
	if not finished:
		_animate_effects(delta)
	if _flying:
		var desired := clampf(_ball.x + _velocity.x * 0.08, SLING_VIEW.x, FIELD_SIZE.x - SLING_VIEW.x)
		_camera.position.x = lerpf(_camera.position.x, desired, 1.0 - exp(-FOLLOW_SPEED * delta))
	_distance_layer.position.x = (_camera.position.x - SLING_VIEW.x) * BACKDROP_PARALLAX


func _pan_to_sling(seconds: float) -> void:
	_camera_pan.tween_property(_camera, "position", SLING_VIEW, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_pan.parallel().tween_property(_camera, "zoom", Vector2.ONE, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_pan.tween_callback(_sling_ready)


func _sling_ready() -> void:
	_intro = false
	_camera_pan = null
	_aim = ANCHOR
	queue_redraw()


func _build_controls() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_controls = HudScene.instantiate()
	_layer.add_child(_controls)
	_pause_menu = _controls.get_node("%PauseMenu")
	_notice_label = _controls.get_node("%Notice")
	_status_label = _controls.get_node("%Status")
	_controls.get_node("%MissionTitle").text = mission_title
	_controls.get_node("%PauseButton").pressed.connect(_toggle_pause)
	_controls.get_node("%ResumeButton").pressed.connect(_toggle_pause)
	_controls.get_node("%RestartButton").pressed.connect(func() -> void: Game.restart_mission(self))
	_controls.get_node("%QuitButton").pressed.connect(func() -> void: Game.leave_mission(self))
	_sync_instruments()
	_result = ResultScene.instantiate()
	_layer.add_child(_result)
	_result.hide()
	_result.retry_requested.connect(func() -> void: Game.restart_mission(self))
	_result.desk_requested.connect(func() -> void: Game.leave_mission(self))


func _toggle_pause() -> void:
	if finished or locked:
		return
	_paused = not _paused
	_dragging = false
	_pause_menu.visible = _paused
	if _camera_pan != null:
		if _paused:
			_camera_pan.pause()
		else:
			_camera_pan.play()
	if _paused:
		_controls.get_node("%ResumeButton").grab_focus()
	else:
		_controls.get_node("%PauseButton").release_focus()
	queue_redraw()


func add_piece(key: String, bounds: Rect2, kind: String, caption: String = "") -> void:
	pieces[key] = {"bounds": bounds, "kind": kind, "caption": caption}


func piece_rect(key: String) -> Rect2:
	return pieces[key].bounds


class BallImpact:
	var time := INF
	var normal := Vector2.ZERO
	var piece := ""


func _trace_impact(start: Vector2, motion: Vector2) -> BallImpact:
	var impact := BallImpact.new()
	if motion.y > 0.0 and start.y <= GROUND_CONTACT and start.y + motion.y >= GROUND_CONTACT:
		impact.time = (GROUND_CONTACT - start.y) / motion.y
		impact.normal = Vector2.UP
	for key: String in pieces:
		var contact := _trace_rect(start, motion, piece_rect(key).grow(RADIUS))
		if contact.z < impact.time:
			impact.time = contact.z
			impact.normal = Vector2(contact.x, contact.y)
			impact.piece = key
	return impact


func _trace_rect(start: Vector2, motion: Vector2, bounds: Rect2) -> Vector3:
	var enter := -INF
	var leave := 1.0
	var normal := Vector2.ZERO
	for axis in 2:
		if is_zero_approx(motion[axis]):
			if start[axis] < bounds.position[axis] or start[axis] > bounds.end[axis]:
				return Vector3(0.0, 0.0, INF)
			continue
		var a := (bounds.position[axis] - start[axis]) / motion[axis]
		var b := (bounds.end[axis] - start[axis]) / motion[axis]
		var near := minf(a, b)
		if near > enter:
			enter = near
			normal = Vector2.ZERO
			normal[axis] = -signf(motion[axis])
		leave = minf(leave, maxf(a, b))
	if enter < 0.0 or enter > leave:
		return Vector3(0.0, 0.0, INF)
	return Vector3(normal.x, normal.y, enter)


func throw(pull: Vector2) -> bool:
	if finished or locked or _paused or _flying or _settling or _camera_pan != null or throws_left <= 0:
		return false
	if pull.x <= 0.0 or pull.length() < 12.0:
		return false
	throws_left -= 1
	_ball = ANCHOR
	_velocity = _launch_velocity(pull)
	_flight_time = 0.0
	_hit_any_piece = false
	_flying = true
	Sfx.play("launch")
	return true


func _launch_velocity(pull: Vector2) -> Vector2:
	return pull.limit_length(MAX_PULL) * (MAX_SPEED / MAX_PULL)


func _physics_process(delta: float) -> void:
	if finished or locked or _paused or _intro:
		return
	_rule_tick(delta)
	if finished or locked:
		return
	if _flying:
		_advance_ball(delta)
		queue_redraw()
	if _settling and not _has_pending_action():
		_settling = false
		if throws_left <= 0:
			finish(false, empty_title())
		else:
			_camera_pan = create_tween()
			_pan_to_sling(RETURN_TIME)
	_sync_instruments()


func _advance_ball(delta: float) -> void:
	_flight_time += delta
	_velocity.y += GRAVITY * delta
	var motion := _velocity * delta
	var impact := _trace_impact(_ball, motion)
	var at_rest := false
	if impact.time < INF:
		_ball += motion * impact.time + impact.normal * 0.2
		var normal_speed := _velocity.dot(impact.normal)
		var hit_ground := impact.piece.is_empty()
		var restitution := GROUND_RESTITUTION if hit_ground else PIECE_RESTITUTION
		_velocity = _velocity.slide(impact.normal) * BOUNCE_FRICTION - impact.normal * normal_speed * restitution
		if absf(normal_speed) >= REST_SPEED:
			Sfx.hit(absf(normal_speed))
		if not hit_ground:
			_hit_any_piece = true
			_hit_piece(impact.piece)
		at_rest = absf(_velocity.y) < REST_SPEED if hit_ground else _velocity.length() < REST_SPEED
	else:
		_ball += motion
	if finished or locked:
		return
	if at_rest or _outside(_ball) or _flight_time >= FLIGHT_LIMIT:
		_flying = false
		_settling = true
		if not _hit_any_piece:
			notice = "此发落空"


func _outside(point: Vector2) -> bool:
	return point.x < -RADIUS or point.x > FIELD_SIZE.x + RADIUS


func empty_title() -> String:
	return "机会用尽"


func finish(won: bool, failure_title: String = "") -> void:
	if finished:
		return
	finished = true
	_flying = false
	_settling = false
	_dragging = false
	if _camera_pan != null:
		_camera_pan.kill()
		_camera_pan = null
	_controls.hide()
	var outcome := Game.finish_mission(self, won)
	outcome.merge({"won": won, "scored": false, "failure_title": failure_title}, true)
	Sfx.play("win" if won else "lose")
	_result.show_result(outcome)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not locked and not event.is_echo():
		Game.restart_mission(self)
		get_viewport().set_input_as_handled()
		return
	if not event.is_echo() and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if _paused or finished or locked or _flying or _settling or _camera_pan != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer(event.position, event.pressed)
	elif event is InputEventScreenTouch and event.index == 0:
		_pointer(event.position, event.pressed)
	elif _dragging and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		_aim_at(event.position)


func _pointer(screen_point: Vector2, pressed: bool) -> void:
	if pressed:
		var point := get_global_transform_with_canvas().affine_inverse() * screen_point
		if point.distance_to(ANCHOR) <= 76.0:
			_dragging = true
			_aim_at(screen_point)
	elif _dragging:
		_aim_at(screen_point)
		_dragging = false
		throw(ANCHOR - _aim)


func _aim_at(screen_point: Vector2) -> void:
	var point := get_global_transform_with_canvas().affine_inverse() * screen_point
	_aim = ANCHOR + (point - ANCHOR).limit_length(MAX_PULL)
	queue_redraw()


func _draw_distance(landscape: CanvasItem) -> void:
	StageArt.draw_distance(landscape, FIELD_SIZE)


func _draw_landscape(landscape: CanvasItem) -> void:
	_draw_backdrop_details(landscape)
	StageArt.draw_ground(landscape, FIELD_SIZE, GROUND)


func _draw() -> void:
	_draw_details()
	for key: String in pieces:
		var bounds := piece_rect(key)
		draw_piece(bounds, pieces[key].kind)
		_draw_piece_details(key, bounds)
		var caption: String = pieces[key].caption
		if not caption.is_empty():
			_label(caption, bounds.get_center() - Vector2(0, bounds.size.y * 0.5 + 9), 17)
	_draw_sling()


func draw_piece(bounds: Rect2, kind: String) -> void:
	if kind != "ration":
		draw_rect(Rect2(bounds.position + Vector2(4, 6), bounds.size), Color(INK, 0.22))
	match kind:
		"stone":
			StageArt.draw_stone(self, bounds)
		"steel", "relay":
			StageArt.draw_steel(self, bounds)
		"ration":
			StageArt.draw_sack(self, bounds)
		"target":
			StageArt.draw_crate(self, bounds)
		_:
			StageArt.draw_wood(self, bounds)

	var center := bounds.get_center()
	if kind == "paper":
		var page := bounds.grow(-8.0)
		draw_rect(Rect2(page.position + Vector2(2, 3), page.size), Color("5b3a1c"))
		StageArt.draw_paper(self, page)
		draw_rect(page.grow(-3.0), Color("a98c64"), false, 1.0)
		for i in 3:
			var y := page.position.y + 12.0 + i * 9.0
			draw_line(Vector2(page.position.x + 8.0, y), Vector2(page.end.x - 8.0 - i * 6.0, y), Color("88785e"), 1.0)
	elif kind == "target" or kind == "relay":
		StageArt.draw_target(self, center, minf(bounds.size.x, bounds.size.y) * 0.31)
	elif kind == "source":
		var plate := bounds.grow(-7.0)
		draw_rect(plate, Color("8d2f26"))
		draw_rect(plate, BRASS, false, 1.5)
		StageArt.draw_emblem(self, center, 15.0)


func _label(text: String, baseline: Vector2, size: int, color: Color = INK) -> void:
	var width := _body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(_body_font, baseline - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _sync_instruments() -> void:
	_status_label.text = _status()
	_notice_label.text = notice


func _draw_sling() -> void:
	StageArt.draw_sling_frame(self, ANCHOR, GROUND)
	if _flying:
		StageArt.draw_emblem(self, _ball, RADIUS + 2.0)
	elif not finished and not locked and not _settling and _camera_pan == null:
		var pouch := _aim if _dragging else ANCHOR
		StageArt.draw_sling_bands(self, ANCHOR, pouch)
		StageArt.draw_emblem(self, pouch, RADIUS + 2.0)
		if _dragging:
			_draw_trajectory(ANCHOR - pouch)
		else:
			_label("拉动弹弓，松手投掷", Vector2(ANCHOR.x, 661), 18, sling_caption_color)


func _draw_trajectory(pull: Vector2) -> void:
	if pull.x <= 0.0 or pull.length() < 12.0:
		return
	var pos := ANCHOR
	var velocity := _launch_velocity(pull)
	var step := 1.0 / float(Engine.physics_ticks_per_second)
	var points := PackedVector2Array()
	var hit := Vector2.INF
	for i in 600:
		velocity.y += GRAVITY * step
		var motion := velocity * step
		var impact := _trace_impact(pos, motion)
		if impact.time < INF:
			if not impact.piece.is_empty():
				hit = pos + motion * impact.time
			break
		pos += motion
		if _outside(pos):
			break
		if i % 7 == 0:
			points.append(pos)
	StageArt.draw_trajectory(self, points, hit)
	var power := pull.length() / MAX_PULL
	var from := -PI * 0.85
	draw_arc(ANCHOR, 78.0, from, from + PI * 0.7, 32, Color(INK, 0.35), 6.0)
	var color := Color("8d2f26") if power > 0.85 else Color("8b4513")
	draw_arc(ANCHOR, 78.0, from, from + PI * 0.7 * power, 32, color, 7.0)
	var amount := "%d%%  %d°" % [roundi(power * 100.0), roundi(-rad_to_deg(pull.angle()))]
	var width := _title_font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var baseline := Vector2(ANCHOR.x - width * 0.5, 661)
	draw_string_outline(_title_font, baseline, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 4, PAPER)
	draw_string(_title_font, baseline, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
