extends Control

const Room = preload("./find_tube.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const SWITCH := Room.SWITCH
const LATCH_Y := Room.LATCH_Y
const CABINET_TOP := Room.CABINET_TOP
const CABINET_W := Room.CABINET_W
const CABINET_H := Room.CABINET_H
const FAULT_INDEX := Room.FAULT_INDEX

const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := 7.0
const RESULT_DELAY := 0.9
const REPAIR_DELAY := 2.2
const GRAB_RADIUS := 46.0

enum ShotState { READY, AIMING, ACTIVE, ENDING, FINISHED }

var _state := ShotState.READY
var _remaining := 3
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

@onready var _room: Room = $FindTube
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
	_show_toast("先拉检修闸，再找翻红牌的柜子；换管以后合闸", 3.4)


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
		var failure := str(hit.get("failure", "机器又停了"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_wood")
		_show_toast(failure, 2.8)
		_update_status()
		return
	if bool(hit.get("locked", false)):
		Sfx.play("click")
		_show_toast("检修闸没拉 · 柜门锁着", 2.4)
		_update_status()
		return
	if bool(hit.get("wrong", false)):
		Sfx.play("click")
		_show_toast("这只柜子没坏 · 换一只", 2.4)
		_update_status()
		return
	match target:
		"switch":
			Sfx.play("break_stone")
			if str(hit.get("state", "")) == "on":
				_show_toast("合上闸 · 灯丝重新亮起来", 2.6)
				_won_pending = true
				_pending_failure = ""
				_state = ShotState.ENDING
				_result_timer = REPAIR_DELAY
			else:
				_show_toast("检修闸已拉 · 机柜断电", 2.4)
		"latch":
			Sfx.play("break_wood")
			_show_toast("模块抽屉开了 · 备用管就位", 2.4)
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
	Sfx.play("win" if won else "lose")
	_toast.hide()
	if won:
		_status.text = "107 机重新转起来"
	elif _room.trip_failed:
		_status.text = "合闸又跳了 · 机器停着"
	else:
		_status.text = "机会用尽 · 机器停着"
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "螺帽  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先拉检修闸"
	if _state == ShotState.FINISHED:
		return
	if _room.trip_failed:
		text = "合闸又跳了 · 机器停着"
	elif _room.repair_done:
		text = "107 机重新转起来"
	elif _room.repairing:
		text = "灯丝重亮 · 等机器转起来"
	elif not _room.power_off:
		text = "先拉检修闸"
	elif not _room.module_open:
		text = "闸已拉 · 找翻红牌的柜子"
	else:
		text = "模块已开 · 回检修闸合闸"
	if _status.text != text:
		_status.text = text
	var warn := _room.trip_failed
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("181510"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_wall()
	_draw_windows()
	_draw_sign()
	_draw_clock()
	_draw_schematic()
	_draw_cabinets()
	_draw_switchboard()
	_draw_bench()
	_draw_teletype()
	_draw_targets()
	_draw_sling()
	_draw_effects()

	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.2, Color(0.16, 0.13, 0.08, 0.34), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 3.0, Color("fff0c6"), true, -1.0, true)
		if not _aim.is_empty():
			draw_arc(_aim[_aim.size() - 1], 8.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.52, 0.9), 2.0, true)

	if _state == ShotState.ACTIVE or _state == ShotState.ENDING:
		for point in _trail:
			draw_circle(point, 2.0, Color(0.51, 0.26, 0.17, 0.30))
		if is_instance_valid(_projectile):
			_draw_nut(_projectile.position)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.055, 0.045, 0.032, 0.92))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.66, 0.49, 0.28, 0.55), 1.5)


func _draw_wall() -> void:
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 620.0), Color("8b866d"))
	for x in range(0, 1281, 96):
		draw_line(Vector2(float(x), 72.0), Vector2(float(x), 468.0), Color(0.24, 0.22, 0.16, 0.07), 2.0)
	draw_rect(Rect2(0.0, 468.0, SIZE.x, 152.0), Color("6d6954"))
	for x in range(0, 1281, 60):
		draw_line(Vector2(float(x), 470.0), Vector2(float(x), 620.0), Color(0.15, 0.14, 0.10, 0.12), 1.2)
	draw_rect(Rect2(0.0, 462.0, SIZE.x, 9.0), Color("5a5641"))
	draw_rect(Rect2(0.0, 462.0, SIZE.x, 2.0), Color("9a9276"))
	draw_rect(Rect2(0.0, 612.0, SIZE.x, 8.0), Color("3a3529"))

	# 地板与机柜下沿的电缆槽
	draw_rect(Rect2(0.0, 620.0, SIZE.x, 100.0), Color("4a4132"))
	for y in [652.0, 686.0, 714.0]:
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.14, 0.12, 0.08, 0.40), 1.4)
	for x in range(-40, 1320, 104):
		draw_line(Vector2(float(x), 620.0), Vector2(float(x) + 30.0, 720.0), Color(0.14, 0.12, 0.08, 0.24), 1.0)
	draw_rect(Rect2(280.0, 602.0, 704.0, 15.0), Color("333a30"))
	draw_rect(Rect2(280.0, 602.0, 704.0, 3.0), Color("555c4a"))
	for i in 7:
		var cx := 300.0 + float(i) * 96.0
		draw_line(Vector2(cx, 604.0), Vector2(cx + 62.0, 616.0), Color("1f241d"), 3.0)
	# 墙角的扫帚与水桶
	draw_line(Vector2(1244.0, 470.0), Vector2(1236.0, 612.0), Color("6b5436"), 3.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(1224.0, 528.0), Vector2(1248.0, 528.0), Vector2(1242.0, 596.0), Vector2(1230.0, 596.0),
	]), Color("5a5a46"))
	draw_rect(Rect2(1222.0, 596.0, 28.0, 10.0), Color("3e3e30"))
	draw_rect(Rect2(1216.0, 146.0, 28.0, 34.0), Color("ddd2b6"))
	_text(Vector2(1219.0, 160.0), "值", 9, Color("5a3a28"))
	_text(Vector2(1219.0, 174.0), "班", 9, Color("5a3a28"))


func _draw_windows() -> void:
	for origin in [700.0, 840.0]:
		var outer := Rect2(origin, 78.0, 112.0, 122.0)
		draw_rect(outer.grow(6.0), Color(0.18, 0.17, 0.12, 0.38))
		draw_rect(outer, Color("4e4e3a"))
		draw_rect(outer.grow(-7.0), Color("a9c0c2"))
		for i in 9:
			var t := float(i) / 8.0
			draw_rect(Rect2(outer.position.x + 7.0, outer.position.y + 7.0 + t * 108.0,
				outer.size.x - 14.0, 108.0 / 8.0 + 1.0),
				Color("b9ced0").lerp(Color("e4e8da"), t * 0.5))
		draw_rect(Rect2(origin + 52.0, 85.0, 4.0, 108.0), Color("5e5e48"))
		draw_rect(Rect2(origin + 7.0, 136.0, 98.0, 3.0), Color("5e5e48"))
		draw_rect(Rect2(origin - 6.0, 200.0, 124.0, 9.0), Color("6a5a40"))
		draw_rect(Rect2(origin - 6.0, 200.0, 124.0, 2.0), Color("a08c68"))
		# 下午的斜光落在地板上
		draw_colored_polygon(PackedVector2Array([
			Vector2(origin + 6.0, 206.0), Vector2(origin + 106.0, 206.0),
			Vector2(origin - 54.0, 620.0), Vector2(origin - 178.0, 620.0),
		]), Color(1.0, 0.90, 0.62, 0.055))
	draw_circle(Vector2(772.0, 116.0), 2.0, Color(1.0, 0.98, 0.86, 0.55))
	draw_circle(Vector2(902.0, 168.0), 1.6, Color(1.0, 0.98, 0.86, 0.40))
	draw_circle(Vector2(716.0, 154.0), 1.4, Color(1.0, 0.98, 0.86, 0.35))


func _draw_sign() -> void:
	draw_rect(Rect2(308.0, 92.0, 168.0, 78.0), Color(0.16, 0.14, 0.10, 0.35))
	draw_rect(Rect2(304.0, 86.0, 168.0, 78.0), Color("4a3a28"))
	draw_rect(Rect2(309.0, 91.0, 158.0, 68.0), Color("e0d6bc"))
	draw_line(Vector2(316.0, 146.0), Vector2(460.0, 146.0), Color("a83828"), 1.4)
	_text(Vector2(322.0, 124.0), "107 机 · 机房", 19, Color("3a2e20"))
	_text(Vector2(324.0, 140.0), "中国科学技术大学  计算技术专业", 8, Color("6b5a40"))
	draw_circle(Vector2(446.0, 110.0), 12.0, Color("a83828"))
	draw_line(Vector2(446.0, 100.0), Vector2(446.0, 118.0), Color("f0d6ae"), 1.0)
	draw_line(Vector2(438.0, 110.0), Vector2(454.0, 110.0), Color("f0d6ae"), 1.0)


func _draw_clock() -> void:
	var center := Vector2(610.0, 142.0)
	draw_circle(center, 36.0, Color(0.16, 0.14, 0.10, 0.30))
	draw_circle(center, 33.0, Color("4a3a28"))
	draw_circle(center, 29.0, Color("e8dcc0"))
	draw_circle(center, 27.0, Color("efe5cd"))
	for i in 12:
		var angle := -PI / 2.0 + float(i) * TAU / 12.0
		draw_line(center + Vector2.from_angle(angle) * 21.0, center + Vector2.from_angle(angle) * 24.0,
			Color("5a4630"), 1.3)
	var hour_angle := -PI / 2.0 + (15.0 + 20.0 / 60.0) / 12.0 * TAU
	var minute_angle := -PI / 2.0 + 20.0 / 60.0 * TAU
	draw_line(center, center + Vector2.from_angle(hour_angle) * 14.0, Color("3a2a1a"), 3.0)
	draw_line(center, center + Vector2.from_angle(minute_angle) * 21.0, Color("3a2a1a"), 1.7)
	draw_circle(center, 2.2, Color("8a3225"))
	_text(Vector2(598.0, 190.0), "下午", 10, Color("4a4030"))


func _draw_schematic() -> void:
	draw_rect(Rect2(1000.0, 120.0, 212.0, 158.0), Color(0.14, 0.12, 0.08, 0.30))
	draw_rect(Rect2(996.0, 114.0, 212.0, 158.0), Color("453a2a"))
	draw_rect(Rect2(1000.0, 118.0, 204.0, 150.0), Color("e0d6bc"))
	_text(Vector2(1008.0, 134.0), "107 机 · 六柜", 11, Color("3a2e20"))
	draw_line(Vector2(1008.0, 139.0), Vector2(1196.0, 139.0), Color("8a7a5e"), 1.0)
	var names := ["运算", "运算", "存储", "存储", "电源", "电源"]
	for row in 2:
		for col in 3:
			var index := row * 3 + col
			var box := Rect2(1008.0 + float(col) * 62.0, 146.0 + float(row) * 42.0, 56.0, 34.0)
			draw_rect(box, Color("cfc4a6"))
			draw_rect(box.grow(-1.0), Color("e8dfc8"))
			_text(Vector2(box.position.x + 4.0, box.position.y + 13.0),
				"%d" % (index + 1), 8, Color("5a4a34"))
			_text(Vector2(box.position.x + 14.0, box.position.y + 24.0),
				names[index], 7, Color("6b5a40"))
	_text(Vector2(1008.0, 246.0), "电子管 1280余  ·  磁芯 1024", 7, Color("6b5a40"))
	_text(Vector2(1008.0, 260.0), "每秒 250 次", 7, Color("6b5a40"))


func _draw_cabinets() -> void:
	for index in range(Room.CABINET_X.size()):
		_draw_cabinet(index)
	_draw_fault_flag()


func _draw_cabinet(index: int) -> void:
	var x: float = Room.CABINET_X[index]
	var top := CABINET_TOP
	var fault := index == FAULT_INDEX
	var lit := _room.glow
	var repaired := fault and (_room.module_open or _room.repairing or _room.repair_done)
	draw_rect(Rect2(x + 6.0, top + 7.0, CABINET_W, CABINET_H), Color(0.18, 0.17, 0.12, 0.24))
	draw_rect(Rect2(x, top, CABINET_W, CABINET_H), Color("30372d"))
	draw_rect(Rect2(x + 4.0, top + 4.0, CABINET_W - 8.0, CABINET_H - 8.0), Color("59614d"))
	draw_rect(Rect2(x + 8.0, top + 8.0, CABINET_W - 16.0, CABINET_H - 16.0), Color("4c5443"))
	draw_rect(Rect2(x + 8.0, top + 8.0, CABINET_W - 16.0, 30.0), Color("3e463a"))
	draw_line(Vector2(x + 10.0, top + 38.0), Vector2(x + CABINET_W - 10.0, top + 38.0),
		Color("737b64"), 1.2)

	# 表头与铭牌
	var meter_center := Vector2(x + 22.0, top + 24.0)
	draw_circle(meter_center, 9.0, Color("22281f"))
	draw_circle(meter_center, 7.6, Color("e6dcc2"))
	var needle_angle := -2.3 + lit * 1.5
	if fault and not repaired:
		needle_angle = -2.45
	draw_line(meter_center, meter_center + Vector2.from_angle(needle_angle) * 6.0, Color("8a2e22"), 1.0)
	draw_circle(meter_center, 1.4, Color("5a4a34"))
	var plate := Rect2(x + 38.0, top + 16.0, 58.0, 16.0)
	draw_rect(plate, Color("b8a26a"))
	draw_rect(plate.grow(-1.0), Color("cbb77a"))
	_text(Vector2(plate.position.x + 5.0, plate.position.y + 11.0),
		Room.CABINET_NAMES[index], 8, Color("2a2418"))
	var lamp := Vector2(x + CABINET_W - 16.0, top + 23.0)
	var lamp_color := Color("78d068") if lit > 0.45 else Color("5a2a22")
	if fault and not _room.trip_failed and not repaired:
		lamp_color = Color("e0583a") if fmod(_room.elapsed, 0.9) < 0.55 else Color("5a2018")
	draw_circle(lamp + Vector2(2.0, 2.0), 4.2, Color(0.05, 0.06, 0.04, 0.45))
	draw_circle(lamp, 3.4, lamp_color)
	if lit > 0.3 and not fault:
		draw_circle(lamp, 7.0, Color(0.42, 0.82, 0.42, 0.05))

	# 电子管阵列：五列五行，共二十五只
	draw_rect(Rect2(x + 10.0, top + 44.0, CABINET_W - 20.0, 168.0), Color("22281f"))
	for row in 5:
		for col in 5:
			var cx := x + 22.0 + float(col) * 15.0
			var cy := top + 58.0 + float(row) * 30.0
			var burnt := fault and row == 0 and col == 2 and not repaired
			if burnt:
				draw_rect(Rect2(cx - 3.0, cy - 8.0, 6.0, 14.0), Color("171914"))
				draw_line(Vector2(cx - 2.0, cy - 4.0), Vector2(cx + 2.0, cy + 2.0), Color("6a6a5a"), 0.8)
				draw_line(Vector2(cx + 2.0, cy - 6.0), Vector2(cx - 1.0, cy + 4.0), Color("4a4a3e"), 0.7)
			else:
				if lit > 0.18:
					draw_circle(Vector2(cx, cy), 6.0, Color(1.0, 0.58, 0.22, 0.10 * lit))
				draw_rect(Rect2(cx - 3.0, cy - 7.0, 6.0, 13.0), Color(0.72, 0.76, 0.66, 0.42))
				draw_rect(Rect2(cx - 2.0, cy - 6.0, 4.0, 11.0), Color(0.82, 0.84, 0.72, 0.24))
				draw_line(Vector2(cx, cy - 3.0), Vector2(cx, cy + 4.0),
					Color(1.0, 0.62, 0.26, 0.25 + 0.75 * lit), 1.1)
				if repaired and fault and row == 0 and col == 2:
					draw_circle(Vector2(cx, cy), 7.5, Color(1.0, 0.74, 0.34, 0.18))
			draw_rect(Rect2(cx - 2.5, cy + 6.0, 5.0, 3.0), Color("2a2c24"))
			draw_rect(Rect2(cx - 2.5, cy - 9.0, 5.0, 2.0), Color("3a3c30"))
	draw_line(Vector2(x + 12.0, top + 218.0), Vector2(x + CABINET_W - 12.0, top + 218.0),
		Color("7a8068"), 1.4)
	for i in 3:
		var lx := x + 22.0 + float(i) * 28.0
		draw_circle(Vector2(lx, top + 228.0), 2.2,
			Color("d8c27a") if lit > 0.4 else Color("4a4432"))
		draw_circle(Vector2(lx, top + 228.0), 4.2, Color(1.0, 0.82, 0.38, 0.04 * lit))
	for i in 5:
		draw_rect(Rect2(x + 14.0, top + 240.0 + float(i) * 5.0, CABINET_W - 28.0, 2.0),
			Color(0.12, 0.14, 0.10, 0.55))
	# 柜底模块与铭牌
	draw_rect(Rect2(x + 8.0, top + 268.0, CABINET_W - 16.0, 52.0), Color("3a4236"))
	draw_line(Vector2(x + 14.0, top + 272.0), Vector2(x + CABINET_W - 14.0, top + 272.0),
		Color("68705a"), 1.0)
	draw_circle(Vector2(x + CABINET_W / 2.0, LATCH_Y), 4.0, Color("3a2a1c"))
	draw_circle(Vector2(x + CABINET_W / 2.0, LATCH_Y), 2.6, Color("c69b5e"))
	draw_rect(Rect2(x + 24.0, top + 322.0, CABINET_W - 48.0, 14.0), Color("2c3328"))
	_text(Vector2(x + 32.0, top + 333.0), "%d" % (index + 1), 8, Color("cbbd98"))

	# 坏管柜：模块抽屉滑出，备用管就位
	if fault and _room.drawer > 0.01:
		var slide := _room.drawer
		var tray := Rect2(x + 6.0, 538.0 + slide * 8.0, CABINET_W - 12.0, 36.0)
		draw_rect(tray, Color(0.10, 0.09, 0.06, 0.30))
		draw_rect(Rect2(tray.position - Vector2(0.0, slide * 2.0), tray.size), Color("5a5242"))
		draw_rect(Rect2(tray.position - Vector2(0.0, slide * 2.0), Vector2(tray.size.x, 4.0)), Color("8a8068"))
		var socket := tray.position + Vector2(tray.size.x / 2.0, 24.0)
		draw_rect(Rect2(socket - Vector2(8.0, 4.0), Vector2(16.0, 8.0)), Color("2a2c24"))
		draw_rect(Rect2(socket - Vector2(3.0, 18.0), Vector2(6.0, 15.0)), Color(0.72, 0.76, 0.66, 0.5))
		draw_line(socket + Vector2(0.0, -14.0), socket + Vector2(0.0, -3.0), Color(1.0, 0.64, 0.28, 0.85), 1.2)
		draw_circle(socket + Vector2(0.0, -9.0), 8.0, Color(1.0, 0.72, 0.32, 0.10))
		_text(Vector2(tray.position.x + 6.0, tray.position.y + 14.0), "备用管", 7, Color("d8c8a2"))
	if fault and _room.repairing:
		var socket2 := Vector2(x + CABINET_W / 2.0, top + 58.0)
		draw_circle(socket2, 10.0 + sin(_room.elapsed * 6.0) * 2.0, Color(1.0, 0.76, 0.36, 0.16))


func _draw_fault_flag() -> void:
	var x: float = Room.CABINET_X[FAULT_INDEX]
	var fold := _room.flag_lower
	if fold > 0.96:
		return
	draw_line(Vector2(x + 52.0, 248.0), Vector2(x + 52.0, 212.0), Color("33382c"), 2.0)
	var y0 := 212.0 + fold * 16.0
	var width := (1.0 - fold) * 36.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + 54.0, y0), Vector2(x + 54.0 + width, y0 + 6.0), Vector2(x + 54.0, y0 + 15.0),
	]), Color("b23a28"))
	if fold < 0.45:
		draw_rect(Rect2(x + 34.0, 200.0, 36.0, 13.0), Color("8a2a1e"))
		_text(Vector2(x + 40.0, 210.0), "故障", 8, Color("f4e2c6"))
		draw_circle(Vector2(x + 52.0, 216.0), 18.0, Color(0.82, 0.18, 0.10, 0.05))


func _draw_switchboard() -> void:
	draw_rect(Rect2(70.0, 306.0, 162.0, 204.0), Color(0.18, 0.16, 0.11, 0.28))
	draw_rect(Rect2(66.0, 300.0, 162.0, 204.0), Color("3a3f33"))
	draw_rect(Rect2(71.0, 305.0, 152.0, 194.0), Color("4a5040"))
	draw_rect(Rect2(78.0, 312.0, 138.0, 22.0), Color("2b3027"))
	_text(Vector2(88.0, 328.0), "检修闸 · 107", 10, Color("d8c8a8"))
	# 电压表
	var meter := Vector2(100.0, 370.0)
	draw_circle(meter, 17.0, Color("2a2f27"))
	draw_circle(meter, 14.5, Color("e6dcc2"))
	for i in 5:
		var a := -2.5 + float(i) * 0.55
		draw_line(meter + Vector2.from_angle(a) * 10.0, meter + Vector2.from_angle(a) * 12.0,
			Color("6a5a42"), 0.8)
	draw_line(meter, meter + Vector2.from_angle(-2.4 + _room.glow * 1.5) * 10.0,
		Color("8a2e22"), 1.0)
	# 瓷底座与刀闸
	draw_rect(Rect2(126.0, 400.0, 48.0, 60.0), Color("cfc6b0"))
	draw_rect(Rect2(130.0, 404.0, 40.0, 52.0), Color("ddd5c2"))
	draw_circle(Vector2(150.0, 412.0), 5.0, Color("5a5446"))
	draw_circle(Vector2(150.0, 448.0), 5.0, Color("5a5446"))
	var angle := -1.32 + _room.switch_throw * 1.02
	var pivot := Vector2(150.0, 430.0)
	var grip := pivot + Vector2.from_angle(angle) * 34.0
	draw_line(pivot, grip, Color("1e221b"), 9.0)
	draw_line(pivot, grip, Color("8c8f7a"), 3.2)
	draw_circle(grip, 6.5, Color("5a2e1e"))
	draw_circle(grip, 4.8, Color("9a5a32"))
	draw_circle(grip + Vector2(-1.0, -2.0), 1.6, Color("d8a070"))
	if _room.trip_failed:
		draw_rect(Rect2(92.0, 470.0, 80.0, 16.0), Color("7a2c22"))
		_text(Vector2(100.0, 482.0), "已跳闸", 9, Color("f0d0c0"))
	elif _room.power_off:
		draw_rect(Rect2(92.0, 470.0, 80.0, 16.0), Color("35502f"))
		_text(Vector2(100.0, 482.0), "已断电", 9, Color("c8e0b8"))
	else:
		draw_rect(Rect2(92.0, 470.0, 80.0, 16.0), Color("7a2c22"))
		_text(Vector2(100.0, 482.0), "带电 · 禁开柜", 8, Color("f0d0c0"))
	if _room.repairing or _room.repair_done:
		draw_circle(Vector2(208.0, 482.0), 3.0, Color("9fe08a"))


func _draw_bench() -> void:
	draw_rect(Rect2(34.0, 545.0, 202.0, 13.0), Color("5a3e25"))
	draw_rect(Rect2(34.0, 545.0, 202.0, 3.0), Color("96703f"))
	draw_rect(Rect2(38.0, 558.0, 194.0, 7.0), Color("422c1b"))
	for x in [50.0, 222.0]:
		draw_line(Vector2(x, 565.0), Vector2(x, 620.0), Color("3a2819"), 6.0)
	draw_line(Vector2(54.0, 596.0), Vector2(218.0, 596.0), Color("3a2819"), 2.0)
	# 备用管木盒
	draw_rect(Rect2(44.0, 508.0, 92.0, 37.0), Color("4a3320"))
	draw_rect(Rect2(47.0, 511.0, 86.0, 31.0), Color("2d281e"))
	for i in 5:
		var tx := 53.0 + float(i) * 16.0
		draw_rect(Rect2(tx - 3.0, 516.0, 6.0, 15.0), Color(0.72, 0.76, 0.66, 0.45))
		draw_line(Vector2(tx, 518.0), Vector2(tx, 528.0), Color(1.0, 0.66, 0.28, 0.45), 1.0)
		draw_rect(Rect2(tx - 3.0, 531.0, 6.0, 3.0), Color("2a2c24"))
	_text(Vector2(50.0, 547.0), "备用管", 8, Color("d8c49a"))
	# 检修记录本与铅笔
	draw_rect(Rect2(148.0, 522.0, 54.0, 20.0), Color("d8c8a8"))
	draw_rect(Rect2(150.0, 524.0, 50.0, 3.0), Color("b8a888"))
	for i in 3:
		draw_line(Vector2(152.0, 530.0 + float(i) * 3.0), Vector2(194.0, 530.0 + float(i) * 3.0),
			Color(0.35, 0.28, 0.20, 0.35), 0.7)
	draw_line(Vector2(198.0, 526.0), Vector2(214.0, 540.0), Color("8a6a42"), 2.0)
	# 抹布与搪瓷缸
	draw_colored_polygon(PackedVector2Array([
		Vector2(146.0, 552.0), Vector2(176.0, 546.0), Vector2(184.0, 560.0), Vector2(152.0, 566.0),
	]), Color("7a5a42"))
	draw_rect(Rect2(208.0, 520.0, 18.0, 25.0), Color("d8d0b8"))
	draw_rect(Rect2(210.0, 518.0, 14.0, 4.0), Color("8a3225"))
	draw_circle(Vector2(217.0, 532.0), 4.0, Color("a83828"))


func _draw_teletype() -> void:
	draw_rect(Rect2(1006.0, 520.0, 228.0, 14.0), Color("5a3e25"))
	draw_rect(Rect2(1006.0, 520.0, 228.0, 3.0), Color("96703f"))
	for x in [1020.0, 1214.0]:
		draw_line(Vector2(x, 534.0), Vector2(x, 620.0), Color("3a2819"), 6.0)
	# 机身
	draw_rect(Rect2(1026.0, 438.0, 184.0, 82.0), Color("2f352c"))
	draw_rect(Rect2(1030.0, 432.0, 176.0, 12.0), Color("485040"))
	draw_rect(Rect2(1034.0, 444.0, 168.0, 24.0), Color("252b23"))
	for row in 3:
		for col in 7:
			draw_circle(Vector2(1046.0 + float(col) * 21.0, 452.0 + float(row) * 6.0), 2.6,
				Color("8a8c78") if (row + col) % 3 != 0 else Color("625e4a"))
	# 纸卷与输出
	draw_circle(Vector2(1116.0, 434.0), 8.0, Color("e8dcc0"))
	draw_circle(Vector2(1116.0, 434.0), 2.6, Color("6b5a40"))
	if _room.tape_roll > 0.01:
		var length := _room.tape_roll * 54.0
		var strip := PackedVector2Array([
			Vector2(1100.0, 450.0), Vector2(1142.0, 450.0),
			Vector2(1142.0, 450.0 + length), Vector2(1100.0, 450.0 + length),
		])
		draw_colored_polygon(strip, Color("e8dcc0"))
		for i in 4:
			var ly := 458.0 + float(i) * 11.0
			if ly < 452.0 + length:
				draw_line(Vector2(1106.0, ly), Vector2(1136.0 - float(i % 2) * 8.0, ly),
					Color(0.25, 0.20, 0.14, 0.55), 1.0)
		if _room.tape_roll > 0.5:
			_text(Vector2(1104.0, 470.0), "107 OK", 7, Color("6b4c2e"))
	var lamp := Vector2(1192.0, 456.0)
	draw_circle(lamp, 4.0, Color("9fe08a") if _room.repair_done else Color("7a2c22"))
	draw_circle(lamp, 8.0, Color(0.62, 0.82, 0.48, 0.06) if _room.repair_done else Color(0.62, 0.18, 0.12, 0.05))
	_text(Vector2(1052.0, 544.0), "电传输出", 9, Color("d8c49a"))


func _draw_targets() -> void:
	if _room.targets.has("switch"):
		_target_ring(SWITCH)
		var label := "检修闸"
		if _room.power_off:
			label = "合闸" if _room.module_open else "已拉闸"
		_tag(Vector2(80.0, 386.0), label)
	var latches := 0
	for i in range(Room.CABINET_X.size()):
		if _room.targets.has("latch_%d" % i):
			_target_ring(_room.latch_pos(i))
			latches += 1
	if latches > 0:
		_tag(Vector2(466.0, 634.0), "柜底模块锁 · 六柜")


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.96, 0.78, 0.42, 0.62), 1.4, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 1.6, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _tag(position: Vector2, text: String) -> void:
	var font_size := 11
	var width := float(text.length() * font_size + 8)
	draw_rect(Rect2(position.x - 3.0, position.y - float(font_size), width, float(font_size) + 6.0),
		Color(0.10, 0.09, 0.06, 0.66))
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
		_draw_nut(cup)


func _draw_effects() -> void:
	# 坏管柜的烟与焦味（打开模块后停）
	var smoke_alpha := 1.0 - _room.flag_lower
	if smoke_alpha > 0.05:
		var base_x: float = Room.CABINET_X[FAULT_INDEX] + 52.0
		for i in 3:
			var drift := sin(_room.smoke_t * 0.9 + float(i) * 2.1) * 7.0
			var rise := fmod(_room.smoke_t * 18.0 + float(i) * 18.0, 58.0)
			var p := Vector2(base_x + drift + float(i) * 2.0, 246.0 - rise)
			draw_circle(p, 3.0 + rise * 0.08, Color(0.42, 0.40, 0.34, 0.075 * smoke_alpha))
			draw_line(p, p + Vector2(drift * 0.4, -9.0), Color(0.44, 0.42, 0.36, 0.14 * smoke_alpha), 1.2)
	if _room.deny_flash > 0.01 and _room.wrong_index >= 0:
		var denied := _room.latch_pos(_room.wrong_index)
		var fade := _room.deny_flash
		draw_circle(denied, 17.0 + (1.0 - fade) * 8.0, Color(0.82, 0.30, 0.16, 0.07 * fade))
		draw_line(denied + Vector2(-8.0, -8.0), denied + Vector2(8.0, 8.0),
			Color(0.88, 0.36, 0.20, 0.8 * fade), 2.0)
		draw_line(denied + Vector2(8.0, -8.0), denied + Vector2(-8.0, 8.0),
			Color(0.88, 0.36, 0.20, 0.8 * fade), 2.0)
		if not _room.power_off:
			_text(denied + Vector2(-5.0, -15.0), "锁", 8, Color(0.95, 0.72, 0.45, fade))
	if _room.flash > 0.01:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.flash))
		var spark := Vector2(Room.CABINET_X[FAULT_INDEX] + 52.0, 300.0)
		for i in 6:
			var a := float(i) * TAU / 6.0 + _room.elapsed * 3.0
			draw_line(spark, spark + Vector2.from_angle(a) * (12.0 + 10.0 * _room.flash),
				Color(1.0, 0.62, 0.22, 0.5 * _room.flash), 1.4)
	if _room.tape_roll > 0.01 and _room.repair_done:
		draw_circle(Vector2(1192.0, 456.0), 9.0, Color(0.62, 0.82, 0.48, 0.08))


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.12, 0.10, 0.06, 0.22))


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
