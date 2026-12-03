extends Control

const ART_BACKGROUND = preload("res://assets/art/missions/first-class/bg_classroom_1978.webp")
const ART_BLACKBOARD = preload("res://assets/art/missions/first-class/prop_blackboard_1978.png")
const ART_BOARD_ERASER = preload("res://assets/art/missions/first-class/prop_board_eraser_1978.png")
const ART_CLOCK = preload("res://assets/art/missions/first-class/prop_clock_1978.png")
const ART_CLOCK_KEY = preload("res://assets/art/missions/first-class/prop_clock_key_1978.png")
const ART_WINDOW_SASH = preload("res://assets/art/missions/first-class/prop_window_sash_lower_1978.png")
const ART_WINDOW_FRAME = preload("res://assets/art/missions/first-class/prop_window_frame_1978.png")
const ART_CURTAIN_LEFT = preload("res://assets/art/missions/first-class/prop_curtain_left_1978.png")
const ART_CURTAIN_RIGHT = preload("res://assets/art/missions/first-class/prop_curtain_right_1978.png")
const ART_WINDOW_LATCH = preload("res://assets/art/missions/first-class/prop_window_latch_1978.png")
const ART_RULER = preload("res://assets/art/missions/first-class/prop_ruler_1978.png")
const ART_RULER_NAIL = preload("res://assets/art/missions/first-class/prop_ruler_nail_1978.png")
const ART_DOOR_FRAME = preload("res://assets/art/missions/first-class/prop_door_frame_1978.png")
const ART_DOOR_PANEL = preload("res://assets/art/missions/first-class/prop_door_panel_1978.png")
const ART_DOOR_SIGN = preload("res://assets/art/missions/first-class/prop_door_sign_1978.png")
const ART_STUDENTS = preload("res://assets/art/missions/first-class/students_1978_group.png")
const ART_TEACHER_DESK = preload("res://assets/art/missions/first-class/prop_teacher_desk_1978.png")
const ART_NOTEBOOK = preload("res://assets/art/missions/first-class/prop_notebook_1978.png")
const ART_NOTEBOOK_STAINED = preload("res://assets/art/missions/first-class/prop_notebook_1978_stained.png")
const ART_TEXTBOOKS = preload("res://assets/art/missions/first-class/prop_textbooks_1978.png")
const ART_CHALK_BOX = preload("res://assets/art/missions/first-class/prop_chalk_box_1978.png")
const ART_INK_PUDDLE = preload("res://assets/art/missions/first-class/prop_ink_puddle_1978.png")
const ART_INK_BOTTLE = preload("res://assets/art/missions/first-class/prop_ink_bottle_1978.png")
const ART_BELL = preload("res://assets/art/missions/first-class/prop_bell_1978.png")
const ART_COMPASS = preload("res://assets/art/missions/first-class/prop_compass_1978.png")
const ART_CHALK = preload("res://assets/art/missions/first-class/prop_chalk_stub_1978.png")
const ART_WINDOW_SKY = preload("res://assets/art/missions/first-class/prop_window_sky_1978.webp")
const ART_BANNER = preload("res://assets/art/missions/first-class/prop_banner_1978.png")

const Room = preload("./classroom.gd")
const ClassroomAudio = preload("./classroom_audio.gd")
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
@onready var _sound: ClassroomAudio = $ClassroomAudio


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
	_show_toast("先开窗，再对钟；尺挂好，最后打铃", 4.0)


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
		_sound.cue(&"stretch")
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
	_sound.cue(&"launch")


func _on_projectile_contact(body: Node) -> void:
	if _struck or not is_instance_valid(_projectile) or _state == ShotState.FINISHED:
		return
	var hit := _room.strike(body)
	if hit.is_empty():
		if _projectile.linear_velocity.length() > 90.0:
			_sound.impact()
		return
	_struck = true
	var target := str(hit.get("target", ""))
	if hit.has("locked"):
		_sound.cue(&"locked")
		_show_toast(str(hit.get("message", "铃绳还锁着")), 2.4)
		_update_status()
		return
	if hit.has("failure"):
		var failure := str(hit.get("failure", "墨水瓶打翻了"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		_sound.cue(&"ink")
		_show_toast(failure, 2.8)
		_update_status()
		return
	match target:
		"window":
			_sound.open_window()
			_show_toast("高窗开了，晨风灌进来", 2.4)
		"clock":
			_sound.cue(&"wind_clock")
			_show_toast("挂钟上了弦，秒针走起来了", 2.4)
		"ruler":
			_sound.cue(&"ruler")
			_show_toast("黑板尺落到槽里了", 2.4)
		"bell":
			_sound.cue(&"bell")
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

	if _room.clock_set:
		_sound.tick(_room.clock_time)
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
	_sound.finish(won)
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

	draw_texture_rect(ART_BACKGROUND, Rect2(Vector2.ZERO, SIZE), false)
	draw_texture_rect(ART_BANNER, Rect2(438.0, 86.0, 478.0, 44.0), false)
	_text(Vector2(598.0, 115.0), "好好学习　天天向上", 18, Color("efdbad"))
	_draw_bulletin()
	_draw_window()
	_draw_blackboard()
	_draw_clock()
	_draw_ruler()
	_draw_door()
	_draw_teacher_desk()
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

	draw_texture_rect(ART_WINDOW_SKY, Rect2(66.0, 100.0, 178.0, 232.0), false)

	# 上下两扇窗；开窗时下扇向上滑。玻璃只叠一层薄光，不能盖住窗外。
	var lower_top := 210.0 - open * 86.0
	draw_rect(Rect2(66.0, 100.0, 178.0, 110.0), Color(0.62, 0.78, 0.80, 0.07))
	if open > 0.02:
		draw_rect(Rect2(66.0, lower_top + 110.0, 178.0, 232.0 - (lower_top + 110.0) + 6.0),
			Color(0.98, 0.90, 0.70, 0.26))
	draw_texture_rect(ART_WINDOW_SASH, Rect2(66.0, lower_top, 178.0, 118.0), false)
	draw_texture_rect(ART_WINDOW_FRAME, outer, false)

	# 窗帘
	var flutter := sin(_room.elapsed * 2.6) * (2.0 + 5.0 * open)
	draw_texture_rect(ART_CURTAIN_LEFT, Rect2(39.0 + flutter * 0.35, 94.0, 32.0, 256.0), false)
	draw_texture_rect(ART_CURTAIN_RIGHT, Rect2(231.0 - flutter * 0.35, 94.0, 30.0, 256.0), false)
	draw_rect(Rect2(38.0, 90.0, 214.0, 7.0), Color("4e3624"))

	# 窗销：随下扇一起抬起
	var latch_y := 320.0 - open * 86.0
	draw_texture_rect(ART_WINDOW_LATCH, Rect2(142.0, latch_y - 8.0, 26.0, 16.0), false)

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
	draw_texture_rect(ART_BLACKBOARD, frame, false)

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
	draw_texture_rect(ART_BOARD_ERASER, Rect2(894.0, 406.0, 50.0, 22.0), false)
	draw_texture_rect(ART_CHALK, Rect2(486.0, 416.0, 22.0, 9.0), false)
	draw_texture_rect(ART_CHALK, Rect2(514.0, 418.0, 14.0, 7.0), false, Color("e0d7c1"))


func _draw_clock() -> void:
	var center := Vector2(1050.0, 180.0)
	draw_circle(center + Vector2(4.0, 6.0), 46.0, Color(0.18, 0.12, 0.07, 0.24))
	draw_texture_rect(ART_CLOCK, Rect2(center - Vector2(44.0, 44.0), Vector2(88.0, 88.0)), false)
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
	draw_texture_rect(ART_CLOCK_KEY, Rect2(1041.0, 214.0, 18.0, 22.0), false)
	if _room.clock_set:
		draw_circle(Vector2(1068.0, 214.0), 3.0, Color("9fe08a"))


func _draw_ruler() -> void:
	var nail := RULER_NAIL
	draw_circle(nail + Vector2(2.0, 3.0), 6.0, Color(0.18, 0.12, 0.07, 0.20))
	draw_texture_rect(ART_RULER_NAIL, Rect2(nail - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), false)

	var fall := _room.ruler_fall
	var top := Vector2(720.0, 126.0).lerp(Vector2(620.0, 430.0), fall)
	var angle := -fall * PI / 2.0
	draw_set_transform(_scene_offset + top * _scene_scale, angle, Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_RULER, Rect2(-11.0, -5.0, 22.0, 170.0), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)


func _draw_door() -> void:
	var frame := Rect2(1108.0, 248.0, 136.0, 372.0)
	draw_rect(Rect2(frame.position + Vector2(6.0, -4.0), frame.size), Color(0.18, 0.12, 0.07, 0.22))
	draw_rect(frame, Color("4d3b27"))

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

	draw_texture_rect(ART_DOOR_FRAME, frame.grow(6.0), false)
	var panel_width := 120.0 * (1.0 - clampf(open / 0.95, 0.0, 1.0))
	if panel_width > 2.0:
		draw_texture_rect(ART_DOOR_PANEL, Rect2(1116.0, 256.0, panel_width, 356.0), false)
		if panel_width > 62.0:
			draw_texture_rect(ART_DOOR_SIGN, Rect2(1136.0, 374.0, panel_width - 40.0, 32.0), false)
			_text(Vector2(1146.0, 396.0), "少年班", 15, Color("5a3e28"))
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
	draw_texture_rect(ART_STUDENTS, Rect2(1118.0, 306.0, 116.0, 308.0), false, Color(1.0, 1.0, 1.0, reveal))



func _draw_teacher_desk() -> void:
	var desk := Rect2(140.0, 520.0, 330.0, 100.0)
	draw_rect(Rect2(desk.position + Vector2(8.0, 10.0), Vector2(desk.size.x, 18.0)),
		Color(0.18, 0.12, 0.07, 0.22))
	draw_texture_rect(ART_TEACHER_DESK, desk, false)
	_text(Vector2(238.0, 606.0), "备课笔记", 10, Color("d8c49a"))

	var paper := ART_NOTEBOOK_STAINED if _room.ink_spilled else ART_NOTEBOOK
	draw_texture_rect(paper, Rect2(310.0, 498.0, 62.0, 20.0), false)
	draw_texture_rect(ART_TEXTBOOKS, Rect2(284.0, 466.0, 38.0, 30.0), false)
	_text(Vector2(291.0, 482.0), "21", 8, Color("eee1c8"))
	draw_texture_rect(ART_CHALK_BOX, Rect2(224.0, 500.0, 34.0, 18.0), false)

	if _room.ink_spilled:
		var spread := _room.ink_tilt
		var spill_size := Vector2(16.0 + 64.0 * spread, 6.0 + 18.0 * spread)
		draw_texture_rect(ART_INK_PUDDLE, Rect2(Vector2(360.0, 518.0) - spill_size * 0.5, spill_size), false)

	# 墨水瓶
	var bottle_angle := -0.55 * _room.ink_tilt
	var bottle_shift := Vector2(5.0, 3.0) * _room.ink_tilt
	draw_set_transform(_scene_offset + (INK_BOTTLE + bottle_shift) * _scene_scale, bottle_angle,
		Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_INK_BOTTLE, Rect2(-8.0, -20.0, 16.0, 31.0), false)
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
	draw_texture_rect(ART_BELL, Rect2(-19.0, 0.0, 38.0, 52.0), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)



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
	var left_tip := Vector2(216.0, 402.0)
	var right_tip := Vector2(284.0, 404.0)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(250.0, 524.0), Vector2(44.0, 7.0))

	draw_texture_rect(ART_COMPASS, Rect2(211.0, 388.0, 78.0, 100.0), false)

	draw_polyline(PackedVector2Array([left_tip, cup, right_tip]), Color("7a4a2a"), 5.0, true)
	draw_polyline(PackedVector2Array([left_tip, cup, right_tip]), Color("b98a58"), 2.0, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		var angle := (POUCH - _pull).angle() if _state == ShotState.AIMING else -0.35
		_draw_chalk(cup, angle)


func _draw_chalk(center: Vector2, angle: float) -> void:
	draw_set_transform(_scene_offset + center * _scene_scale, angle, Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_CHALK, Rect2(-15.0, -7.5, 30.0, 15.0), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)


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
