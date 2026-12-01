extends Control

const Room = preload("./print_shop.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const PLATE_LOCK := Room.PLATE_LOCK
const INK_CRANK := Room.INK_CRANK
const FEED_LEVER := Room.FEED_LEVER
const PRESS_HANDLE := Room.PRESS_HANDLE

const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := Room.SHOT_TIMEOUT
const RESULT_DELAY := 0.9
const PRINT_DELAY := 2.2
const GRAB_RADIUS := 46.0

enum ShotState { READY, AIMING, ACTIVE, ENDING, FINISHED }

var _state := ShotState.READY
var _remaining := 4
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

@onready var _room: Room = $PrintShop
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
	_show_toast("先锁印版，再上墨；纸送到压印口，最后拉压印柄", 3.2)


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
		var failure := str(hit.get("failure", "印张废了"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_wood")
		_show_toast(failure, 2.8)
		_update_status()
		return
	match target:
		"plate":
			Sfx.play("click")
			_show_toast("印版锁死了，字盘不会跑位", 2.4)
		"ink":
			Sfx.play("paper")
			_show_toast("墨辊吃上墨了", 2.2)
		"feed":
			Sfx.play("paper")
			_show_toast("纸送到压印口了", 2.2)
		"press":
			Sfx.play("break_stone")
			_show_toast("压印合上了 · 等创刊号出来", 2.4)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = PRINT_DELAY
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
		_status.text = "创刊号已付印"
	elif _room.press_failed:
		_status.text = "压印卡住 · 印张报废"
	elif _room.feed_failed:
		_status.text = "送纸歪了 · 印张报废"
	else:
		_status.text = "机会用尽 · 创刊号未付印"
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "空铅  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先锁印版，再上墨"
	if _state == ShotState.FINISHED:
		return
	if _room.print_done:
		text = "创刊号已付印"
	elif _room.printing:
		text = "压印合上了 · 等创刊号出来"
	elif _room.press_failed:
		text = "压印卡住 · 印张报废"
	elif _room.feed_failed:
		text = "送纸歪了 · 印张报废"
	elif not _room.plate_locked and not _room.inked:
		text = "先锁印版，再上墨"
	elif not _room.plate_locked:
		text = "墨已上 · 锁印版"
	elif not _room.inked:
		text = "印版已锁 · 上墨"
	elif not _room.paper_fed:
		text = "版墨齐了 · 送纸"
	else:
		text = "纸已送到 · 拉压印柄"
	if _status.text != text:
		_status.text = text
	var warn := _room.press_failed or _room.feed_failed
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("120c08"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_wall()
	_draw_window()
	_draw_clock()
	_draw_proof()
	_draw_lamp()
	_draw_type_cases()
	_draw_bench()
	_draw_press()
	_draw_delivery()
	_draw_targets()
	_draw_sling()
	_draw_effects()

	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.2, Color(0.31, 0.19, 0.12, 0.34), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 3.0, Color("fff0c6"), true, -1.0, true)
		if not _aim.is_empty():
			draw_arc(_aim[_aim.size() - 1], 8.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.52, 0.9), 2.0, true)

	if _state == ShotState.ACTIVE or _state == ShotState.ENDING:
		for point in _trail:
			draw_circle(point, 2.0, Color(0.51, 0.26, 0.17, 0.30))
		if is_instance_valid(_projectile):
			_draw_lead(_projectile.position)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.045, 0.032, 0.022, 0.92))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.66, 0.49, 0.28, 0.55), 1.5)


func _draw_wall() -> void:
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 620.0), Color("251a12"))
	for x in range(0, 1281, 84):
		draw_line(Vector2(float(x), 72.0), Vector2(float(x), 474.0), Color(0.08, 0.052, 0.034, 0.35), 2.0)
		draw_line(Vector2(float(x) + 3.0, 72.0), Vector2(float(x) + 3.0, 474.0),
			Color(0.25, 0.17, 0.11, 0.10), 1.0)
	draw_rect(Rect2(0.0, 474.0, SIZE.x, 146.0), Color("2e2015"))
	for x in range(0, 1281, 48):
		draw_line(Vector2(float(x), 474.0), Vector2(float(x), 620.0), Color(0.09, 0.06, 0.04, 0.45), 1.2)
	draw_rect(Rect2(0.0, 468.0, SIZE.x, 8.0), Color("442e1d"))
	draw_rect(Rect2(0.0, 468.0, SIZE.x, 2.0), Color("6b4b2d"))
	draw_rect(Rect2(0.0, 612.0, SIZE.x, 8.0), Color("140d08"))

	draw_rect(Rect2(0.0, 620.0, SIZE.x, 100.0), Color("19110c"))
	for y in [648.0, 678.0, 708.0]:
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.09, 0.06, 0.04, 0.55), 1.4)
	for x in range(-40, 1320, 92):
		draw_line(Vector2(float(x), 620.0), Vector2(float(x) + 34.0, 720.0),
			Color(0.08, 0.055, 0.035, 0.30), 1.0)
	for scrap in [Rect2(64.0, 646.0, 26.0, 10.0), Rect2(206.0, 682.0, 18.0, 7.0),
			Rect2(1180.0, 664.0, 24.0, 9.0), Rect2(1218.0, 700.0, 16.0, 6.0)]:
		draw_rect(scrap, Color("cfc0a0").lerp(Color("2a1c13"), 0.35))
	# 靠墙的一摞旧报
	draw_rect(Rect2(28.0, 586.0, 74.0, 8.0), Color("3a291c"))
	for i in 4:
		draw_rect(Rect2(30.0 + float(i), 578.0 - float(i) * 4.0, 70.0, 4.0),
			Color("cfc0a0").lerp(Color("6a5238"), 0.25 + float(i) * 0.08))


func _draw_window() -> void:
	var outer := Rect2(42.0, 130.0, 152.0, 212.0)
	draw_rect(outer.grow(7.0), Color(0.02, 0.015, 0.01, 0.55))
	draw_rect(outer, Color("3e2b1c"))
	draw_rect(outer.grow(-9.0), Color("0e1822"))
	for i in 10:
		var t := float(i) / 9.0
		draw_rect(Rect2(outer.position.x + 9.0, outer.position.y + 9.0 + t * 194.0,
			outer.size.x - 18.0, 194.0 / 9.0 + 1.0), Color("0d1620").lerp(Color("233040"), t))
	var moon := Vector2(160.0, 176.0)
	draw_circle(moon, 15.0, Color(0.95, 0.90, 0.74, 0.10))
	draw_circle(moon, 11.0, Color("e8dcc0"))
	draw_circle(moon + Vector2(4.0, -3.0), 10.0, Color("1a2838"))
	var window_stars := [
		Vector2(62.0, 158.0), Vector2(88.0, 192.0), Vector2(104.0, 150.0),
		Vector2(142.0, 280.0), Vector2(174.0, 230.0), Vector2(74.0, 260.0),
	]
	for i in window_stars.size():
		var twinkle := 0.45 + 0.20 * sin(_room.elapsed * 1.2 + float(i))
		draw_circle(window_stars[i], 1.1, Color(0.92, 0.88, 0.74, twinkle))
	draw_rect(Rect2(115.0, 139.0, 4.0, 194.0), Color("2e2015"))
	draw_rect(Rect2(51.0, 233.0, 134.0, 4.0), Color("2e2015"))
	draw_rect(Rect2(34.0, 336.0, 168.0, 10.0), Color("4a3321"))
	draw_rect(Rect2(34.0, 336.0, 168.0, 3.0), Color("755234"))
	# 两侧窗帘
	draw_colored_polygon(PackedVector2Array([
		Vector2(32.0, 126.0), Vector2(58.0, 132.0), Vector2(52.0, 342.0), Vector2(28.0, 348.0),
	]), Color("4a2420"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(198.0, 126.0), Vector2(176.0, 132.0), Vector2(182.0, 342.0), Vector2(202.0, 348.0),
	]), Color("4a2420"))
	draw_line(Vector2(44.0, 140.0), Vector2(38.0, 340.0), Color(0.12, 0.06, 0.05, 0.55), 1.4)
	draw_line(Vector2(188.0, 140.0), Vector2(192.0, 340.0), Color(0.12, 0.06, 0.05, 0.55), 1.4)


func _draw_clock() -> void:
	var center := Vector2(606.0, 210.0)
	draw_circle(center, 40.0, Color(0.03, 0.02, 0.015, 0.50))
	draw_circle(center, 37.0, Color("3a281a"))
	draw_circle(center, 32.0, Color("e8dcc0"))
	draw_circle(center, 30.0, Color("efe5cd"))
	for i in 12:
		var angle := -PI / 2.0 + float(i) * TAU / 12.0
		draw_line(center + Vector2.from_angle(angle) * 23.0, center + Vector2.from_angle(angle) * 27.0,
			Color("5a4630"), 1.4)
	var hour_angle := -PI / 2.0 + (11.0 + 40.0 / 60.0) / 12.0 * TAU
	var minute_angle := -PI / 2.0 + 40.0 / 60.0 * TAU
	draw_line(center, center + Vector2.from_angle(hour_angle) * 15.0, Color("3a2a1a"), 3.2)
	draw_line(center, center + Vector2.from_angle(hour_angle) * 15.0, Color("5a4228"), 1.2)
	draw_line(center, center + Vector2.from_angle(minute_angle) * 24.0, Color("3a2a1a"), 1.8)
	draw_line(center, center + Vector2.from_angle(2.0) * 20.0, Color("8a3225"), 0.8)
	draw_circle(center, 2.6, Color("8a3225"))
	_text(Vector2(590.0, 264.0), "夜", 12, Color("b99c70"))


func _draw_proof() -> void:
	var paper := Rect2(900.0, 142.0, 190.0, 148.0)
	draw_rect(Rect2(paper.position + Vector2(6.0, 6.0), paper.size), Color(0.02, 0.015, 0.01, 0.28))
	draw_rect(paper, Color("e6d7b8"))
	draw_rect(paper.grow(-3.0), Color("efe2c6"))
	draw_rect(Rect2(908.0, 150.0, 174.0, 25.0), Color("a83828"))
	_text(Vector2(918.0, 169.0), "中大校刊", 16, Color("f4e6c8"))
	_text(Vector2(1042.0, 167.0), "创刊", 9, Color("f0d6ae"))
	draw_line(Vector2(910.0, 182.0), Vector2(1080.0, 182.0), Color("a83828"), 1.2)
	for i in 7:
		var y := 192.0 + float(i) * 8.0
		draw_line(Vector2(912.0, y), Vector2(1040.0 - float(i % 3) * 18.0, y),
			Color(0.20, 0.16, 0.12, 0.55), 1.2)
	for i in 5:
		var y := 192.0 + float(i) * 8.0
		draw_line(Vector2(1048.0, y), Vector2(1074.0, y), Color(0.20, 0.16, 0.12, 0.40), 1.1)
	draw_rect(Rect2(912.0, 246.0, 64.0, 24.0), Color("d8c8a8"))
	for i in 3:
		draw_line(Vector2(916.0, 252.0 + float(i) * 5.0), Vector2(970.0, 252.0 + float(i) * 5.0),
			Color(0.28, 0.22, 0.16, 0.45), 0.9)
	draw_circle(Vector2(1050.0, 256.0), 13.0, Color("a83828"))
	_text(Vector2(1043.0, 261.0), "创刊", 8, Color("f4dcc0"))
	draw_circle(Vector2(995.0, 136.0), 3.2, Color("7a2a20"))
	draw_line(Vector2(995.0, 136.0), Vector2(994.0, 142.0), Color("5a2018"), 1.2)
	_text(Vector2(916.0, 285.0), "九月二十七日 · 创刊号", 9, Color("6b4c2e"))
	if _room.print_done:
		draw_line(Vector2(1046.0, 238.0), Vector2(1078.0, 268.0), Color("a83828"), 2.0)
		draw_line(Vector2(1078.0, 238.0), Vector2(1046.0, 268.0), Color("a83828"), 2.0)
		_text(Vector2(1032.0, 285.0), "已付印", 10, Color("a83828"))


func _draw_lamp() -> void:
	draw_line(Vector2(848.0, 72.0), Vector2(848.0, 104.0), Color("17110c"), 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(814.0, 106.0), Vector2(882.0, 106.0), Vector2(870.0, 134.0), Vector2(826.0, 134.0),
	]), Color("34443c"))
	draw_rect(Rect2(826.0, 132.0, 44.0, 4.0), Color("54645a"))
	draw_circle(Vector2(848.0, 142.0), 7.0, Color("ffe1a0"))
	for k in 3:
		draw_circle(Vector2(848.0, 142.0), 14.0 + float(k) * 10.0,
			Color(1.0, 0.78, 0.44, 0.045))
	draw_colored_polygon(PackedVector2Array([
		Vector2(820.0, 146.0), Vector2(876.0, 146.0), Vector2(1050.0, 620.0), Vector2(620.0, 620.0),
	]), Color(1.0, 0.72, 0.38, 0.045))
	draw_colored_polygon(PackedVector2Array([
		Vector2(832.0, 146.0), Vector2(864.0, 146.0), Vector2(960.0, 620.0), Vector2(700.0, 620.0),
	]), Color(1.0, 0.72, 0.38, 0.035))


func _draw_type_cases() -> void:
	draw_rect(Rect2(306.0, 288.0, 274.0, 204.0), Color(0.02, 0.015, 0.01, 0.28))
	draw_rect(Rect2(300.0, 276.0, 274.0, 206.0), Color("3c2a1b"))
	draw_rect(Rect2(304.0, 280.0, 266.0, 198.0), Color("4b3523"))
	draw_rect(Rect2(294.0, 268.0, 286.0, 10.0), Color("5c422b"))
	draw_rect(Rect2(294.0, 268.0, 286.0, 3.0), Color("8a6642"))

	# 字架顶上的校样与墨瓶
	draw_rect(Rect2(316.0, 250.0, 66.0, 18.0), Color("d8c8a8"))
	draw_rect(Rect2(318.0, 252.0, 62.0, 3.0), Color("b8a888"))
	for i in 3:
		draw_line(Vector2(320.0, 258.0 + float(i) * 3.0), Vector2(376.0, 258.0 + float(i) * 3.0),
			Color(0.35, 0.28, 0.20, 0.35), 0.7)
	draw_rect(Rect2(500.0, 244.0, 16.0, 24.0), Color("1d1b17"))
	draw_rect(Rect2(504.0, 236.0, 8.0, 10.0), Color("2a2721"))
	draw_rect(Rect2(502.0, 240.0, 12.0, 3.0), Color("6b5639"))

	var labels := ["宋体", "黑体", "字号", "标点", "西文", "数字"]
	for row in 2:
		for col in 3:
			var tray := Rect2(310.0 + float(col) * 86.0, 290.0 + float(row) * 86.0, 78.0, 76.0)
			draw_rect(tray, Color("241a11"))
			draw_rect(tray.grow(-3.0), Color("6b4c2e"))
			draw_rect(Rect2(tray.position.x + 4.0, tray.position.y + 4.0, 70.0, 12.0), Color("3a2819"))
			_text(Vector2(tray.position.x + 7.0, tray.position.y + 13.0),
				labels[row * 3 + col], 8, Color("e0c89c"))
			for gy in 3:
				for gx in 3:
					var cell := Rect2(tray.position.x + 5.0 + float(gx) * 23.0,
						tray.position.y + 19.0 + float(gy) * 17.0, 21.0, 15.0)
					draw_rect(cell, Color("3a2819"))
					draw_rect(cell.grow(-2.0), Color("503a25"))
					if (row * 9 + gy * 3 + gx) % 3 != 0:
						draw_rect(Rect2(cell.position.x + 3.0, cell.position.y + 3.0, 8.0, 4.0),
							Color("b8ab8c").lerp(Color("6b5a40"), 0.30))
						draw_rect(Rect2(cell.position.x + 4.0, cell.position.y + 8.0, 6.0, 3.0),
							Color("8c7d62").lerp(Color("4a3a26"), 0.35))
	draw_rect(Rect2(302.0, 470.0, 270.0, 8.0), Color("2c1f14"))
	_text(Vector2(314.0, 500.0), "铅字架", 11, Color("b99c70"))


func _draw_bench() -> void:
	draw_rect(Rect2(282.0, 500.0, 310.0, 14.0), Color("5a3e25"))
	draw_rect(Rect2(282.0, 500.0, 310.0, 3.0), Color("8a633c"))
	draw_rect(Rect2(286.0, 514.0, 302.0, 8.0), Color("422c1b"))
	for x in [296.0, 570.0]:
		draw_line(Vector2(x, 522.0), Vector2(x, 620.0), Color("3a2819"), 7.0)
	draw_line(Vector2(300.0, 566.0), Vector2(566.0, 566.0), Color("3a2819"), 3.0)
	# 排字手托与铅字
	draw_rect(Rect2(314.0, 516.0, 148.0, 20.0), Color("2a2b25"))
	draw_rect(Rect2(318.0, 518.0, 140.0, 16.0), Color("6b6a5c"))
	for row in 2:
		for col in 7:
			draw_rect(Rect2(320.0 + float(col) * 19.0, 519.0 + float(row) * 7.0, 17.0, 6.0),
				Color("c8bda2").lerp(Color("5a5140"), float((row + col) % 3) * 0.20))
	# 墨罐
	draw_rect(Rect2(506.0, 508.0, 28.0, 16.0), Color("22221e"))
	draw_rect(Rect2(506.0, 508.0, 28.0, 3.0), Color("55564c"))
	draw_circle(Vector2(520.0, 508.0), 3.0, Color("8a6a42"))
	# 白纸与抹布
	draw_rect(Rect2(330.0, 546.0, 86.0, 18.0), Color("d8c8a8"))
	draw_rect(Rect2(332.0, 548.0, 82.0, 3.0), Color("b8a888"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(472.0, 556.0), Vector2(506.0, 548.0), Vector2(516.0, 564.0), Vector2(482.0, 570.0),
	]), Color("7a5a42"))
	draw_line(Vector2(480.0, 558.0), Vector2(506.0, 556.0), Color(0.22, 0.14, 0.10, 0.5), 1.0)


func _draw_press() -> void:
	var base := Rect2(646.0, 552.0, 518.0, 68.0)
	draw_rect(Rect2(638.0, 612.0, 534.0, 12.0), Color(0.02, 0.015, 0.01, 0.30))
	draw_rect(base, Color("2b2d29"))
	draw_rect(Rect2(base.position.x + 4.0, base.position.y + 4.0, base.size.x - 8.0, base.size.y - 8.0),
		Color("3a3c36"))
	draw_rect(Rect2(base.position.x, base.position.y, base.size.x, 4.0), Color("5a5c50"))
	for x in [664.0, 1128.0]:
		draw_rect(Rect2(x, 610.0, 30.0, 10.0), Color("1a1b18"))

	# 两侧立柱与横梁
	for x in [660.0, 1078.0]:
		draw_rect(Rect2(x, 318.0, 42.0, 236.0), Color("2a2c27"))
		draw_rect(Rect2(x + 4.0, 322.0, 34.0, 228.0), Color("474a42"))
		draw_line(Vector2(x + 7.0, 326.0), Vector2(x + 7.0, 546.0), Color("66695c"), 1.4)
		for y in [330.0, 544.0]:
			draw_circle(Vector2(x + 10.0, y), 2.2, Color("8a8c7a"))
			draw_circle(Vector2(x + 32.0, y), 2.2, Color("8a8c7a"))
	draw_rect(Rect2(660.0, 304.0, 460.0, 28.0), Color("2a2c27"))
	draw_rect(Rect2(660.0, 304.0, 460.0, 4.0), Color("5e6052"))
	draw_rect(Rect2(790.0, 310.0, 200.0, 17.0), Color("20221e"))
	_text(Vector2(858.0, 323.0), "排字房 · 印刷机", 10, Color("cbbd98"))

	# 印版与版框
	draw_rect(Rect2(760.0, 500.0, 210.0, 38.0), Color("262822"))
	draw_rect(Rect2(760.0, 500.0, 210.0, 5.0), Color("585a4e"))
	draw_rect(Rect2(780.0, 486.0, 170.0, 18.0), Color("24261f"))
	draw_rect(Rect2(786.0, 490.0, 158.0, 10.0), Color("8a8676") if _room.inked else Color("6e6b5d"))
	for i in 9:
		draw_line(Vector2(792.0 + float(i) * 17.0, 491.0), Vector2(792.0 + float(i) * 17.0, 499.0),
			Color(0.18, 0.16, 0.12, 0.55), 0.9)
	if _room.inked:
		draw_rect(Rect2(786.0, 490.0, 158.0, 10.0), Color(0.06, 0.05, 0.04, 0.45))
		draw_line(Vector2(790.0, 493.0), Vector2(938.0, 493.0), Color(0.55, 0.52, 0.44, 0.25), 1.0)
	if _room.paper_fed:
		draw_rect(Rect2(786.0, 484.0, 158.0, 8.0), Color("e5d6b8"))
		draw_line(Vector2(790.0, 485.0), Vector2(940.0, 485.0), Color("f4e8ce"), 1.0)
	if _room.plate_locked:
		draw_rect(Rect2(780.0, 486.0, 170.0, 3.0), Color("7d9a62"))
		draw_circle(Vector2(700.0, 527.0), 2.6, Color("9fe08a"))

	# 压印板导轨与压印板
	for x in [766.0, 960.0]:
		draw_rect(Rect2(x, 386.0, 4.0, 124.0), Color("6a6d60"))
	var platen_y := 392.0 + _room.platen * 86.0
	draw_rect(Rect2(758.0, platen_y - 4.0, 214.0, 8.0), Color("20221d"))
	draw_rect(Rect2(764.0, platen_y, 202.0, 30.0), Color("3d403a"))
	draw_rect(Rect2(770.0, platen_y + 4.0, 190.0, 22.0), Color("56594f"))
	draw_rect(Rect2(774.0, platen_y + 24.0, 182.0, 5.0), Color("22241f"))
	for x in [786.0, 946.0]:
		draw_circle(Vector2(x, platen_y + 8.0), 2.0, Color("7a7c6c"))

	# 墨辊
	var roller_color := Color("181714") if _room.inked else Color("5e5a50")
	draw_line(Vector2(775.0, 359.0), Vector2(930.0, 359.0), Color("77796a"), 2.0)
	draw_rect(Rect2(792.0, 348.0, 122.0, 22.0), Color("23231f"))
	draw_rect(Rect2(796.0, 351.0, 114.0, 16.0), roller_color)
	draw_circle(Vector2(792.0, 359.0), 11.0, Color("2b2b25"))
	draw_circle(Vector2(914.0, 359.0), 11.0, Color("2b2b25"))
	draw_circle(Vector2(792.0, 359.0), 8.0, roller_color)
	draw_circle(Vector2(914.0, 359.0), 8.0, roller_color)
	if _room.inked:
		draw_line(Vector2(800.0, 353.0), Vector2(906.0, 353.0), Color(0.62, 0.58, 0.48, 0.36), 1.2)
	draw_line(Vector2(830.0, 359.0), Vector2(830.0, 388.0), Color("3a3a32"), 3.0)
	draw_circle(Vector2(830.0, 390.0), 7.0, Color("4a2c18"))
	draw_circle(Vector2(830.0, 390.0), 5.0, Color("b38753"))
	if _room.inked:
		draw_circle(Vector2(830.0, 390.0), 9.0, Color(0.42, 0.78, 0.42, 0.10))

	# 印版锁
	draw_rect(Rect2(682.0, 514.0, 104.0, 8.0), Color("3a3c34"))
	draw_line(Vector2(684.0, 516.0), Vector2(784.0, 516.0), Color("7a7c6c"), 1.4)
	draw_rect(Rect2(698.0, 500.0, 4.0, 14.0), Color("2a2c26"))
	var handle_angle := -0.28 - _room.plate_lock * 0.95
	var handle_mid := Vector2(700.0, 500.0)
	draw_line(handle_mid - Vector2.from_angle(handle_angle) * 14.0,
		handle_mid + Vector2.from_angle(handle_angle) * 14.0, Color("2a2c26"), 4.0)
	draw_circle(handle_mid, 5.0, Color("c69b5e"))
	draw_circle(handle_mid + Vector2(-1.0, -2.0), 2.0, Color("f0d4a2"))

	# 送纸台与送纸柄
	draw_colored_polygon(PackedVector2Array([
		Vector2(742.0, 516.0), Vector2(946.0, 522.0), Vector2(946.0, 540.0), Vector2(742.0, 534.0),
	]), Color("4a3320"))
	draw_line(Vector2(744.0, 518.0), Vector2(944.0, 524.0), Color("7a5a3a"), 1.6)
	for i in 3:
		if not _room.paper_fed or i > 0:
			draw_rect(Rect2(750.0 + float(i), 516.0 - float(i) * 4.0, 86.0, 4.0), Color("d8c8a8"))
	draw_line(Vector2(930.0, 534.0), Vector2(930.0, 538.0), Color("2a2c26"), 5.0)
	draw_circle(Vector2(930.0, 540.0), 7.0, Color("4a2c18"))
	draw_circle(Vector2(930.0, 540.0), 5.0, Color("b38753"))
	draw_line(Vector2(930.0, 538.0), Vector2(852.0, 530.0), Color("2a2c26"), 2.0)
	if _room.paper_fed:
		draw_circle(Vector2(930.0, 552.0), 2.6, Color("9fe08a"))
	if _room.feed_slide > 0.01 and _room.feed_slide < 0.99:
		var sheet_pos := Vector2(792.0, 508.0).lerp(Vector2(865.0, 492.0), _room.feed_slide)
		draw_rect(Rect2(sheet_pos - Vector2(42.0, 5.0), Vector2(84.0, 10.0)), Color("e5d6b8"))

	# 压印手柄
	var pivot := Vector2(1060.0, 470.0)
	draw_rect(Rect2(1052.0, 460.0, 30.0, 20.0), Color("2a2c27"))
	draw_circle(pivot, 5.0, Color("9a7a52"))
	var handle_angle2 := -2.62 - _room.handle_pull * 1.18
	var grip := pivot + Vector2.from_angle(handle_angle2) * 82.0
	draw_line(pivot, grip, Color("1d1f1b"), 10.0)
	draw_line(pivot, grip, Color("7b7d6e"), 4.0)
	draw_circle(grip, 8.0, Color("4a2c18"))
	draw_circle(grip, 6.0, Color("a8733f"))
	draw_circle(grip + Vector2(-1.0, -2.0), 2.2, Color("e0b47a"))
	if _room.printing or _room.print_done:
		draw_circle(grip, 10.0, Color(0.62, 0.82, 0.48, 0.08))

	# 飞轮
	var wheel := Vector2(1140.0, 508.0)
	draw_circle(wheel, 58.0, Color(0.02, 0.015, 0.01, 0.30))
	draw_line(Vector2(1118.0, 508.0), Vector2(1140.0, 508.0), Color("2a2c27"), 10.0)
	draw_circle(wheel, 54.0, Color("24251f"))
	draw_circle(wheel, 50.0, Color("55574c"))
	draw_circle(wheel, 44.0, Color("2c2d27"))
	for i in 6:
		var a := _room.flywheel + float(i) * TAU / 6.0
		draw_line(wheel + Vector2.from_angle(a) * 9.0, wheel + Vector2.from_angle(a) * 43.0,
			Color("9a9c88"), 3.0)
	draw_circle(wheel, 12.0, Color("3a3b33"))
	draw_circle(wheel, 7.0, Color("c9a55f"))
	var crank := wheel + Vector2.from_angle(_room.flywheel + 1.1) * 32.0
	draw_line(crank, pivot, Color("2a2c27"), 3.0)
	draw_circle(crank, 4.0, Color("b8b49c"))
	if _room.printing or _room.print_done:
		for i in 3:
			var a := _room.flywheel + float(i) * TAU / 3.0
			draw_circle(wheel + Vector2.from_angle(a) * 46.0, 1.6,
				Color(0.92, 0.86, 0.68, 0.35))


func _draw_delivery() -> void:
	draw_rect(Rect2(594.0, 608.0, 204.0, 10.0), Color(0.02, 0.015, 0.01, 0.30))
	draw_rect(Rect2(598.0, 566.0, 194.0, 12.0), Color("5a3e25"))
	draw_rect(Rect2(598.0, 566.0, 194.0, 3.0), Color("8a633c"))
	for x in [610.0, 776.0]:
		draw_line(Vector2(x, 578.0), Vector2(x, 620.0), Color("3a2819"), 6.0)
	draw_line(Vector2(612.0, 602.0), Vector2(774.0, 602.0), Color("3a2819"), 2.0)
	# 待印白纸
	for i in 3:
		draw_rect(Rect2(616.0 + float(i), 561.0 - float(i) * 4.0, 92.0, 5.0), Color("d8c8a8"))
	# 印出的创刊号
	if _room.sheet_out > 0.01:
		var center := Vector2(845.0, 500.0).lerp(Vector2(700.0, 585.0), _room.sheet_out)
		_draw_sheet(center)
	# 成品小牌
	draw_rect(Rect2(682.0, 612.0, 30.0, 12.0), Color("3a2819"))
	_text(Vector2(686.0, 621.0), "成品", 8, Color("d8c49a"))


func _draw_sheet(center: Vector2) -> void:
	var paper := Rect2(center - Vector2(84.0, 27.0), Vector2(168.0, 54.0))
	draw_rect(Rect2(paper.position + Vector2(4.0, 4.0), paper.size), Color(0.02, 0.015, 0.01, 0.25))
	draw_rect(paper, Color("e8d9ba"))
	draw_rect(Rect2(paper.position + Vector2(6.0, 5.0), Vector2(156.0, 14.0)), Color("a83828"))
	_text(paper.position + Vector2(10.0, 16.0), "中大校刊", 10, Color("f4e6c8"))
	_text(paper.position + Vector2(122.0, 16.0), "创刊号", 9, Color("f0d6ae"))
	draw_line(paper.position + Vector2(8.0, 22.0), paper.position + Vector2(160.0, 22.0),
		Color("a83828"), 1.0)
	for col in 3:
		for row in 4:
			var x := paper.position.x + 10.0 + float(col) * 50.0
			var y := paper.position.y + 28.0 + float(row) * 4.5
			draw_line(Vector2(x, y), Vector2(x + 38.0 - float((col + row) % 2) * 8.0, y),
				Color(0.25, 0.20, 0.14, 0.42), 0.8)
	_text(paper.position + Vector2(10.0, 51.0), "1958.9.27", 7, Color("6b4c2e"))
	draw_circle(paper.position + Vector2(151.0, 44.0), 6.0, Color("a83828"))


func _draw_targets() -> void:
	if _room.targets.has("plate"):
		_target_ring(PLATE_LOCK)
	_tag(Vector2(644.0, 464.0), "印版锁")
	if _room.targets.has("ink"):
		_target_ring(INK_CRANK)
	_tag(Vector2(776.0, 332.0), "墨辊")
	if _room.targets.has("feed"):
		_target_ring(FEED_LEVER)
	_tag(Vector2(934.0, 570.0), "送纸")
	if _room.targets.has("press"):
		_target_ring(PRESS_HANDLE)
	_tag(Vector2(944.0, 402.0), "压印柄")


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.96, 0.78, 0.42, 0.62), 1.4, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 1.6, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _tag(position: Vector2, text: String) -> void:
	var font_size := 11
	var width := float(text.length() * font_size + 8)
	draw_rect(Rect2(position.x - 3.0, position.y - float(font_size), width, float(font_size) + 6.0),
		Color(0.06, 0.04, 0.025, 0.62))
	_text(position, text, font_size, Color("e6cfa2"))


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
		_draw_lead(cup)


func _draw_effects() -> void:
	if _room.failure_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.failure_flash))
	if _room.dust > 0.01:
		for i in 5:
			var p := Vector2(806.0 + float(i) * 22.0 + sin(float(i) * 2.0) * 8.0, 520.0)
			draw_circle(p, 2.0 + _room.dust * 4.0, Color(0.62, 0.56, 0.46, 0.12 * _room.dust))
	if _room.press_failed:
		var jam := _room.press_jam
		draw_colored_polygon(PackedVector2Array([
			Vector2(812.0, 506.0), Vector2(836.0, 496.0 - jam * 8.0), Vector2(862.0, 508.0),
			Vector2(888.0, 498.0 - jam * 4.0), Vector2(908.0, 512.0), Vector2(870.0, 522.0),
		]), Color("d8c8a8"))
		draw_rect(Rect2(846.0, 528.0, 42.0, 17.0), Color("7a2c22"))
		_text(Vector2(852.0, 541.0), "卡版", 10, Color("f0d6ae"))
	if _room.feed_failed:
		var skew := _room.feed_skew
		draw_colored_polygon(PackedVector2Array([
			Vector2(744.0, 516.0 - skew * 6.0), Vector2(866.0, 530.0 + skew * 4.0),
			Vector2(858.0, 552.0 + skew * 4.0), Vector2(736.0, 538.0 - skew * 6.0),
		]), Color("d8c8a8"))
		draw_rect(Rect2(794.0, 556.0, 42.0, 17.0), Color("7a2c22"))
		_text(Vector2(800.0, 569.0), "歪张", 10, Color("f0d6ae"))


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.20, 0.12, 0.08, 0.22))


func _draw_lead(center: Vector2) -> void:
	var edge := 13.0
	var outer := PackedVector2Array([
		center + Vector2(-edge + 3.0, -edge),
		center + Vector2(edge - 3.0, -edge),
		center + Vector2(edge, -edge + 3.0),
		center + Vector2(edge, edge - 3.0),
		center + Vector2(edge - 3.0, edge),
		center + Vector2(-edge + 3.0, edge),
		center + Vector2(-edge, edge - 3.0),
		center + Vector2(-edge, -edge + 3.0),
	])
	draw_colored_polygon(outer, Color("555c61"))
	draw_rect(Rect2(center + Vector2(-10.0, -10.0), Vector2(20.0, 20.0)), Color("767f85"))
	draw_line(center + Vector2(-9.0, -8.0), center + Vector2(9.0, -8.0), Color(0.78, 0.83, 0.86, 0.65), 1.2)
	draw_rect(Rect2(center + Vector2(-4.0, -2.0), Vector2(8.0, 4.0)), Color("454b4f"))
	draw_line(center + Vector2(-8.0, 6.0), center + Vector2(8.0, 6.0), Color(0.30, 0.34, 0.37, 0.75), 2.0)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
