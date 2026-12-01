extends Control

const Room = preload("./machine_room.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const WINDOW_PIN := Room.WINDOW_PIN
const FAN_PIN := Room.FAN_PIN
const MEMORY_PIN := Room.MEMORY_PIN
const POWER_HANDLE := Room.POWER_HANDLE
const TAPE_LEVER := Room.TAPE_LEVER

const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := Room.SHOT_TIMEOUT
const RESULT_DELAY := 0.9
const TAPE_DELAY := 1.6
const GRAB_RADIUS := 46.0

const RACK_X := [320.0, 420.0, 520.0, 620.0, 720.0, 820.0]
const RACK_TOP := 280.0
const RACK_BOTTOM := 618.0
const RACK_WIDTH := 92.0
const WINDOW_RECT := Rect2(610.0, 70.0, 210.0, 150.0)

enum ShotState { READY, AIMING, ACTIVE, ENDING, FINISHED }

var _state := ShotState.READY
var _remaining := 5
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

@onready var _room: Room = $Room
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
	_show_toast("先开高窗，再启风扇", 2.8)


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
	if hit.has("failure"):
		var failure := str(hit.get("failure", "机房停机"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_glass")
		_show_toast(failure, 2.8)
		_update_status()
		return
	if bool(hit.get("locked", false)):
		Sfx.play("click")
		_show_toast("总闸未合，送带杆还锁着", 2.4)
		_update_status()
		return
	match target:
		"window":
			Sfx.play("break_wood")
			_show_toast("高窗开了，夜风进来", 2.0)
		"fan":
			Sfx.play("break_wood")
			_show_toast("风扇转起来了", 2.0)
		"memory":
			Sfx.play("break_stone")
			_show_toast("运输锁落下，磁芯存储器能读了", 2.2)
		"power":
			Sfx.play("click")
			if _room.window_open:
				_show_toast("总闸合上，机柜亮了", 2.2)
			else:
				_show_toast("总闸合上，室温在升 · 快开高窗", 2.8)
		"tape":
			Sfx.play("paper")
			_show_toast("纸带开始走带", 2.0)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = TAPE_DELAY
	_update_status()


func _physics_process(delta: float) -> void:
	queue_redraw()
	var room_failure := _room.advance(delta)
	if not room_failure.is_empty() and _state != ShotState.FINISHED and _state != ShotState.ENDING:
		_pending_failure = room_failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("lose")
		_show_toast(room_failure, 2.8)
		_update_status()
	elif not room_failure.is_empty() and _state == ShotState.ENDING and _won_pending:
		_pending_failure = room_failure
		_won_pending = false
		_result_timer = RESULT_DELAY
		Sfx.play("lose")
		_show_toast(room_failure, 2.8)
		_update_status()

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
		_pending_failure = "机会用尽"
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
	var stars := 0
	var score := 0
	if won:
		var heat := _room.heat
		stars = 3 if heat <= 0.55 else (2 if heat <= 0.80 else 1)
		score = 1000 + int((1.0 - heat) * 400.0) + maxi(0, 300 - int(_room.elapsed) * 2)
	var outcome := Game.finish_mission(self, won, {"score": score if won else 0, "stars": stars if won else 0})
	if outcome.is_empty():
		return
	outcome.merge({
		"won": won,
		"scored": won,
		"stars": stars,
		"score": score,
		"failure_title": failure_title,
		"targets_left": _room.targets_left(),
	}, true)
	Sfx.play("win" if won else "lose")
	_toast.hide()
	if won:
		_status.text = "机器已转起来"
	elif _room.heat_failed:
		_status.text = "电子管烧毁 · 机房停机"
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "螺帽  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先开高窗"
	if _room.tape_running:
		text = "纸带已送 · 等机器转起来"
	elif _room.power_failed:
		text = "保险丝烧断 · 机房停机"
	elif _room.power_on:
		text = "总闸已合 · 送纸带" if _room.window_open else "室温在升 · 快开高窗"
	elif not _room.window_open:
		text = "先开高窗"
	elif not _room.fan_on:
		text = "高窗已开 · 启风扇"
	elif not _room.memory_unlocked:
		text = "通风已复 · 拆运输锁"
	else:
		text = "运输锁已拆 · 可合闸"
	if _status.text != text:
		_status.text = text
	var warn := _room.power_failed or (_room.power_on and not _room.window_open) or _room.heat > 0.72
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("1c1511"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_room()
	_draw_window()
	_draw_clock()
	_draw_thermometer()
	_draw_cabinets()
	_draw_fan()
	_draw_power()
	_draw_tape()

	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.2, Color(0.31, 0.19, 0.12, 0.34), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 3.0, Color("fff0c6"), true, -1.0, true)
		if not _aim.is_empty():
			draw_arc(_aim[_aim.size() - 1], 8.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.52, 0.9), 2.0, true)

	_draw_sling()

	if _state == ShotState.ACTIVE or _state == ShotState.ENDING:
		for point in _trail:
			draw_circle(point, 2.0, Color(0.51, 0.26, 0.17, 0.30))
		if is_instance_valid(_projectile):
			_draw_nut(_projectile.position)

	if _room.failure_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.failure_flash))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.08, 0.05, 0.035, 0.84))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.66, 0.49, 0.28, 0.55), 1.5)


func _draw_room() -> void:
	for i in 20:
		var t := float(i) / 20.0
		draw_rect(Rect2(0.0, 60.0 + t * 560.0, SIZE.x, 560.0 / 20.0 + 1.0),
			Color("2b221c").lerp(Color("4a3b30"), t))
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 62.0), Color("211914"))
	draw_rect(Rect2(0.0, 58.0, SIZE.x, 8.0), Color("120d0a"))
	draw_line(Vector2(0.0, 38.0), Vector2(SIZE.x, 38.0), Color("3d3027"), 8.0)
	draw_line(Vector2(0.0, 34.0), Vector2(SIZE.x, 34.0), Color("5a4635"), 2.0)
	for x in range(90, 1280, 210):
		draw_rect(Rect2(float(x), 52.0, 14.0, 10.0), Color("2a201a"))
	for x in range(80, 1280, 160):
		draw_line(Vector2(float(x), 62.0), Vector2(float(x), 620.0), Color(0.08, 0.06, 0.04, 0.20), 2.0)
	for y in range(160, 620, 110):
		draw_line(Vector2(0.0, float(y)), Vector2(SIZE.x, float(y)), Color(0.08, 0.06, 0.04, 0.14), 1.5)
	draw_rect(Rect2(0.0, 586.0, SIZE.x, 34.0), Color("2c2019"))
	draw_rect(Rect2(0.0, 620.0, SIZE.x, 100.0), Color("241a15"))
	for y in [650.0, 690.0]:
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.12, 0.08, 0.06, 0.45), 1.5)
	for x in range(0, 1280, 90):
		draw_line(Vector2(float(x), 620.0), Vector2(float(x), 720.0), Color(0.12, 0.08, 0.06, 0.32), 1.0)
	draw_rect(Rect2(0.0, 620.0, SIZE.x, 5.0), Color(0.55, 0.38, 0.22, 0.20))
	_draw_lamp()
	if _room.glow > 0.01:
		draw_rect(Rect2(0.0, 62.0, SIZE.x, 558.0), Color(1.0, 0.58, 0.28, 0.035 * _room.glow))


func _draw_lamp() -> void:
	var cord_top := Vector2(555.0, 62.0)
	var bulb := Vector2(555.0, 130.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(415.0, 620.0), Vector2(525.0, 122.0), Vector2(585.0, 122.0), Vector2(695.0, 620.0),
	]), Color(1.0, 0.72, 0.38, 0.030))
	draw_line(cord_top, Vector2(555.0, 96.0), Color("17100c"), 3.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(521.0, 124.0), Vector2(589.0, 124.0), Vector2(571.0, 96.0), Vector2(539.0, 96.0),
	]), Color("3b2e22"))
	draw_line(Vector2(521.0, 124.0), Vector2(589.0, 124.0), Color("7a5a36"), 3.0)
	draw_circle(bulb, 9.0, Color(1.0, 0.82, 0.48, 0.95))
	draw_circle(bulb, 20.0, Color(1.0, 0.72, 0.36, 0.08))
	draw_circle(bulb, 38.0, Color(1.0, 0.72, 0.36, 0.04))


func _draw_window() -> void:
	var rect := WINDOW_RECT
	draw_rect(rect.grow(8.0), Color("1b1510"))
	draw_rect(rect.grow(4.0), Color("6b4b30"))
	draw_rect(rect, Color("3a2b20"))
	var sky := rect.grow(-6.0)
	draw_rect(sky, Color("4f5b66"))
	draw_circle(Vector2(775.0, 108.0), 14.0, Color("ded4bd"))
	draw_circle(Vector2(770.0, 103.0), 12.0, Color("f0e5ca"))
	for star in [Vector2(650.0, 95.0), Vector2(690.0, 130.0), Vector2(735.0, 88.0), Vector2(795.0, 158.0)]:
		draw_circle(star, 1.4, Color(0.90, 0.86, 0.72, 0.80))
	draw_line(Vector2(715.0, 76.0), Vector2(715.0, 214.0), Color("5a3e28"), 5.0)
	draw_line(Vector2(616.0, 144.0), Vector2(814.0, 144.0), Color("5a3e28"), 5.0)
	draw_line(Vector2(614.0, 74.0), Vector2(816.0, 74.0), Color("a37a4b"), 2.0)
	if _room.shutter_open > 0.01:
		var a := _room.shutter_open
		draw_colored_polygon(PackedVector2Array([
			Vector2(620.0, 80.0), Vector2(810.0, 80.0), Vector2(760.0, 620.0), Vector2(510.0, 620.0),
		]), Color(0.74, 0.80, 0.82, 0.10 * a))
		for i in 7:
			var y := 185.0 + i * 55.0
			var x := 700.0 - i * 19.0 + sin(_room.elapsed * 0.6 + i) * 8.0
			draw_circle(Vector2(x, y), 1.6, Color(0.90, 0.90, 0.80, 0.18 * a))
	var visible_h := 150.0 * (1.0 - _room.shutter_open)
	if visible_h > 1.0:
		draw_rect(Rect2(612.0, 70.0, 206.0, visible_h), Color("4a3423"))
		draw_rect(Rect2(612.0, 70.0, 206.0, minf(6.0, visible_h)), Color("6d4c2f"))
		var planks := int(visible_h / 26.0)
		for i in range(1, planks + 1):
			var y := 70.0 + float(i) * 26.0
			if y < 70.0 + visible_h - 2.0:
				draw_line(Vector2(616.0, y), Vector2(814.0, y), Color(0.17, 0.11, 0.07, 0.55), 2.0)
		draw_line(Vector2(616.0, 70.0 + visible_h - 2.0), Vector2(814.0, 70.0 + visible_h - 2.0),
			Color("2b1c12"), 3.0)
	if _room.shutter_open > 0.02:
		draw_rect(Rect2(608.0, 74.0, 214.0, 20.0), Color("3d2c1e"))
		draw_rect(Rect2(608.0, 74.0, 214.0, 4.0), Color("6d4c2f"))
		for i in 3:
			var sy := 81.0 + float(i) * 5.0
			draw_line(Vector2(616.0, sy), Vector2(814.0, sy), Color(0.16, 0.11, 0.07, 0.50), 1.5)
		for cap in [610.0, 820.0]:
			draw_circle(Vector2(cap, 84.0), 11.0, Color("2a2018"))
			draw_circle(Vector2(cap, 84.0), 7.0, Color("5a4028"))
		draw_circle(Vector2(820.0, 84.0), 3.0, Color("8c6b44"))
		draw_line(Vector2(820.0, 95.0), Vector2(812.0, 132.0), Color(0.62, 0.48, 0.30, 0.55), 2.0)
		draw_circle(Vector2(811.0, 136.0), 3.5, Color("8c6b44"))
	draw_rect(Rect2(612.0, 66.0, 206.0, 10.0), Color("2a2019"))
	draw_circle(Vector2(815.0, 71.0), 5.0, Color("8c6b44"))
	if _room.targets.has("window"):
		var pin := WINDOW_PIN
		draw_line(Vector2(pin.x, 218.0), Vector2(pin.x, pin.y + 12.0), Color("4b3927"), 3.0)
		draw_circle(Vector2(pin.x, pin.y), 6.0, Color("c69b5e"))
		draw_circle(Vector2(pin.x - 1.5, pin.y - 2.0), 2.0, Color("f0d4a2"))
		draw_line(Vector2(pin.x - 5.0, pin.y + 8.0), Vector2(pin.x + 5.0, pin.y + 8.0), Color("7a5530"), 3.0)


func _draw_clock() -> void:
	var c := Vector2(910.0, 150.0)
	draw_circle(c, 32.0, Color("2a1d14"))
	draw_circle(c, 28.0, Color("d9c6a2"))
	draw_circle(c, 25.0, Color("e8d8b7"))
	for i in 12:
		var a := float(i) / 12.0 * TAU
		var r0 := 22.0 if i % 3 != 0 else 18.0
		draw_line(c + Vector2.from_angle(a) * r0, c + Vector2.from_angle(a) * 24.0,
			Color("5b4329"), 1.5 if i % 3 != 0 else 2.5)
	var hour := (2.0 + 10.0 / 60.0) / 12.0 * TAU - PI / 2.0
	var minute := 10.0 / 60.0 * TAU - PI / 2.0
	draw_line(c, c + Vector2.from_angle(hour) * 15.0, Color("3a291b"), 4.0)
	draw_line(c, c + Vector2.from_angle(minute) * 21.0, Color("3a291b"), 2.5)
	draw_circle(c, 3.0, Color("3a291b"))
	draw_circle(c, 1.5, Color("c9a15e"))


func _draw_thermometer() -> void:
	var x := 238.0
	draw_rect(Rect2(x - 17.0, 225.0, 34.0, 150.0), Color("2a211b"))
	draw_rect(Rect2(x - 9.0, 238.0, 18.0, 118.0), Color("d8c9ab"))
	draw_circle(Vector2(x, 360.0), 14.0, Color("d8c9ab"))
	var h := clampf(_room.heat, 0.0, 1.0)
	var top := 352.0 - h * 100.0
	draw_rect(Rect2(x - 4.0, top, 8.0, 352.0 - top), Color("b8402e"))
	draw_circle(Vector2(x, 360.0), 10.0, Color("b8402e"))
	for i in 5:
		var y := 352.0 - float(i) * 25.0
		draw_line(Vector2(x + 11.0, y), Vector2(x + 17.0, y), Color("6f5a42"), 1.5)
	_text(Vector2(x - 18.0, 390.0), "室温", 14, Color("d8c7a8"))
	if h > 0.72:
		draw_circle(Vector2(x, 218.0), 6.0 + sin(_room.elapsed * 6.0) * 2.0, Color(1.0, 0.35, 0.20, 0.50))


func _draw_cabinets() -> void:
	for index in RACK_X.size():
		_draw_rack(RACK_X[index], index)


func _draw_rack(x: float, index: int) -> void:
	if _room.glow > 0.01:
		for k in 3:
			draw_circle(Vector2(x + 46.0, 400.0), 80.0 - float(k) * 20.0,
				Color(1.0, 0.55, 0.25, 0.035 * _room.glow))
	draw_rect(Rect2(x - 4.0, RACK_BOTTOM - 3.0, RACK_WIDTH + 8.0, 10.0), Color(0.03, 0.02, 0.015, 0.30))
	var body := Rect2(x, RACK_TOP, RACK_WIDTH, RACK_BOTTOM - RACK_TOP)
	draw_rect(body, Color("2f2b23"))
	draw_rect(body.grow(-3.0), Color("4b4538"))
	draw_rect(Rect2(x + 8.0, 292.0, 76.0, 36.0), Color("353027"))
	var meter := Vector2(x + 46.0, 310.0)
	draw_circle(meter, 13.0, Color("211c17"))
	draw_circle(meter, 10.5, Color("d9c9a7"))
	var needle := -0.8 if not _room.power_on else 0.35 + sin(_room.elapsed * 8.0 + float(index)) * 0.03
	draw_line(meter, meter + Vector2.from_angle(needle) * 8.0, Color("7a3225"), 1.5)
	draw_circle(meter, 2.0, Color("3a291b"))
	if index == 4:
		_draw_core_memory(x)
	else:
		for row in 7:
			var vy := 345.0 + float(row) * 24.0
			draw_rect(Rect2(x + 14.0, vy, 64.0, 5.0), Color("211d17"))
			if _room.glow > 0.01:
				draw_rect(Rect2(x + 14.0, vy + 1.0, 64.0, 3.0),
					Color(1.0, 0.48, 0.20, 0.20 + _room.glow * 0.55))
				for dot in 5:
					draw_circle(Vector2(x + 22.0 + float(dot) * 13.0, vy + 2.5), 1.4,
						Color(1.0, 0.72, 0.38, 0.45 + _room.glow * 0.40))
	draw_rect(Rect2(x + 10.0, 566.0, 72.0, 30.0), Color("312b22"))
	draw_rect(Rect2(x + 10.0, 566.0, 72.0, 2.0), Color("211b15"))
	draw_circle(Vector2(x + 77.0, 301.0), 3.5, Color("2a221a"))
	if _room.power_on:
		draw_circle(Vector2(x + 77.0, 301.0), 2.2, Color("9fe08a"))
	draw_line(Vector2(x + 18.0, 550.0), Vector2(x + 38.0, 550.0), Color("b08a55"), 3.0)
	draw_line(Vector2(x + 54.0, 550.0), Vector2(x + 74.0, 550.0), Color("b08a55"), 3.0)
	draw_rect(Rect2(x + 16.0, 578.0, 60.0, 14.0), Color("b89a6a"))
	if index == 4:
		_text(Vector2(x + 28.0, 589.0), "磁芯体", 12, Color("3a2415"))
	draw_rect(Rect2(x + 6.0, 596.0, 80.0, 14.0), Color("262019"))
	draw_line(Vector2(x + 6.0, 596.0), Vector2(x + 86.0, 596.0), Color("5a4a37"), 2.0)
	draw_rect(Rect2(x + 10.0, 610.0, 12.0, 8.0), Color("211b15"))
	draw_rect(Rect2(x + 70.0, 610.0, 12.0, 8.0), Color("211b15"))


func _draw_core_memory(x: float) -> void:
	var c := Vector2(x + 46.0, 420.0)
	# 磁芯体：四层磁芯板叠在存储机柜里，不是磁鼓。
	draw_rect(Rect2(c.x - 38.0, c.y - 44.0, 76.0, 88.0), Color("211c17"))
	draw_rect(Rect2(c.x - 34.0, c.y - 40.0, 68.0, 80.0), Color("35342c"))
	for plane in 4:
		var py := c.y - 34.0 + float(plane) * 18.0
		draw_rect(Rect2(c.x - 30.0, py, 60.0, 14.0),
			Color("2d3e45") if plane % 2 == 0 else Color("35474f"))
		for row in 2:
			for dot in 7:
				var p := Vector2(c.x - 26.0 + float(dot) * 8.0, py + 4.0 + float(row) * 5.0)
				var lit := _room.power_on and _room.memory_unlocked and sin(_room.memory_phase * 2.6 + float(plane) + float(dot)) > 0.35
				draw_circle(p, 1.1, Color("f0c078") if lit else Color("8a6a45"))
		draw_line(Vector2(c.x - 30.0, py + 7.0), Vector2(c.x + 30.0, py + 7.0),
			Color(0.70, 0.55, 0.35, 0.22), 1.0)
	draw_line(Vector2(c.x - 36.0, c.y - 40.0), Vector2(c.x - 36.0, c.y + 40.0), Color("5a4a37"), 2.0)
	draw_line(Vector2(c.x + 36.0, c.y - 40.0), Vector2(c.x + 36.0, c.y + 40.0), Color("5a4a37"), 2.0)
	draw_circle(c, 3.0, Color("2c2118"))
	if not _room.memory_unlocked:
		# 运输锁横在磁芯机柜正面，锁销在左侧；铁条两端都不出柜框。
		draw_line(Vector2(724.0, 420.0), Vector2(808.0, 420.0), Color("6f6c64"), 10.0)
		draw_line(Vector2(726.0, 417.0), Vector2(806.0, 417.0), Color("a9a394"), 2.0)
		if _room.targets.has("memory"):
			draw_circle(MEMORY_PIN, 6.0, Color("c69b5e"))
		draw_circle(Vector2(808.0, 420.0), 4.0, Color("5c4a35"))
		_text(Vector2(748.0, 370.0), "运输锁", 12, Color("e6c08a"))
	elif _room.bar_fall < 1.0:
		var y := 420.0 + _room.bar_fall * 120.0
		var xf := Transform2D(_room.bar_fall * 0.35, Vector2(724.0, y))
		var corners := PackedVector2Array([
			xf * Vector2(0.0, -5.0), xf * Vector2(84.0, -5.0),
			xf * Vector2(84.0, 5.0), xf * Vector2(0.0, 5.0),
		])
		draw_colored_polygon(corners, Color("6f6c64"))
		draw_line(xf * Vector2(2.0, -2.0), xf * Vector2(82.0, -2.0), Color("a9a394"), 2.0)


func _draw_fan() -> void:
	var center := Vector2(135.0, 270.0)
	draw_line(Vector2(34.0, 270.0), Vector2(72.0, 270.0), Color("4e463a"), 8.0)
	draw_rect(Rect2(66.0, 246.0, 12.0, 48.0), Color("5a5041"))
	draw_circle(center, 64.0, Color(0.38, 0.34, 0.27, 0.22))
	for i in 10:
		var a := float(i) / 10.0 * TAU
		draw_line(center + Vector2.from_angle(a) * 10.0, center + Vector2.from_angle(a) * 62.0,
			Color(0.62, 0.56, 0.45, 0.45), 1.2)
	if _room.fan_on:
		draw_circle(center, 57.0, Color(0.85, 0.76, 0.58, 0.07))
	for i in 3:
		var a := _room.blade_angle + float(i) * TAU / 3.0
		var p0 := center + Vector2.from_angle(a) * 8.0
		var p1 := center + Vector2.from_angle(a + 0.48) * 52.0
		var p2 := center + Vector2.from_angle(a + 0.92) * 20.0
		draw_colored_polygon(PackedVector2Array([p0, p1, p2]), Color("b8a078"))
	draw_circle(center, 10.0, Color("2c251d"))
	draw_circle(center, 4.0, Color("c9a55f"))
	draw_arc(center, 62.0, 0.0, TAU, 40, Color("6d6352"), 5.0, true)
	draw_arc(center, 58.0, 0.0, TAU, 40, Color(0.42, 0.38, 0.30, 0.55), 1.5, true)
	draw_circle(Vector2(88.0, 315.0), 4.0, Color("2a221a"))
	if _room.fan_on:
		draw_circle(Vector2(88.0, 315.0), 2.4, Color("9fe08a"))
		for i in 4:
			var y := 230.0 + float(i) * 26.0
			var x0 := 208.0 + fmod(_room.elapsed * 90.0 + float(i) * 37.0, 40.0)
			draw_line(Vector2(x0, y), Vector2(x0 + 42.0, y - 3.0), Color(0.78, 0.82, 0.74, 0.20), 2.0)
	var cord_end := Vector2(180.0, 382.0)
	draw_line(Vector2(165.0, 332.0), cord_end, Color("5c4630"), 2.0)
	if _room.targets.has("fan"):
		draw_line(Vector2(180.0, 378.0), Vector2(180.0, FAN_PIN.y + 10.0), Color("8a5a32"), 10.0)
		draw_line(Vector2(178.0, FAN_PIN.y - 4.0), Vector2(182.0, FAN_PIN.y + 4.0), Color("b8402e"), 3.0)
	else:
		draw_circle(cord_end, 3.0, Color("8a5a32"))


func _draw_power() -> void:
	var board := Rect2(940.0, 220.0, 160.0, 200.0)
	draw_rect(board, Color("3b2b1d"))
	draw_rect(board.grow(-5.0), Color("523a25"))
	draw_rect(Rect2(948.0, 228.0, 144.0, 184.0), Color("46311f"), false, 2.0)
	for corner in [Vector2(956.0, 236.0), Vector2(1084.0, 236.0), Vector2(956.0, 404.0), Vector2(1084.0, 404.0)]:
		draw_circle(corner, 6.0, Color("d9c9a8"))
		draw_circle(corner, 3.0, Color("8a6b45"))
	draw_rect(Rect2(952.0, 234.0, 46.0, 18.0), Color("b99b6b"))
	_text(Vector2(956.0, 248.0), "总闸", 13, Color("3a2415"))

	var meter := Vector2(1060.0, 265.0)
	draw_circle(meter, 22.0, Color("211c17"))
	draw_circle(meter, 18.0, Color("d9c9a7"))
	var needle := -0.82 if not _room.power_on else -0.82 + 1.2 * minf(1.0, _room.switch_progress) \
		+ sin(_room.elapsed * 9.0) * 0.02
	draw_line(meter, meter + Vector2.from_angle(needle) * 14.0, Color("7a3225"), 2.0)
	draw_circle(meter, 3.0, Color("3a291b"))
	draw_arc(meter, 20.0, 0.0, TAU, 24, Color("8a6b45"), 2.0, true)

	var fuse := Rect2(1055.0, 330.0, 10.0, 34.0)
	draw_rect(fuse.grow(3.0), Color("2a211b"))
	draw_rect(fuse, Color("d6c49c") if not _room.power_failed else Color("4a3326"))
	draw_line(Vector2(1060.0, 334.0), Vector2(1060.0, 360.0),
		Color("8a3a28") if not _room.power_failed else Color("1b1410"), 2.0)
	if _room.power_on:
		draw_rect(fuse, Color(1.0, 0.62, 0.30, 0.45))
	_text(Vector2(1036.0, 384.0), "保险", 12, Color("d8c7a8"))

	var pivot := Vector2(990.0, 330.0)
	var off_angle := PI / 2.0
	var on_angle := -PI / 2.0 - 0.50
	var angle := lerp_angle(off_angle, on_angle, _room.switch_progress)
	var tip := pivot + Vector2.from_angle(angle) * 75.0
	var contact := pivot + Vector2.from_angle(on_angle) * 75.0
	draw_line(pivot, contact, Color("2a2018"), 8.0)
	draw_line(pivot, contact, Color("8a6b45"), 3.0)
	draw_circle(contact, 8.0, Color("c9a55f"))
	draw_circle(contact, 4.0, Color("5a4025"))
	draw_line(pivot, tip, Color("2b1d13"), 14.0)
	draw_line(pivot, tip, Color("c79a5e"), 9.0)
	draw_line(pivot + Vector2(0.0, 14.0), tip, Color("9f7445"), 4.0)
	draw_circle(pivot, 9.0, Color("6b5639"))
	draw_circle(pivot, 4.0, Color("d8b27a"))
	draw_circle(tip, 6.0, Color("d8b27a"))
	if _room.targets.has("power"):
		draw_circle(POWER_HANDLE, 8.0, Color("c69b5e"))
		draw_circle(POWER_HANDLE, 3.0, Color("f0d4a2"))
	if _room.spark > 0.0:
		var s := _room.spark
		for i in 5:
			var a := float(i) / 5.0 * TAU + 0.4
			draw_line(contact, contact + Vector2.from_angle(a) * (10.0 + 14.0 * s),
				Color(1.0, 0.82, 0.42, s), 2.0)
		draw_circle(contact, 8.0 + 10.0 * s, Color(1.0, 0.72, 0.30, 0.25 * s))
	if _room.power_failed:
		draw_circle(contact, 20.0, Color(0.85, 0.15, 0.06, 0.20 * _room.failure_flash))
	draw_line(Vector2(990.0, 420.0), Vector2(1002.0, 430.0), Color("1b1310"), 4.0)
	draw_line(Vector2(1002.0, 430.0), Vector2(1002.0, 590.0), Color("1b1310"), 4.0)
	draw_line(Vector2(1002.0, 590.0), Vector2(990.0, 590.0), Color("1b1310"), 4.0)
	draw_line(Vector2(1040.0, 420.0), Vector2(1070.0, 430.0), Color("1b1310"), 4.0)


func _draw_tape() -> void:
	var top := Rect2(975.0, 500.0, 250.0, 16.0)
	draw_rect(top, Color("4f3826"))
	draw_rect(Rect2(975.0, 500.0, 250.0, 3.0), Color("8a633c"))
	draw_line(Vector2(990.0, 516.0), Vector2(990.0, 620.0), Color("3a291c"), 8.0)
	draw_line(Vector2(1210.0, 516.0), Vector2(1210.0, 620.0), Color("3a291c"), 8.0)
	draw_line(Vector2(990.0, 590.0), Vector2(1210.0, 590.0), Color("3a291c"), 5.0)
	var box := Rect2(1020.0, 430.0, 140.0, 70.0)
	draw_rect(box, Color("302c25"))
	draw_rect(box.grow(-4.0), Color("474238"))
	draw_rect(Rect2(1032.0, 440.0, 116.0, 50.0), Color("191612"))
	draw_rect(Rect2(1024.0, 508.0, 132.0, 16.0), Color("b99b6b"))
	_text(Vector2(1030.0, 520.0), "发报机", 12, Color("3a2415"))

	var left := Vector2(1030.0, 455.0)
	var right := Vector2(1150.0, 455.0)
	_draw_spool(left, 21.0, _room.tape_feed * 12.0)
	_draw_spool(right, 21.0, _room.tape_feed * 12.0)
	var tape := PackedVector2Array([
		Vector2(1030.0, 477.0), Vector2(1055.0, 470.0), Vector2(1128.0, 470.0), Vector2(1150.0, 477.0),
	])
	draw_polyline(tape, Color("d8c49a"), 4.0, true)
	for i in 18:
		var t := fmod(float(i) / 18.0 + _room.tape_feed * 0.22, 1.0)
		draw_circle(_tape_point(t), 1.3, Color("5a432b"))

	var pivot := Vector2(1010.0, 500.0)
	var lever_angle := 0.9 if _room.tape_running else 0.0
	var tip := pivot + Vector2.from_angle(PI / 2.0 - lever_angle) * 46.0
	draw_line(pivot, tip, Color("2b1d13"), 9.0)
	draw_line(pivot, tip, Color("c79a5e"), 5.0)
	draw_circle(pivot, 5.0, Color("6b5639"))
	if _room.targets.has("tape"):
		draw_circle(TAPE_LEVER, 7.0, Color("d8b27a"))
		if _room.power_on:
			draw_circle(Vector2(1024.0, 522.0), 4.0, Color("9fe08a"))
			_text(Vector2(1020.0, 570.0), "送带", 12, Color("d8c7a8"))
		else:
			draw_line(Vector2(1000.0, 540.0), Vector2(1020.0, 540.0), Color("b8402e"), 3.0)
			_text(Vector2(1000.0, 570.0), "锁", 13, Color("e08a6a"))
	if _room.tape_running:
		draw_circle(left, 4.0, Color("9fe08a"))
		draw_circle(right, 4.0, Color("9fe08a"))


func _draw_spool(center: Vector2, radius: float, spin: float) -> void:
	draw_circle(center, radius, Color("3b342a"))
	draw_circle(center, radius - 3.0, Color("8a6f4b"))
	draw_circle(center, radius - 8.0, Color("302a22"))
	for i in 4:
		var a := spin + float(i) * PI / 2.0
		draw_line(center + Vector2.from_angle(a) * 4.0, center + Vector2.from_angle(a) * (radius - 9.0),
			Color("5a432b"), 2.0)
	draw_circle(center, 3.0, Color("c9a55f"))


func _tape_point(t: float) -> Vector2:
	if t < 0.25:
		return Vector2(1030.0, 477.0).lerp(Vector2(1055.0, 470.0), t / 0.25)
	if t < 0.75:
		return Vector2(1055.0, 470.0).lerp(Vector2(1128.0, 470.0), (t - 0.25) / 0.50)
	return Vector2(1128.0, 470.0).lerp(Vector2(1150.0, 477.0), (t - 0.75) / 0.25)


func _draw_sling() -> void:
	var foot := Vector2(250.0, 610.0)
	var fork_left := Vector2(224.0, 430.0)
	var fork_right := Vector2(276.0, 432.0)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(250.0, 614.0), Vector2(38.0, 6.0))
	draw_polyline(PackedVector2Array([fork_left, Vector2(250.0, 455.0), foot]), Color("65432b"), 14.0, true)
	draw_line(Vector2(250.0, 455.0), fork_right, Color("65432b"), 12.0, true)
	draw_polyline(PackedVector2Array([
		fork_left + Vector2(2.0, 3.0), Vector2(250.0, 458.0), foot + Vector2(2.0, -1.0),
	]), Color("ae7a4c"), 4.0, true)
	draw_polyline(PackedVector2Array([fork_left, cup, fork_right]), Color("793f2b"), 5.0, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		_draw_nut(cup)


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.20, 0.12, 0.08, 0.22))


func _draw_nut(center: Vector2) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var angle := float(i) * TAU / 6.0 + PI / 6.0
		outer.append(center + Vector2.from_angle(angle) * Room.PROJECTILE_R)
		inner.append(center + Vector2.from_angle(angle) * 11.4)
	draw_colored_polygon(outer, Color("4f5452"))
	draw_colored_polygon(inner, Color("858b86"))
	draw_circle(center, 5.4, Color("2a2e2c"))
	draw_line(center + Vector2(-9.0, -4.0), center + Vector2(5.0, -11.0), Color(0.82, 0.85, 0.80, 0.70), 1.4)
	draw_line(center + Vector2(9.0, 4.0), center + Vector2(-5.0, 11.0), Color(0.30, 0.33, 0.31, 0.60), 1.2)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
