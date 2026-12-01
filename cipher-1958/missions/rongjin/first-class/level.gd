extends Control

const Room = preload("./classroom.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const WINDOW_LATCH := Room.WINDOW_LATCH
const CLOCK_KEY := Room.CLOCK_KEY
const RULER_NAIL := Room.RULER_NAIL
const BELL_HANDLE := Room.BELL_HANDLE
const INK_BOTTLE := Room.INK_BOTTLE

const AMMO := 5
const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := Room.SHOT_TIMEOUT
const RESULT_DELAY := 1.4
const BELL_DELAY := 2.7
const GRAB_RADIUS := 46.0

enum ShotState { READY, AIMING, ACTIVE, ENDING, FINISHED }

var _state := ShotState.READY
var _remaining := AMMO
var _pointer := -1
var _pull := POUCH
var _velocity := Vector2.ZERO
var _projectile: RigidBody2D
var _aim := PackedVector2Array()
var _trail := PackedVector2Array()
var _previous := PackedVector2Array()
var _guide_dirty := false
var _flight_time := 0.0
var _rest_time := 0.0
var _result_timer := 0.0
var _won_pending := false
var _pending_failure := ""
var _struck := false
var _next_trail_dot := 0.0
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _last_warn := false
var _toast_tween: Tween

@onready var _room: Room = $Classroom
@onready var _stock: Label = %Stock
@onready var _status: Label = %Status
@onready var _toast: Label = %Toast
@onready var _result: C1958MissionResult = $Result


func _ready() -> void:
	%Restart.pressed.connect(_restart)
	%Desk.pressed.connect(_leave)
	_result.retry_requested.connect(_restart)
	_result.desk_requested.connect(_leave)
	resized.connect(_fit_scene)
	get_window().focus_exited.connect(_cancel_aim)
	_fit_scene()
	_show_stock()
	_update_status()
	_show_toast("先开窗，再对钟；尺挂好，最后打铃", 3.2)


func _fit_scene() -> void:
	_scene_scale = minf(size.x / SIZE.x, size.y / SIZE.y)
	_scene_offset = (size - SIZE * _scene_scale) * 0.5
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
		if _state != ShotState.READY or point.distance_to(POUCH) > GRAB_RADIUS:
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
	_pull = POUCH + (point - POUCH).limit_length(MAX_DRAG)
	_pull.y = minf(_pull.y, PULL_FLOOR)
	_velocity = (POUCH - _pull) * (MAX_SPEED / MAX_DRAG)
	_guide_dirty = true
	queue_redraw()


func _release() -> void:
	if _pull.distance_to(POUCH) < MIN_DRAG:
		_cancel_aim()
		return
	_projectile = _room.launch(_pull, _velocity)
	_projectile.body_entered.connect(_on_projectile_contact)
	_state = ShotState.ACTIVE
	_flight_time = 0.0
	_rest_time = 0.0
	_next_trail_dot = 0.0
	_struck = false
	_aim.clear()
	_trail.clear()
	_remaining -= 1
	_show_stock()
	_update_status()
	Sfx.play("launch")


func _on_projectile_contact(body: Node) -> void:
	if _struck or not is_instance_valid(_projectile) or _state == ShotState.FINISHED:
		return
	var hit := _room.strike(body)
	if hit.is_empty():
		if _projectile.linear_velocity.length() > 90.0:
			Sfx.play("impact", 0.55)
		return
	_struck = true
	var target := str(hit.get("target", ""))
	if hit.has("locked"):
		Sfx.play("click")
		_show_toast(str(hit.get("message", "铃绳还锁着")), 2.4)
		_update_status()
		return
	if hit.has("failure"):
		var failure := str(hit.get("failure", "墨水瓶打翻了"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_glass")
		_show_toast(failure, 2.8)
		_update_status()
		return
	match target:
		"window":
			Sfx.play("paper")
			_show_toast("高窗开了，晨风灌进来", 2.4)
		"clock":
			Sfx.play("click")
			_show_toast("挂钟上了弦，秒针走起来了", 2.4)
		"ruler":
			Sfx.play("break_wood")
			_show_toast("黑板尺落到槽里了", 2.4)
		"bell":
			Sfx.play("target")
			_show_toast("铃响了 · 二十一个孩子走进来", 2.6)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = BELL_DELAY
	_update_status()


func _physics_process(delta: float) -> void:
	queue_redraw()
	_room.advance(delta)

	if _state == ShotState.FINISHED:
		return
	if _state == ShotState.ENDING:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_finish(_won_pending, _pending_failure)
		return

	if _state == ShotState.ACTIVE:
		_flight_time += delta
		_sample_projectile()
	if _state == ShotState.AIMING and _guide_dirty:
		_guide_dirty = false
		_aim.clear()
		if _pull.distance_to(POUCH) >= MIN_DRAG:
			_aim = _room.predict(_pull, _velocity, delta)
	if _state != ShotState.ACTIVE:
		_update_status()
		return
	var projectile_still := not is_instance_valid(_projectile) or _projectile.linear_velocity.length() < REST_SPEED
	_rest_time = _rest_time + delta if projectile_still else 0.0
	if _rest_time >= SETTLE_TIME or _flight_time >= SHOT_TIMEOUT:
		_end_shot()
	_update_status()


func _sample_projectile() -> void:
	if not is_instance_valid(_projectile):
		return
	var center := _projectile.position
	if center.x < -120.0 or center.x > SIZE.x + 120.0 or center.y > SIZE.y + 100.0:
		_clear_projectile()
	elif _flight_time >= _next_trail_dot:
		if _trail.is_empty() or center.distance_squared_to(_trail[-1]) > 16.0:
			_trail.append(center)
		_next_trail_dot = _flight_time + 0.04


func _end_shot() -> void:
	_clear_projectile()
	_previous = _trail.duplicate()
	if _remaining == 0:
		_pending_failure = "粉笔头用完了，铃还没响"
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("lose")
	else:
		_state = ShotState.READY
		queue_redraw()


func _clear_projectile() -> void:
	if is_instance_valid(_projectile):
		_projectile.queue_free()
	_projectile = null


func _finish(won: bool, failure_title: String) -> void:
	if _state == ShotState.FINISHED:
		return
	_state = ShotState.FINISHED
	_clear_projectile()
	var outcome := Game.finish_mission(self, won, {})
	if outcome.is_empty():
		return
	outcome.merge({
		"won": won,
		"scored": false,
		"failure_title": failure_title,
	}, true)
	var left := _room.targets_left()
	if left > 0 and not won:
		outcome["targets_left"] = left
	Sfx.play("win" if won else "lose")
	_toast.hide()
	if won:
		_status.text = "第一课开始了"
	elif _room.ink_spilled:
		_status.text = "墨水瓶打翻 · 备课笔记湿了"
	else:
		_status.text = "粉笔头用尽 · 铃还没响"
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "粉笔头  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先开窗，再对钟"
	if _state == ShotState.FINISHED:
		return
	if _room.bell_rung:
		text = "铃响了 · 第一课开始"
	elif _room.ink_spilled:
		text = "墨水瓶打翻 · 备课笔记湿了"
	elif not _room.window_open:
		text = "窗还关着 · 开高窗"
	elif not _room.clock_set:
		text = "窗已开 · 对挂钟"
	elif not _room.ruler_set:
		text = "窗钟齐了 · 摘黑板尺"
	else:
		text = "三样齐了 · 打铃"
	if _status.text != text:
		_status.text = text
	var warn := _room.ink_spilled
	if warn != _last_warn:
		_last_warn = warn
		_status.add_theme_color_override("font_color", Color("ffb48e") if warn else Color("efdab4"))


func _show_toast(text: String, duration := 2.2) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = text
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _restart() -> void:
	Game.restart_mission(self)


func _leave() -> void:
	Game.leave_mission(self)


# ============================================================ 绘制

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("120d09"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_back_wall()
	_draw_floor()
	_draw_bulletin()
	_draw_window()
	_draw_blackboard()
	_draw_clock()
	_draw_ruler()
	_draw_door()
	_draw_teacher_desk()
	_draw_student_desks()
	_draw_targets()
	_draw_compass()
	_draw_effects()

	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.6, Color(0.31, 0.25, 0.18, 0.30), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 4.2, Color(0.20, 0.15, 0.10, 0.42), true, -1.0, true)
			draw_circle(point, 2.8, Color("fff0c6"), true, -1.0, true)
		if not _aim.is_empty():
			var last: Vector2 = _aim[_aim.size() - 1]
			draw_arc(last, 9.0, 0.0, TAU, 20, Color(0.20, 0.15, 0.10, 0.40), 3.4, true)
			draw_arc(last, 9.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.52, 0.95), 1.8, true)

	if _state == ShotState.ACTIVE or _state == ShotState.ENDING:
		for point in _trail:
			draw_circle(point, 1.9, Color(0.94, 0.90, 0.80, 0.28))
		if is_instance_valid(_projectile):
			_draw_chalk(_projectile.position, _projectile.rotation)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.055, 0.040, 0.028, 0.92))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.66, 0.49, 0.28, 0.55), 1.5)


func _draw_back_wall() -> void:
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 470.0), Color("d8c5a2"))
	for x in range(0, 1281, 160):
		draw_line(Vector2(float(x), 0.0), Vector2(float(x), 470.0), Color(0.55, 0.45, 0.32, 0.10), 1.0)
	for y in [184.0, 288.0, 392.0]:
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.55, 0.45, 0.32, 0.06), 1.0)
	# 墙裙与压条
	draw_rect(Rect2(0.0, 470.0, SIZE.x, 150.0), Color("6f7a62"))
	draw_rect(Rect2(0.0, 466.0, SIZE.x, 8.0), Color("4e583f"))
	draw_line(Vector2(0.0, 470.0), Vector2(SIZE.x, 470.0), Color("9aa38a"), 1.5)
	for x in range(0, 1281, 96):
		draw_line(Vector2(float(x), 474.0), Vector2(float(x), 620.0), Color(0.12, 0.16, 0.10, 0.18), 1.0)

	# 黑板上的红布横幅
	var banner := PackedVector2Array([
		Vector2(486.0, 76.0), Vector2(954.0, 76.0), Vector2(958.0, 104.0),
		Vector2(946.0, 112.0), Vector2(494.0, 110.0), Vector2(482.0, 102.0),
	])
	draw_colored_polygon(banner, Color("9c3226"))
	draw_polyline(PackedVector2Array([
		Vector2(486.0, 76.0), Vector2(954.0, 76.0), Vector2(958.0, 104.0),
		Vector2(946.0, 112.0), Vector2(494.0, 110.0), Vector2(482.0, 102.0), Vector2(486.0, 76.0),
	]), Color("6e2119"), 2.0, true)
	_text(Vector2(604.0, 100.0), "好好学习  天天向上", 22, Color("f2e2c4"))
	for x in [488.0, 952.0]:
		draw_line(Vector2(x, 76.0), Vector2(x + (-4.0 if x < 700.0 else 4.0), 64.0), Color("8a2a20"), 2.0)
		draw_circle(Vector2(x + (-4.0 if x < 700.0 else 4.0), 64.0), 3.0, Color("c9a55f"))


func _draw_floor() -> void:
	draw_rect(Rect2(0.0, 620.0, SIZE.x, 100.0), Color("8a5b3a"))
	for y in [648.0, 678.0, 708.0]:
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.24, 0.14, 0.08, 0.42), 1.4)
	for x in range(-40, 1320, 110):
		draw_line(Vector2(float(x), 620.0), Vector2(float(x) + 40.0, 720.0),
			Color(0.24, 0.14, 0.08, 0.24), 1.0)
	draw_rect(Rect2(0.0, 612.0, SIZE.x, 8.0), Color("5a3a24"))
	if _room.window_swing > 0.05:
		var light := 0.05 + 0.05 * _room.window_swing
		draw_colored_polygon(PackedVector2Array([
			Vector2(190.0, 620.0), Vector2(520.0, 620.0),
			Vector2(720.0, 720.0), Vector2(280.0, 720.0),
		]), Color(1.0, 0.86, 0.58, light))


func _draw_bulletin() -> void:
	var frame := Rect2(300.0, 196.0, 142.0, 158.0)
	draw_rect(Rect2(frame.position + Vector2(4.0, 5.0), frame.size), Color(0.25, 0.16, 0.10, 0.18))
	draw_rect(frame, Color("4e3624"))
	draw_rect(frame.grow(-5.0), Color("8a6a42"))
	for i in 8:
		draw_line(Vector2(frame.position.x + 6.0, frame.position.y + 8.0 + float(i) * 18.0),
			Vector2(frame.end.x - 6.0, frame.position.y + 10.0 + float(i) * 18.0),
			Color(0.40, 0.28, 0.18, 0.18), 1.0)
	var papers := [
		Rect2(310.0, 214.0, 46.0, 58.0),
		Rect2(364.0, 206.0, 66.0, 44.0),
		Rect2(318.0, 282.0, 62.0, 56.0),
		Rect2(388.0, 262.0, 42.0, 70.0),
	]
	for i in papers.size():
		var paper: Rect2 = papers[i]
		draw_rect(Rect2(paper.position + Vector2(2.0, 3.0), paper.size), Color(0.18, 0.12, 0.08, 0.18))
		draw_rect(paper, Color("ece0c4"))
		for line in 3:
			draw_line(paper.position + Vector2(5.0, 8.0 + float(line) * 7.0),
				paper.position + Vector2(paper.size.x - 6.0, 8.0 + float(line) * 7.0),
				Color(0.32, 0.26, 0.18, 0.32), 0.8)
		draw_circle(paper.position + Vector2(paper.size.x * 0.5, 3.0), 2.2, Color("a83828"))
	_text(Vector2(318.0, 190.0), "学习园地", 11, Color("6b4a2e"))


func _draw_window() -> void:
	var open := _room.window_swing
	var outer := Rect2(58.0, 92.0, 194.0, 248.0)
	draw_rect(outer.grow(8.0), Color(0.18, 0.12, 0.07, 0.22))
	draw_rect(outer, Color("5a3e28"))
	draw_rect(outer.grow(-8.0), Color("0e1822"))

	# 窗外：清晨的天、远处的屋顶和树
	for i in 8:
		var t := float(i) / 7.0
		draw_rect(Rect2(66.0, 100.0 + t * 232.0, 178.0, 232.0 / 7.0 + 1.0),
			Color("a9c8d4").lerp(Color("ead8b8"), t))
	draw_colored_polygon(PackedVector2Array([
		Vector2(66.0, 250.0), Vector2(244.0, 250.0), Vector2(244.0, 286.0), Vector2(66.0, 286.0),
	]), Color("8a9a8a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(88.0, 250.0), Vector2(116.0, 228.0), Vector2(144.0, 250.0),
	]), Color("5e5a48"))
	draw_rect(Rect2(96.0, 250.0, 40.0, 30.0), Color("6e6650"))
	draw_rect(Rect2(106.0, 258.0, 8.0, 8.0), Color("c9c0a0"))
	draw_circle(Vector2(205.0, 238.0), 18.0, Color("6e7d5e"))
	draw_rect(Rect2(203.0, 252.0, 4.0, 26.0), Color("5a4830"))
	draw_circle(Vector2(190.0, 246.0), 12.0, Color("7a8a66"))
	draw_circle(Vector2(220.0, 246.0), 13.0, Color("65745a"))

	# 上下两扇窗；开窗时下扇向上滑。玻璃只叠一层薄光，不能盖住窗外。
	var lower_top := 210.0 - open * 86.0
	draw_rect(Rect2(66.0, 100.0, 178.0, 110.0), Color(0.62, 0.78, 0.80, 0.07))
	if open > 0.02:
		draw_rect(Rect2(66.0, lower_top + 110.0, 178.0, 232.0 - (lower_top + 110.0) + 6.0),
			Color(0.98, 0.90, 0.70, 0.26))
	draw_rect(Rect2(66.0, lower_top, 178.0, 118.0), Color(0.62, 0.78, 0.80, 0.07))
	draw_line(Vector2(76.0, lower_top + 12.0), Vector2(130.0, lower_top + 74.0),
		Color(1.0, 1.0, 0.94, 0.12), 2.0)
	draw_line(Vector2(82.0, lower_top + 10.0), Vector2(112.0, lower_top + 54.0),
		Color(1.0, 1.0, 0.94, 0.08), 1.0)

	# 窗框与窗棂
	draw_rect(Rect2(66.0, 100.0, 6.0, 232.0), Color("6b4a2e"))
	draw_rect(Rect2(238.0, 100.0, 6.0, 232.0), Color("6b4a2e"))
	draw_rect(Rect2(66.0, 100.0, 178.0, 6.0), Color("6b4a2e"))
	draw_rect(Rect2(66.0, 326.0, 178.0, 6.0), Color("6b4a2e"))
	draw_rect(Rect2(152.0, 100.0, 5.0, 110.0), Color("4e3624"))
	draw_rect(Rect2(152.0, lower_top + 4.0, 5.0, 110.0), Color("4e3624"))
	draw_rect(Rect2(66.0, 206.0, 178.0, 5.0), Color("4e3624"))
	draw_rect(Rect2(70.0, lower_top + 112.0, 170.0, 5.0), Color("4e3624"))
	draw_rect(Rect2(52.0, 338.0, 206.0, 10.0), Color("6b452b"))
	draw_rect(Rect2(52.0, 338.0, 206.0, 3.0), Color("a07a4e"))

	# 窗帘
	var flutter := sin(_room.elapsed * 2.6) * (2.0 + 5.0 * open)
	draw_colored_polygon(PackedVector2Array([
		Vector2(48.0, 92.0), Vector2(70.0, 98.0), Vector2(66.0, 246.0),
		Vector2(58.0 + flutter, 348.0), Vector2(42.0, 352.0), Vector2(38.0, 230.0),
	]), Color("5c6f78"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(238.0, 92.0), Vector2(218.0, 98.0), Vector2(222.0, 246.0),
		Vector2(230.0 - flutter, 348.0), Vector2(246.0, 352.0), Vector2(252.0, 230.0),
	]), Color("5c6f78"))
	draw_line(Vector2(52.0, 108.0), Vector2(48.0, 344.0), Color(0.18, 0.24, 0.26, 0.45), 1.2)
	draw_line(Vector2(230.0, 108.0), Vector2(236.0, 344.0), Color(0.18, 0.24, 0.26, 0.45), 1.2)
	draw_rect(Rect2(38.0, 90.0, 214.0, 7.0), Color("4e3624"))

	# 窗销：随下扇一起抬起
	var latch_y := 320.0 - open * 86.0
	draw_rect(Rect2(147.0, latch_y - 4.0, 18.0, 8.0), Color("2e2a22"))
	draw_rect(Rect2(151.0, latch_y - 3.0, 10.0, 5.0), Color("c9a55f"))
	draw_circle(Vector2(156.0, latch_y), 2.2, Color("6b4a2e"))

	if open > 0.02:
		draw_colored_polygon(PackedVector2Array([
			Vector2(66.0, 338.0), Vector2(244.0, 338.0),
			Vector2(560.0, 720.0), Vector2(260.0, 720.0),
		]), Color(1.0, 0.86, 0.58, 0.045 + 0.045 * open))
		for i in 7:
			var t := fmod(_room.elapsed * 0.20 + float(i) * 0.137, 1.0)
			var p := Vector2(120.0 + float(i) * 17.0 + sin(t * 8.0 + float(i)) * 12.0,
				340.0 + t * 260.0)
			draw_circle(p, 1.2 + 0.8 * (1.0 - t), Color(1.0, 0.93, 0.72, 0.30 * (1.0 - t)))


func _draw_blackboard() -> void:
	var frame := Rect2(462.0, 142.0, 536.0, 298.0)
	draw_rect(Rect2(frame.position + Vector2(6.0, 8.0), frame.size), Color(0.18, 0.12, 0.07, 0.24))
	draw_rect(frame, Color("5a3e28"))
	draw_rect(frame.grow(-10.0), Color("2e4a3b"))
	draw_rect(frame.grow(-10.0), Color(0.30, 0.42, 0.34, 0.18))
	draw_rect(Rect2(474.0, 428.0, 512.0, 8.0), Color("4e3624"))
	draw_rect(Rect2(474.0, 428.0, 512.0, 3.0), Color("8a633c"))

	# 黑板上的粉笔字
	_text(Vector2(500.0, 206.0), "少年班", 24, Color(0.94, 0.91, 0.80, 0.78))
	_text(Vector2(500.0, 286.0), "第一课", 62, Color(0.95, 0.92, 0.82, 0.90))
	_text(Vector2(512.0, 340.0), "1978 年 3 月 8 日", 18, Color(0.92, 0.88, 0.76, 0.76))
	draw_line(Vector2(500.0, 300.0), Vector2(700.0, 300.0), Color(0.92, 0.88, 0.76, 0.45), 2.0)
	draw_arc(Vector2(852.0, 218.0), 26.0, 0.0, TAU, 36, Color(0.90, 0.87, 0.74, 0.34), 1.5, true)
	draw_circle(Vector2(852.0, 218.0), 5.0, Color(0.90, 0.87, 0.74, 0.34))
	draw_line(Vector2(852.0, 218.0), Vector2(852.0, 192.0), Color(0.90, 0.87, 0.74, 0.30), 1.2)
	draw_line(Vector2(852.0, 218.0), Vector2(878.0, 234.0), Color(0.90, 0.87, 0.74, 0.30), 1.2)
	_text(Vector2(828.0, 276.0), "第一课", 13, Color(0.90, 0.87, 0.74, 0.36))
	for i in 5:
		draw_line(Vector2(792.0 + float(i) * 13.0, 404.0), Vector2(810.0 + float(i) * 9.0, 404.0),
			Color(0.90, 0.87, 0.74, 0.15 + float(i) * 0.03), 1.0)

	# 黑板槽里的板擦与粉笔
	draw_rect(Rect2(892.0, 414.0, 54.0, 14.0), Color("3a2a1c"))
	draw_rect(Rect2(896.0, 409.0, 46.0, 8.0), Color("5e4a34"))
	draw_rect(Rect2(900.0, 411.0, 38.0, 4.0), Color("8a6a42"))
	draw_rect(Rect2(486.0, 418.0, 22.0, 6.0), Color("e8dfc8"))
	draw_rect(Rect2(514.0, 419.0, 14.0, 5.0), Color("d8cdb4"))


func _draw_clock() -> void:
	var center := Vector2(1050.0, 180.0)
	draw_circle(center + Vector2(4.0, 6.0), 46.0, Color(0.18, 0.12, 0.07, 0.24))
	draw_circle(center, 44.0, Color("4e3624"))
	draw_circle(center, 38.0, Color("8a633c"))
	draw_circle(center, 35.0, Color("efe5cd"))
	draw_circle(center, 33.0, Color("f4ecd8"))
	for i in 12:
		var angle := -PI / 2.0 + float(i) * TAU / 12.0
		draw_line(center + Vector2.from_angle(angle) * 26.0, center + Vector2.from_angle(angle) * 31.0,
			Color("5a4630"), 1.6)
	var minute_total := 40.0 + (_room.clock_time / 60.0 if _room.clock_set else 0.0)
	var hour_angle := -PI / 2.0 + (7.0 + minute_total / 60.0) / 12.0 * TAU
	var minute_angle := -PI / 2.0 + fmod(minute_total, 60.0) / 60.0 * TAU
	var second_angle := -PI / 2.0 + (fmod(_room.clock_time, 60.0) / 60.0 * TAU if _room.clock_set else 0.0)
	draw_line(center, center + Vector2.from_angle(hour_angle) * 17.0, Color("3a2a1a"), 3.4)
	draw_line(center, center + Vector2.from_angle(hour_angle) * 17.0, Color("5a4228"), 1.4)
	draw_line(center, center + Vector2.from_angle(minute_angle) * 26.0, Color("3a2a1a"), 2.0)
	draw_line(center, center + Vector2.from_angle(second_angle) * 28.0, Color("a83828"), 1.0)
	draw_circle(center, 2.8, Color("8a3225"))

	# 钟面下的上弦钥匙
	var key_y := 228.0
	draw_rect(Rect2(1046.0, 214.0, 8.0, 16.0), Color("4e3a24"))
	draw_circle(Vector2(1050.0, key_y), 7.0, Color("c9a55f"))
	draw_circle(Vector2(1050.0, key_y), 4.0, Color("4e3a24"))
	draw_circle(Vector2(1050.0, key_y), 2.0, Color("f0d4a2"))
	if _room.clock_set:
		draw_circle(Vector2(1068.0, 214.0), 3.0, Color("9fe08a"))


func _draw_ruler() -> void:
	var nail := RULER_NAIL
	draw_circle(nail + Vector2(2.0, 3.0), 6.0, Color(0.18, 0.12, 0.07, 0.20))
	draw_circle(nail, 5.0, Color("2e2a22"))
	draw_circle(nail + Vector2(-1.0, -1.0), 2.0, Color("b8b49c"))

	var fall := _room.ruler_fall
	var top := Vector2(720.0, 126.0).lerp(Vector2(620.0, 430.0), fall)
	var direction := Vector2.from_angle(lerpf(PI / 2.0, 0.0, fall))
	var bottom := top + direction * 170.0
	var side := Vector2(-direction.y, direction.x)
	draw_line(top + side * 3.0, bottom + side * 3.0, Color(0.18, 0.12, 0.07, 0.20), 24.0, true)
	draw_line(top, bottom, Color("6b4a2e"), 22.0, true)
	draw_line(top, bottom, Color("b08a55"), 16.0, true)
	draw_line(top + side * 7.0, bottom + side * 7.0, Color("d0aa72"), 2.0, true)
	draw_line(top - side * 8.0, bottom - side * 8.0, Color("4e3624"), 2.0, true)
	for i in range(1, 11):
		var mark := top + direction * (float(i) * 15.0)
		var length := 7.0 if i % 5 == 0 else 4.0
		draw_line(mark - side * length, mark + side * length, Color(0.22, 0.14, 0.08, 0.55), 1.2)
	if fall < 0.02:
		draw_line(nail + Vector2(0.0, 5.0), top + side * 2.0, Color("7a5a3a"), 1.2)
		draw_circle(top + direction * 5.0, 3.0, Color("4e3624"))


func _draw_door() -> void:
	var frame := Rect2(1108.0, 248.0, 136.0, 372.0)
	draw_rect(Rect2(frame.position + Vector2(6.0, -4.0), frame.size), Color(0.18, 0.12, 0.07, 0.22))
	draw_rect(frame.grow(7.0), Color("4e3624"))
	draw_rect(frame, Color("6b4a2e"))
	draw_rect(frame.grow(-8.0), Color("d8c9a8"))

	var open := _room.door_open
	if open > 0.03:
		draw_rect(frame.grow(-8.0), Color("f0dfb6"))
		draw_rect(Rect2(1122.0, 264.0, 108.0, 344.0), Color("f7e8c2"))
		draw_rect(Rect2(1122.0, 264.0, 108.0, 40.0), Color("e8d3a2"))
		draw_circle(Vector2(1176.0, 470.0), 86.0, Color(1.0, 0.94, 0.72, 0.18))
		for i in 4:
			draw_line(Vector2(1130.0 + float(i) * 27.0, 270.0), Vector2(1128.0 + float(i) * 27.0, 606.0),
				Color(0.62, 0.52, 0.34, 0.12), 1.0)
		_draw_students(open)

	var panel_width := 120.0 * (1.0 - clampf(open / 0.95, 0.0, 1.0))
	if panel_width > 2.0:
		draw_rect(Rect2(1116.0, 256.0, panel_width, 356.0), Color("6b4a2e"))
		if panel_width > 10.0:
			draw_rect(Rect2(1122.0, 262.0, panel_width - 12.0, 344.0), Color("7d5836"))
		if panel_width > 52.0:
			draw_rect(Rect2(1128.0, 274.0, panel_width - 24.0, 84.0), Color("c9d2c8"))
			draw_rect(Rect2(1128.0, 274.0, panel_width - 24.0, 84.0), Color(0.92, 0.90, 0.78, 0.18))
		if panel_width > 62.0:
			draw_rect(Rect2(1136.0, 374.0, panel_width - 40.0, 32.0), Color("efe2c4"))
			_text(Vector2(1146.0, 396.0), "少年班", 15, Color("5a3e28"))
		draw_circle(Vector2(1116.0 + panel_width - 16.0, 480.0), 4.5, Color("c9a55f"))
		draw_circle(Vector2(1115.0 + panel_width - 16.0, 479.0), 1.8, Color("f0d4a2"))
	else:
		draw_colored_polygon(PackedVector2Array([
			Vector2(1232.0, 256.0), Vector2(1250.0, 268.0), Vector2(1250.0, 600.0), Vector2(1232.0, 610.0),
		]), Color("6b4a2e"))
	if open > 0.03:
		draw_colored_polygon(PackedVector2Array([
			Vector2(1108.0, 620.0), Vector2(1250.0, 620.0),
			Vector2(1250.0, 700.0), Vector2(1040.0, 700.0),
		]), Color(1.0, 0.90, 0.64, 0.07 * open))


func _draw_students(open: float) -> void:
	var reveal := clampf((open - 0.08) / 0.80, 0.0, 1.0)
	if reveal <= 0.01:
		return
	draw_circle(Vector2(1176.0, 470.0), 92.0, Color(1.0, 0.92, 0.70, 0.06 * reveal))
	draw_rect(Rect2(1122.0, 604.0, 108.0, 12.0), Color(0.30, 0.22, 0.13, 0.18 * reveal))
	var palettes := [
		Color("6b7f8a"), Color("8a5a4a"), Color("5e6b4e"),
		Color("7a6a8a"), Color("a8845a"), Color("5e5a6e"),
	]
	# 门里的人群只画头肩、压暗后退；前排三个亮色孩子走出门来
	var crowd := [
		{"head_y": 352.0, "head": 8.6, "width": 20.0, "xs": [1134.0, 1157.0, 1180.0, 1202.0]},
		{"head_y": 344.0, "head": 7.8, "width": 18.0, "xs": [1128.0, 1150.0, 1172.0, 1194.0, 1216.0]},
		{"head_y": 337.0, "head": 7.2, "width": 17.0, "xs": [1136.0, 1158.0, 1180.0, 1202.0, 1222.0]},
		{"head_y": 331.0, "head": 6.6, "width": 15.0, "xs": [1142.0, 1164.0, 1186.0, 1208.0]},
	]
	var seed := 0
	for row in crowd:
		var xs: Array = row["xs"]
		for x in xs:
			var tint: Color = palettes[seed % palettes.size()].darkened(0.45)
			tint.a = reveal * 0.72
			var head_y := float(row["head_y"])
			var head_r := float(row["head"])
			draw_line(Vector2(float(x), head_y + head_r * 0.8), Vector2(float(x), 606.0), tint,
				float(row["width"]), true)
			draw_circle(Vector2(float(x), head_y), head_r, Color(0.74, 0.58, 0.45, reveal * 0.85))
			draw_circle(Vector2(float(x), head_y - head_r * 0.28), head_r * 0.95,
				Color(0.22, 0.16, 0.12, reveal * 0.85))
			seed += 1
	_draw_student(1148.0, 614.0, 246.0, 27.0, 12.5, palettes[0], reveal * 0.94, true, true)
	_draw_student(1178.0, 614.0, 252.0, 26.0, 12.5, palettes[1], reveal * 0.94, false, false)
	_draw_student(1208.0, 614.0, 256.0, 27.0, 12.5, palettes[4], reveal * 0.94, true, true)


func _draw_student(x: float, foot: float, height: float, body_w: float, head_r: float,
		body_color: Color, alpha: float, scarf: bool, detail: bool) -> void:
	var skin := Color(0.88, 0.72, 0.56, alpha)
	var hair := Color(0.16, 0.12, 0.10, alpha)
	var head := Vector2(x, foot - height)
	var neck := head.y + head_r * 0.85
	var hip := foot - height * 0.34
	var shade := Color(body_color.r * 0.70, body_color.g * 0.70, body_color.b * 0.70, alpha)
	draw_line(Vector2(x, neck + 2.0), Vector2(x, hip + 3.0),
		Color(body_color.r, body_color.g, body_color.b, alpha), body_w, true)
	var leg_w := maxf(3.2, body_w * 0.26)
	draw_line(Vector2(x - body_w * 0.20, hip), Vector2(x - body_w * 0.22, foot), shade, leg_w, true)
	draw_line(Vector2(x + body_w * 0.20, hip), Vector2(x + body_w * 0.22, foot), shade, leg_w, true)
	draw_line(Vector2(x - body_w * 0.32, foot), Vector2(x - body_w * 0.04, foot), hair, 3.2, true)
	draw_line(Vector2(x + body_w * 0.04, foot), Vector2(x + body_w * 0.32, foot), hair, 3.2, true)
	draw_circle(head, head_r, skin)
	draw_circle(head + Vector2(0.0, -head_r * 0.30), head_r * 0.94, hair)
	if detail:
		draw_circle(head + Vector2(-head_r * 0.34, head_r * 0.20), maxf(1.4, head_r * 0.13), hair)
		draw_circle(head + Vector2(head_r * 0.34, head_r * 0.20), maxf(1.4, head_r * 0.13), hair)
	if scarf:
		draw_circle(head + Vector2(-head_r * 0.95, head_r * 0.15), head_r * 0.34, hair)
		draw_circle(head + Vector2(head_r * 0.95, head_r * 0.15), head_r * 0.34, hair)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - body_w * 0.30, neck + 1.0), Vector2(x + body_w * 0.30, neck + 1.0),
			Vector2(x, neck + head_r * 0.75),
		]), Color(0.72, 0.18, 0.14, alpha))
	draw_line(Vector2(x + body_w * 0.40, neck + 3.0), Vector2(x + body_w * 0.40, hip),
		Color(1.0, 0.90, 0.70, 0.12 * alpha), 2.0, true)


func _draw_teacher_desk() -> void:
	var desk := Rect2(140.0, 520.0, 330.0, 100.0)
	draw_rect(Rect2(desk.position + Vector2(8.0, 10.0), Vector2(desk.size.x, 18.0)),
		Color(0.18, 0.12, 0.07, 0.22))
	draw_rect(desk, Color("5e3e28"))
	draw_rect(Rect2(140.0, 520.0, 330.0, 12.0), Color("8a633c"))
	draw_rect(Rect2(140.0, 520.0, 330.0, 3.0), Color("b0875a"))
	for x in [152.0, 458.0]:
		draw_rect(Rect2(x, 532.0, 18.0, 88.0), Color("4e3624"))
	draw_rect(Rect2(170.0, 548.0, 214.0, 40.0), Color("4e3624"))
	draw_rect(Rect2(176.0, 553.0, 202.0, 30.0), Color("6b4a2e"))
	draw_circle(Vector2(277.0, 570.0), 5.0, Color("c9a55f"))
	draw_circle(Vector2(276.0, 569.0), 2.0, Color("f0d4a2"))
	_text(Vector2(238.0, 606.0), "备课笔记", 10, Color("d8c49a"))

	# 摊开的备课本
	draw_rect(Rect2(310.0, 498.0, 62.0, 20.0), Color("d8c8a8"))
	draw_line(Vector2(341.0, 499.0), Vector2(341.0, 517.0), Color(0.45, 0.36, 0.24, 0.45), 1.0)
	for i in 3:
		draw_line(Vector2(315.0, 503.0 + float(i) * 4.0), Vector2(337.0, 503.0 + float(i) * 4.0),
			Color(0.30, 0.24, 0.18, 0.40), 0.7)
		draw_line(Vector2(346.0, 503.0 + float(i) * 4.0), Vector2(368.0, 503.0 + float(i) * 4.0),
			Color(0.30, 0.24, 0.18, 0.40), 0.7)
	draw_line(Vector2(370.0, 496.0), Vector2(380.0, 512.0), Color("a83828"), 2.0)

	# 二十一本课本
	for i in 6:
		draw_rect(Rect2(284.0 + float(i), 490.0 - float(i) * 4.0, 32.0, 5.0),
			[Color("4f6470"), Color("6b4a3a"), Color("5a6650"), Color("7a6a52")][i % 4])
	draw_rect(Rect2(284.0, 466.0, 38.0, 7.0), Color("e8dcc0"))
	_text(Vector2(292.0, 472.0), "21", 7, Color("6b4a2e"))

	# 粉笔盒
	draw_rect(Rect2(224.0, 500.0, 34.0, 18.0), Color("7a5a3a"))
	draw_rect(Rect2(226.0, 502.0, 30.0, 12.0), Color("c9b48a"))
	for i in 4:
		draw_line(Vector2(228.0 + float(i) * 7.0, 503.0), Vector2(230.0 + float(i) * 7.0, 512.0),
			Color("f0e8d6"), 3.0)
	_text(Vector2(228.0, 520.0), "粉笔", 8, Color("6b4a2e"))

	if _room.ink_spilled:
		var spread := _room.ink_tilt
		var puddle := PackedVector2Array()
		for i in 14:
			var angle := float(i) / 14.0 * TAU
			puddle.append(Vector2(360.0, 518.0) + Vector2(cos(angle) * (8.0 + 34.0 * spread),
				sin(angle) * (3.0 + 9.0 * spread)))
		draw_colored_polygon(puddle, Color(0.08, 0.12, 0.17, 0.82))
		draw_circle(Vector2(360.0, 518.0), 4.0 + 6.0 * spread, Color(0.12, 0.20, 0.28, 0.68))
		draw_line(Vector2(350.0, 520.0), Vector2(340.0, 536.0), Color(0.08, 0.12, 0.17, 0.55), 2.0)
		draw_rect(Rect2(318.0, 502.0, 40.0, 12.0), Color(0.12, 0.18, 0.24, 0.55))

	# 墨水瓶
	var bottle_angle := -0.55 * _room.ink_tilt
	var bottle_shift := Vector2(5.0, 3.0) * _room.ink_tilt
	draw_set_transform(_scene_offset + (INK_BOTTLE + bottle_shift) * _scene_scale, bottle_angle,
		Vector2.ONE * _scene_scale)
	draw_rect(Rect2(-7.0, -13.0, 14.0, 24.0), Color("1b2733"))
	draw_rect(Rect2(-5.0, -11.0, 10.0, 20.0), Color("26384a"))
	draw_rect(Rect2(-4.0, -20.0, 8.0, 8.0), Color("1b2733"))
	draw_rect(Rect2(-5.0, -22.0, 10.0, 4.0), Color("8a6a42"))
	draw_rect(Rect2(-4.0, -14.0, 8.0, 6.0), Color("d8c8a8"))
	_text(Vector2(-3.0, -9.0), "墨", 7, Color("2a1c13"))
	draw_line(Vector2(-5.0, -5.0), Vector2(-2.0, -5.0), Color(0.6, 0.7, 0.8, 0.35), 1.0)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	# 铃绳：三样没齐时系在桌钩上，齐了才解开
	var bell_ready := _room.window_open and _room.clock_set and _room.ruler_set
	if bell_ready:
		draw_line(Vector2(416.0, 512.0), Vector2(446.0, 518.0), Color("9c3226"), 2.0, true)
	else:
		draw_line(BELL_HANDLE + Vector2(0.0, 4.0), Vector2(448.0, 518.0), Color("9c3226"), 2.0, true)
		draw_circle(BELL_HANDLE + Vector2(0.0, 4.0), 4.0, Color("9c3226"))
		draw_circle(Vector2(448.0, 518.0), 3.0, Color("4e3624"))

	# 手铃：以铃柄为轴摆动
	draw_set_transform(_scene_offset + BELL_HANDLE * _scene_scale, _room.bell_swing,
		Vector2.ONE * _scene_scale)
	draw_rect(Rect2(-3.5, 0.0, 7.0, 16.0), Color("6b452b"))
	draw_rect(Rect2(-5.0, 12.0, 10.0, 4.0), Color("4e3624"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4.0, 16.0), Vector2(4.0, 16.0), Vector2(12.0, 38.0), Vector2(18.0, 46.0),
		Vector2(-18.0, 46.0), Vector2(-12.0, 38.0),
	]), Color("c9a55f"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2.0, 18.0), Vector2(2.0, 18.0), Vector2(9.0, 38.0), Vector2(13.0, 43.0),
		Vector2(-13.0, 43.0), Vector2(-9.0, 38.0),
	]), Color("e0bd7a"))
	draw_rect(Rect2(-19.0, 44.0, 38.0, 4.0), Color("8a6a3e"))
	draw_circle(Vector2(0.0, 48.0), 3.0, Color("4e3a24"))
	draw_line(Vector2(-15.0, 20.0), Vector2(-9.0, 40.0), Color(1.0, 0.92, 0.68, 0.35), 1.5)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)


func _draw_student_desks() -> void:
	for i in 3:
		var x := 520.0 + float(i) * 194.0
		draw_rect(Rect2(x + 5.0, 682.0, 166.0, 9.0), Color(0.18, 0.12, 0.07, 0.22))
		draw_rect(Rect2(x, 670.0, 166.0, 12.0), Color("6b4a2e"))
		draw_rect(Rect2(x, 670.0, 166.0, 3.0), Color("9a744a"))
		draw_rect(Rect2(x + 8.0, 682.0, 150.0, 38.0), Color("4e3624"))
		for leg_x in [x + 12.0, x + 148.0]:
			draw_rect(Rect2(leg_x, 690.0, 8.0, 30.0), Color("3a2819"))
		draw_rect(Rect2(x + 26.0, 664.0, 50.0, 6.0), Color("d8c8a8"))
		draw_rect(Rect2(x + 30.0, 661.0, 42.0, 4.0), Color("e8dcc0"))
		draw_circle(Vector2(x + 116.0, 666.0), 3.2, Color("2a2721"))
		draw_rect(Rect2(x + 112.0, 658.0, 8.0, 8.0), Color("2a2721"))
		draw_line(Vector2(x + 140.0, 664.0), Vector2(x + 152.0, 668.0), Color("a83828"), 1.4)


func _draw_targets() -> void:
	if _room.targets.has("window"):
		_target_ring(WINDOW_LATCH)
	_tag(Vector2(86.0, 354.0), "窗销")
	if _room.targets.has("clock"):
		_target_ring(CLOCK_KEY)
	_tag(Vector2(994.0, 254.0), "钟钥")
	if _room.targets.has("ruler"):
		_target_ring(RULER_NAIL)
	_tag(Vector2(662.0, 136.0), "尺钉")
	if _room.targets.has("bell"):
		_target_ring(BELL_HANDLE)
	_tag(Vector2(350.0, 430.0), "铃柄")
	if _room.targets.has("ink"):
		draw_arc(INK_BOTTLE, 15.0, 0.0, TAU, 24, Color(0.88, 0.42, 0.28, 0.62), 1.2, true)
		_text(INK_BOTTLE + Vector2(-3.0, -22.0), "!", 15, Color("e08a62"))
		_tag(Vector2(318.0, 548.0), "墨水瓶", Color("f0a080"))


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.20, 0.15, 0.10, 0.42), 3.2, true)
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.52, 0.92), 1.6, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 2.0, Color(0.20, 0.15, 0.10, 0.40))
	draw_circle(position + Vector2(7.0, -7.0), 1.5, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _tag(position: Vector2, text: String, tint := Color("e6cfa2")) -> void:
	var font_size := 11
	var width := float(text.length() * font_size + 8)
	draw_rect(Rect2(position.x - 3.0, position.y - float(font_size), width, float(font_size) + 6.0),
		Color(0.06, 0.04, 0.025, 0.62))
	_text(position, text, font_size, tint)


func _draw_compass() -> void:
	var hinge := POUCH
	var left_tip := Vector2(216.0, 402.0)
	var right_tip := Vector2(284.0, 404.0)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(250.0, 524.0), Vector2(44.0, 7.0))

	draw_line(hinge, left_tip, Color("464a45"), 9.0, true)
	draw_line(hinge, right_tip, Color("464a45"), 9.0, true)
	draw_line(hinge + Vector2(-1.0, 0.0), left_tip + Vector2(-1.0, 0.0), Color("9a9e92"), 3.0, true)
	draw_line(hinge + Vector2(1.0, 0.0), right_tip + Vector2(1.0, 0.0), Color("9a9e92"), 3.0, true)
	draw_line(left_tip, left_tip + Vector2(-2.0, -14.0), Color("b9bdb2"), 3.0, true)
	draw_line(right_tip, right_tip + Vector2(3.0, -15.0), Color("6b4a2e"), 5.0, true)
	draw_circle(left_tip + Vector2(-2.0, -14.0), 2.0, Color("d8dcd0"))

	draw_circle(hinge, 13.0, Color("2e312c"))
	draw_circle(hinge, 9.0, Color("c9a55f"))
	draw_circle(hinge, 4.0, Color("5a4a2e"))
	for i in 8:
		var angle := float(i) / 8.0 * TAU
		draw_line(hinge + Vector2.from_angle(angle) * 10.0, hinge + Vector2.from_angle(angle) * 13.0,
			Color("8a8e82"), 1.2)

	draw_polyline(PackedVector2Array([left_tip, cup, right_tip]), Color("7a4a2a"), 5.0, true)
	draw_polyline(PackedVector2Array([left_tip, cup, right_tip]), Color("b98a58"), 2.0, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		var angle := (POUCH - _pull).angle() if _state == ShotState.AIMING else -0.35
		_draw_chalk(cup, angle)


func _draw_chalk(center: Vector2, angle: float) -> void:
	var dir := Vector2.from_angle(angle)
	var start := center - dir * 7.0
	var finish := center + dir * 7.0
	draw_line(start, finish, Color(0.18, 0.14, 0.10, 0.20), 15.0, true)
	draw_line(start, finish, Color("f0e8d6"), 13.0, true)
	draw_line(start, finish, Color("fffaf0"), 6.0, true)
	draw_circle(finish, 6.5, Color("e8dfc8"))
	draw_circle(finish, 4.8, Color("f5eedd"))
	draw_circle(start, 5.5, Color("d8ceb8"))
	draw_circle(center + dir * 2.0, 1.6, Color(1.0, 0.99, 0.94, 0.55))


func _draw_effects() -> void:
	if _room.failure_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.failure_flash))
	if _room.bell_rung:
		var fade := 1.0 - _room.sound_ring
		for i in 3:
			var radius := 24.0 + float(i) * 18.0 + _room.sound_ring * 30.0
			draw_arc(Vector2(410.0, 476.0), radius, 0.0, TAU, 40,
				Color(1.0, 0.88, 0.58, 0.34 * fade), 1.6, true)


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.20, 0.12, 0.08, 0.22))


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
