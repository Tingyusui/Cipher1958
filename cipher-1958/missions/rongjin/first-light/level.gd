extends Control

const Room = preload("./beamline.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const LIGHT_SPEED := Room.LIGHT_SPEED
const MIRROR_A := Room.MIRROR_A
const MIRROR_B := Room.MIRROR_B
const SCREEN := Room.SCREEN
const SHUTTER := Room.SHUTTER
const MONO := Room.MONO
const STATION := Room.STATION
const PORT := Room.PORT

const AMMO := 5
const SHOT_TIMEOUT := Room.SHOT_TIMEOUT
const RESULT_DELAY := 1.7
const LIGHT_DELAY := 3.2
const GRAB_RADIUS := 54.0

enum ShotState { READY, AIMING, ACTIVE, ENDING, FINISHED }

var _state := ShotState.READY
var _remaining := AMMO
var _pointer := -1
var _pull := POUCH
var _velocity := Vector2.ZERO
var _aim := PackedVector2Array()
var _previous := PackedVector2Array()
var _guide_dirty := false
var _flight_time := 0.0
var _result_timer := 0.0
var _won_pending := false
var _pending_failure := ""
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _last_warn := false
var _toast_tween: Tween

@onready var _room: Room = $Beamline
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
	_show_toast("先把准直光打到荧光靶；光闸、单色器依次对上，最后进实验站", 3.4)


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
	var direction := POUCH - _pull
	if direction.length() < 0.01:
		direction = Vector2.RIGHT
	_velocity = direction.normalized() * LIGHT_SPEED
	_guide_dirty = true
	queue_redraw()


func _release() -> void:
	if _pull.distance_to(POUCH) < MIN_DRAG:
		_cancel_aim()
		return
	_room.launch(POUCH, _velocity)
	_state = ShotState.ACTIVE
	_flight_time = 0.0
	_aim.clear()
	_remaining -= 1
	_show_stock()
	_update_status()
	Sfx.play("launch")


func _handle_event(event: Dictionary) -> void:
	if event.has("mirror"):
		Sfx.play("click", 0.3)
		return
	if event.has("absorb"):
		Sfx.play("impact", 0.45)
		_end_shot()
		return
	var target := str(event.get("target", ""))
	if event.has("locked"):
		Sfx.play("click")
		_show_toast(str(event.get("message", "实验站还锁着")), 2.6)
		_end_shot()
		return
	if event.has("failure"):
		_pending_failure = str(event.get("failure", "观察窗裂了"))
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_glass")
		_show_toast(_pending_failure, 2.8)
		_update_status()
		return
	match target:
		"screen":
			Sfx.play("target")
			_show_toast("荧光靶上见着束斑了", 2.4)
		"shutter":
			Sfx.play("click")
			_show_toast("前端区光闸打开了", 2.4)
		"mono":
			Sfx.play("target")
			_show_toast("单色器对上波长", 2.4)
		"station":
			Sfx.play("open")
			_show_toast("第一束光 · 一九八九年四月二十六日", 3.0)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = LIGHT_DELAY
	if target != "station":
		_end_shot()
	_update_status()


func _physics_process(delta: float) -> void:
	queue_redraw()
	_room.advance(delta)
	for event in _room.take_events():
		_handle_event(event)

	if _state == ShotState.FINISHED:
		return
	if _state == ShotState.ENDING:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_finish(_won_pending, _pending_failure)
		return

	if _state == ShotState.AIMING and _guide_dirty:
		_guide_dirty = false
		_aim.clear()
		if _pull.distance_to(POUCH) >= MIN_DRAG:
			_aim = _room.predict(POUCH, _velocity, delta)
	if _state == ShotState.ACTIVE:
		_flight_time += delta
		if _flight_time >= SHOT_TIMEOUT:
			_room.stop_photon()
			_end_shot()
		else:
			_update_status()
		return
	_update_status()


func _end_shot() -> void:
	_room.stop_photon()
	_previous = _room.photon_trail.duplicate()
	if _remaining == 0:
		_pending_failure = "光脉冲用完了，实验站还没亮"
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("lose")
	else:
		_state = ShotState.READY
		queue_redraw()


func _finish(won: bool, failure_title: String) -> void:
	if _state == ShotState.FINISHED:
		return
	_state = ShotState.FINISHED
	_room.stop_photon()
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
		_status.text = "第一束光 · 出光了"
	elif _room.port_cracked:
		_status.text = "观察窗裂了 · 调试中断"
	else:
		_status.text = "光脉冲用尽 · 实验站没亮"
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "光脉冲  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先对荧光靶"
	if _state == ShotState.FINISHED:
		return
	if _room.station_lit:
		text = "第一束光 · 出光了"
	elif _room.port_cracked:
		text = "观察窗裂了 · 调试中断"
	elif not _room.screen_seen:
		text = "先看荧光靶 · 见束斑"
	elif not _room.shutter_open:
		text = "束斑有了 · 开光闸"
	elif not _room.mono_set:
		text = "光闸开了 · 对单色器"
	else:
		text = "三样齐了 · 打实验站"
	if _status.text != text:
		_status.text = text
	var warn := _room.port_cracked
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("11150f"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_hall()
	_draw_beam_pipe()
	_draw_electronics()
	_draw_port_target()
	_draw_shield()
	_draw_station()
	_draw_screen_target()
	_draw_shutter_target()
	_draw_mono_target()
	_draw_mirror(MIRROR_A, -PI / 4.0, true)
	_draw_mirror(MIRROR_B, -PI / 4.0, false)
	_draw_laser()
	_draw_first_light()
	_draw_effects()

	if _state == ShotState.AIMING:
		for point in _previous:
			draw_circle(point, 2.2, Color(0.86, 0.36, 0.22, 0.22), true, -1.0, true)
		for point in _aim:
			draw_circle(point, 3.6, Color(0.16, 0.10, 0.07, 0.42), true, -1.0, true)
			draw_circle(point, 2.2, Color("ff8a5e"), true, -1.0, true)
		if not _aim.is_empty():
			var last: Vector2 = _aim[_aim.size() - 1]
			draw_circle(last, 7.5, Color(0.16, 0.10, 0.07, 0.36))
			draw_arc(last, 7.5, 0.0, TAU, 20, Color(1.0, 0.66, 0.44, 0.95), 1.6, true)
			draw_circle(last, 2.4, Color(1.0, 0.88, 0.70, 0.95))

	if _state == ShotState.ACTIVE or _state == ShotState.ENDING:
		var trail := _room.photon_trail
		for index in trail.size():
			var fade := 0.10 + 0.45 * float(index) / float(maxi(1, trail.size()))
			draw_circle(trail[index], 2.0, Color(1.0, 0.48, 0.30, fade))
		if _room.photon_active:
			_draw_pulse(_room.photon_position)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.045, 0.050, 0.043, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.55, 0.60, 0.50, 0.45), 1.5)


func _draw_hall() -> void:
	draw_rect(Rect2(0.0, 80.0, SIZE.x, 560.0), Color("747b73"))
	draw_rect(Rect2(0.0, 80.0, SIZE.x, 90.0), Color(0.08, 0.10, 0.09, 0.12))
	draw_rect(Rect2(0.0, 520.0, SIZE.x, 120.0), Color("59645d"))
	for x in range(140, 1280, 180):
		draw_line(Vector2(float(x), 90.0), Vector2(float(x), 640.0), Color(0.12, 0.14, 0.13, 0.10), 1.0)
	draw_line(Vector2(0.0, 520.0), Vector2(SIZE.x, 520.0), Color(0.16, 0.18, 0.16, 0.30), 2.0)

	# 顶棚
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 80.0), Color("232a29"))
	draw_line(Vector2(0.0, 80.0), Vector2(SIZE.x, 80.0), Color("141a19"), 3.0)

	# 桥架与电缆
	draw_rect(Rect2(0.0, 118.0, SIZE.x, 9.0), Color("3d4742"))
	for i in 4:
		draw_line(Vector2(0.0, 122.0 + float(i) * 2.0), Vector2(SIZE.x, 122.0 + float(i) * 2.0),
			[Color("2b2f2b"), Color("6b4a2e"), Color("3f4b44"), Color("2b2f2b")][i], 2.0)

	# 地面
	draw_rect(Rect2(0.0, 640.0, SIZE.x, 80.0), Color("4a4943"))
	for x in range(0, 1280, 130):
		draw_line(Vector2(float(x), 640.0), Vector2(float(x) + 40.0, 720.0), Color(0.12, 0.11, 0.10, 0.22), 1.0)

	# 黄黑警戒线
	draw_rect(Rect2(900.0, 632.0, 320.0, 8.0), Color("d8a531"))
	for i in 12:
		var x := 900.0 + float(i) * 27.0
		draw_line(Vector2(x, 640.0), Vector2(x + 12.0, 632.0), Color(0.15, 0.13, 0.10, 0.85), 4.0)

	# 墙面标牌
	draw_rect(Rect2(300.0, 132.0, 300.0, 56.0), Color("2f3833"))
	draw_rect(Rect2(303.0, 135.0, 294.0, 50.0), Color("3d4942"))
	_text(Vector2(314.0, 158.0), "国家同步辐射实验室 · 光束线", 16, Color("dfe0cf"))
	_text(Vector2(314.0, 178.0), "1989 · 出光调试", 12, Color("a8b09e"))

	# 墙上挂钟
	draw_circle(Vector2(880.0, 168.0), 24.0, Color("2f3833"))
	draw_circle(Vector2(880.0, 168.0), 20.0, Color("e6e2cf"))
	draw_line(Vector2(880.0, 168.0), Vector2(880.0, 156.0), Color("3a3a32"), 2.0)
	draw_line(Vector2(880.0, 168.0), Vector2(889.0, 173.0), Color("3a3a32"), 1.5)


func _draw_beam_pipe() -> void:
	var y := 606.0
	draw_rect(Rect2(96.0, y - 9.0, 836.0, 18.0), Color("7e8379"))
	draw_rect(Rect2(96.0, y - 9.0, 836.0, 5.0), Color("a9ada0"))
	draw_rect(Rect2(96.0, y + 5.0, 836.0, 3.0), Color("555b53"))
	for x in range(150, 940, 110):
		draw_rect(Rect2(float(x), y - 13.0, 10.0, 26.0), Color("4f564e"))
		draw_rect(Rect2(float(x) + 2.0, y - 11.0, 4.0, 22.0), Color("8e9388"))
	for x in [300.0, 760.0]:
		draw_rect(Rect2(x - 12.0, y - 42.0, 24.0, 34.0), Color("56605a"))
		draw_rect(Rect2(x - 9.0, y - 39.0, 18.0, 6.0), Color("8a9389"))
		draw_line(Vector2(x, y - 8.0), Vector2(x, y + 30.0), Color("3d453f"), 5.0)
	# 支架
	for x in [200.0, 460.0, 860.0]:
		draw_rect(Rect2(x - 4.0, y + 9.0, 8.0, 640.0 - y - 9.0), Color("3d453f"))
		draw_rect(Rect2(x - 16.0, 630.0, 32.0, 6.0), Color("333a35"))


func _draw_electronics() -> void:
	# 左上机柜：电源、示波器、波形
	draw_rect(Rect2(104.0, 150.0, 150.0, 270.0), Color("3b443e"))
	draw_rect(Rect2(110.0, 156.0, 138.0, 258.0), Color("2c332f"))
	for row in 2:
		var top := 166.0 + float(row) * 84.0
		draw_rect(Rect2(116.0, top, 126.0, 72.0), Color("565f56"))
		draw_rect(Rect2(120.0, top + 4.0, 118.0, 24.0), Color("20261f"))
		for col in 4:
			draw_circle(Vector2(132.0 + float(col) * 22.0, top + 42.0), 5.0, Color("1e231d"))
			draw_circle(Vector2(132.0 + float(col) * 22.0, top + 42.0), 3.0, Color("9aa392"))
			draw_line(Vector2(132.0 + float(col) * 22.0, top + 42.0),
				Vector2(132.0 + float(col) * 22.0, top + 37.0), Color("d8d6c0"), 1.0)
		for lamp in 3:
			draw_circle(Vector2(142.0 + float(lamp) * 28.0, top + 60.0), 2.4,
				Color("88d06a") if (row + lamp) % 2 == 0 else Color("5a3a2a"))
	# 示波器波形
	draw_rect(Rect2(116.0, 338.0, 126.0, 64.0), Color("20261f"))
	var wave := PackedVector2Array()
	for i in 34:
		var t := float(i) / 33.0
		wave.append(Vector2(124.0 + t * 110.0, 370.0 - sin(t * 12.0 + _room.elapsed * 2.2) * 10.0))
	draw_polyline(wave, Color("a6e07e"), 1.4, true)
	draw_rect(Rect2(104.0, 150.0, 150.0, 6.0), Color("6d756a"))

	# 右侧立柱上的束流表
	draw_rect(Rect2(1196.0, 320.0, 64.0, 190.0), Color("3b443e"))
	draw_rect(Rect2(1202.0, 328.0, 52.0, 120.0), Color("2c332f"))
	var meter := Vector2(1228.0, 366.0)
	draw_circle(meter, 21.0, Color("d8d4bd"))
	draw_arc(meter, 18.0, PI * 0.9, PI * 1.75, 20, Color("4a5048"), 2.0)
	var needle := lerpf(PI * 1.72, PI * 1.02, _room.ring_current)
	draw_line(meter, meter + Vector2.from_angle(needle) * 15.0, Color("a83828"), 1.8)
	draw_circle(meter, 2.2, Color("3a3a32"))
	_text(Vector2(1206.0, 412.0), "束 流", 10, Color("d8d6c4"))
	for i in 4:
		draw_circle(Vector2(1212.0, 430.0 + float(i) * 16.0), 2.2,
			Color("88d06a") if i < int(ceil(_room.ring_current * 4.0)) else Color("434b43"))


func _draw_shield() -> void:
	var left := 946.0
	var top := 240.0
	var width := 28.0
	draw_rect(Rect2(left, top, width, 392.0), Color("3a3d36"))
	draw_rect(Rect2(left + 2.0, top + 2.0, width - 4.0, 388.0), Color("6f7168"))
	var row := 0
	var y := top + 4.0
	while y < 626.0:
		var offset := 0.0 if row % 2 == 0 else 8.0
		for col in 2:
			var brick_y := y
			var brick_x := left + 3.0 + offset + float(col) * 12.0
			draw_rect(Rect2(brick_x, brick_y, 11.0, 15.0), Color("7c7e73"))
			draw_rect(Rect2(brick_x, brick_y, 11.0, 2.0), Color("9a9c8f"))
		y += 17.0
		row += 1
	draw_rect(Rect2(left - 4.0, top - 8.0, width + 8.0, 8.0), Color("4a4d44"))
	draw_rect(Rect2(left - 8.0, 628.0, width + 16.0, 10.0), Color("33362f"))
	_text(Vector2(902.0, 232.0), "铅砖屏蔽", 11, Color("d8c9a4"))
	draw_line(Vector2(940.0, 236.0), Vector2(946.0, 244.0), Color("d8c9a4"), 1.0)


func _draw_station() -> void:
	# 屏蔽后的实验站小舱
	draw_rect(Rect2(1074.0, 108.0, 126.0, 214.0), Color("39433e"))
	draw_rect(Rect2(1080.0, 114.0, 114.0, 202.0), Color("4d5850"))
	draw_rect(Rect2(1080.0, 114.0, 114.0, 8.0), Color("6d786c"))
	draw_rect(Rect2(1084.0, 122.0, 60.0, 84.0), Color("2b332e"))
	# 实验站荧光屏
	var glow := _room.first_light
	if glow > 0.0:
		draw_circle(STATION, 46.0 + 22.0 * glow, Color(0.50, 0.95, 0.62, 0.10 * glow))
		draw_circle(STATION, 26.0 + 10.0 * glow, Color(0.55, 1.0, 0.66, 0.16 * glow))
	draw_rect(Rect2(STATION.x - 22.0, STATION.y - 32.0, 44.0, 64.0), Color("1d2420"))
	draw_rect(Rect2(STATION.x - 19.0, STATION.y - 29.0, 38.0, 58.0), Color("2c3a30"))
	if glow > 0.0:
		var spot := 5.0 + 5.0 * glow
		draw_circle(STATION, spot + 6.0, Color(0.62, 1.0, 0.70, 0.28 * glow))
		draw_circle(STATION, spot, Color(0.82, 1.0, 0.84, 0.85 * glow))
		for i in 20:
			var angle := float(i) / 20.0 * TAU
			draw_line(STATION + Vector2.from_angle(angle) * (spot + 2.0),
				STATION + Vector2.from_angle(angle) * (spot + 8.0 + 10.0 * glow),
				Color(0.62, 1.0, 0.70, 0.30 * glow), 1.0)
	# 舱门与把手
	draw_rect(Rect2(1150.0, 122.0, 38.0, 186.0), Color("3a443d"))
	draw_rect(Rect2(1154.0, 126.0, 30.0, 178.0), Color("46524a"))
	draw_circle(Vector2(1180.0, 218.0), 4.0, Color("c9a55f"))
	# 束流表盘
	draw_circle(Vector2(1158.0, 288.0), 13.0, Color("20261f"))
	draw_circle(Vector2(1158.0, 288.0), 10.0, Color("d8d4bd"))
	var needle := lerpf(PI * 1.75, PI * 1.05, _room.ring_current)
	draw_line(Vector2(1158.0, 288.0), Vector2(1158.0, 288.0) + Vector2.from_angle(needle) * 8.0,
		Color("a83828"), 1.4)
	_text(Vector2(1146.0, 314.0), "出光", 10, Color("cfd8c2"))


func _draw_screen_target() -> void:
	if not _room.screen_seen:
		_target_ring(SCREEN)
	draw_rect(Rect2(SCREEN.x - 22.0, SCREEN.y - 26.0, 44.0, 52.0), Color("4a5048"))
	draw_rect(Rect2(SCREEN.x - 18.0, SCREEN.y - 22.0, 36.0, 44.0), Color("27302a"))
	var lit := _room.screen_flash
	if lit > 0.0:
		draw_circle(SCREEN, 15.0 + 10.0 * lit, Color(0.56, 1.0, 0.66, 0.15 * lit))
		draw_circle(SCREEN, 4.0 + 3.0 * lit, Color(0.78, 1.0, 0.82, 0.85 * lit))
	# 支架
	draw_rect(Rect2(SCREEN.x - 3.0, SCREEN.y + 26.0, 6.0, 640.0 - SCREEN.y - 26.0), Color("3d453f"))
	draw_rect(Rect2(SCREEN.x - 18.0, 630.0, 36.0, 6.0), Color("333a35"))
	_tag(Vector2(SCREEN.x - 24.0, SCREEN.y + 64.0), "荧光靶")


func _draw_shutter_target() -> void:
	if not _room.shutter_open:
		_target_ring(SHUTTER)
	# 阀体与手轮
	draw_rect(Rect2(SHUTTER.x - 26.0, SHUTTER.y - 14.0, 52.0, 28.0), Color("4a554e"))
	draw_rect(Rect2(SHUTTER.x - 22.0, SHUTTER.y - 10.0, 44.0, 20.0), Color("66736a"))
	draw_circle(SHUTTER, 15.0, Color("332f2a"))
	draw_circle(SHUTTER, 12.0, Color("a83828"))
	var turn := _room.shutter_turn * PI * 0.9
	for i in 5:
		var angle := turn + float(i) / 5.0 * TAU
		draw_line(SHUTTER, SHUTTER + Vector2.from_angle(angle) * 11.0, Color("e0b090"), 2.4)
	draw_circle(SHUTTER, 3.4, Color("4a2a22"))
	draw_circle(Vector2(SHUTTER.x + 17.0, SHUTTER.y - 11.0), 2.6,
		Color("8ce06e") if _room.shutter_open else Color("553a2a"))
	# 支撑
	draw_rect(Rect2(SHUTTER.x - 3.0, SHUTTER.y + 14.0, 6.0, 640.0 - SHUTTER.y - 14.0), Color("3d453f"))
	draw_rect(Rect2(SHUTTER.x - 22.0, SHUTTER.y + 27.0, 44.0, 22.0), Color("4a554e"))
	_tag(Vector2(SHUTTER.x - 20.0, SHUTTER.y + 66.0), "光闸")


func _draw_mono_target() -> void:
	if not _room.mono_set:
		_target_ring(MONO)
	# 吊架
	draw_rect(Rect2(MONO.x - 3.0, 88.0, 6.0, MONO.y - 88.0), Color("3d453f"))
	draw_rect(Rect2(MONO.x - 40.0, MONO.y - 26.0, 80.0, 52.0), Color("4c554d"))
	draw_rect(Rect2(MONO.x - 36.0, MONO.y - 22.0, 72.0, 44.0), Color("6b7367"))
	draw_rect(Rect2(MONO.x - 30.0, MONO.y - 16.0, 34.0, 32.0), Color("2a312b"))
	# 光栅刻线
	var turn := _room.mono_turn
	for i in 6:
		var offset := 4.0 + float(i) * 4.4
		draw_line(Vector2(MONO.x - 27.0 + offset, MONO.y - 12.0 + sin(turn * PI + float(i) * 0.4) * 3.0),
			Vector2(MONO.x - 27.0 + offset, MONO.y + 12.0), Color(0.72, 0.80, 0.66, 0.55), 1.0)
	draw_circle(Vector2(MONO.x + 22.0, MONO.y), 8.0, Color("2f3731"))
	draw_line(Vector2(MONO.x + 22.0, MONO.y),
		Vector2(MONO.x + 22.0, MONO.y) + Vector2(0.0, -7.0).rotated(turn * PI * 1.4),
		Color("e0d8b8"), 1.6)
	draw_circle(Vector2(MONO.x + 30.0, MONO.y - 17.0), 2.4,
		Color("8ce06e") if _room.mono_set else Color("553a2a"))
	_tag(Vector2(MONO.x - 24.0, MONO.y + 44.0), "单色器")


func _draw_port_target() -> void:
	# 真空腔观察窗：打裂就漏气
	draw_rect(Rect2(PORT.x - 46.0, PORT.y - 26.0, 92.0, 52.0), Color("3f4942"))
	draw_rect(Rect2(PORT.x - 42.0, PORT.y - 22.0, 84.0, 44.0), Color("5b665c"))
	draw_circle(PORT, 17.0, Color("2b332e"))
	draw_circle(PORT, 14.0, Color(0.62, 0.80, 0.78, 0.55))
	draw_circle(PORT + Vector2(-4.0, -4.0), 3.0, Color(1.0, 1.0, 0.94, 0.35))
	draw_line(Vector2(PORT.x - 32.0, PORT.y + 26.0), Vector2(PORT.x - 32.0, 640.0), Color("3d453f"), 6.0)
	draw_line(Vector2(PORT.x + 32.0, PORT.y + 26.0), Vector2(PORT.x + 32.0, 640.0), Color("3d453f"), 6.0)
	if _room.port_crack > 0.0:
		var crack := _room.port_crack
		for i in 7:
			var angle := float(i) / 7.0 * TAU + 0.3
			var inner := PORT + Vector2.from_angle(angle) * 4.0
			var outer := PORT + Vector2.from_angle(angle) * (10.0 + 8.0 * crack)
			draw_line(inner, outer, Color(0.15, 0.20, 0.18, 0.85), 1.2)
		draw_circle(PORT + Vector2(22.0, -22.0), 3.0, Color(0.90, 0.25, 0.16, 0.9))
	_tag(Vector2(PORT.x - 24.0, PORT.y + 62.0), "观察窗", Color("f0a080"))


func _draw_mirror(position: Vector2, angle: float, stand: bool) -> void:
	var normal := Vector2.from_angle(angle + PI / 2.0)
	var along := Vector2.from_angle(angle)
	var half := 65.0
	var side := 5.0
	var plate := PackedVector2Array([
		position + along * half + normal * side,
		position - along * half + normal * side,
		position - along * half - normal * side,
		position + along * half - normal * side,
	])
	draw_colored_polygon(plate, Color("cfd8d2"))
	draw_line(position - along * half, position + along * half, Color("8fa39a"), 2.0, true)
	draw_line(position - along * half + normal * 3.0, position + along * half + normal * 3.0,
		Color(1.0, 1.0, 0.96, 0.45), 1.2)
	draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]),
		Color("3a413b"), 2.2, true)

	if stand:
		draw_rect(Rect2(position.x - 4.0, position.y + 18.0, 8.0, 640.0 - position.y - 18.0), Color("3d453f"))
		draw_rect(Rect2(position.x - 26.0, 628.0, 52.0, 8.0), Color("333a35"))
		draw_rect(Rect2(position.x - 16.0, position.y + 8.0, 32.0, 14.0), Color("4a554e"))
	else:
		draw_rect(Rect2(position.x - 4.0, 88.0, 8.0, position.y - 88.0), Color("3d453f"))
		draw_rect(Rect2(position.x - 18.0, position.y - 10.0, 36.0, 20.0), Color("4a554e"))
	# 调节旋钮
	draw_circle(position + normal * 10.0, 4.0, Color("2f3731"))
	draw_circle(position + normal * 10.0, 2.0, Color("c9a55f"))


func _draw_laser() -> void:
	# 光学平台
	draw_rect(Rect2(120.0, 560.0, 220.0, 10.0), Color("5d6660"))
	draw_rect(Rect2(120.0, 570.0, 220.0, 6.0), Color("343a37"))
	for x in range(132, 330, 18):
		draw_circle(Vector2(float(x), 548.0), 1.3, Color(0.10, 0.12, 0.11, 0.45))
	for x in [136.0, 312.0]:
		draw_rect(Rect2(x, 576.0, 9.0, 64.0), Color("2a2f2b"))
		draw_rect(Rect2(x - 6.0, 636.0, 21.0, 5.0), Color("1f2421"))
	draw_rect(Rect2(306.0, 528.0, 30.0, 32.0), Color("3d453f"))
	draw_rect(Rect2(309.0, 531.0, 24.0, 12.0), Color("232925"))
	draw_circle(Vector2(316.0, 550.0), 2.4, Color("88d06a"))

	var direction := Vector2.RIGHT
	if _state == ShotState.AIMING:
		direction = (POUCH - _pull).normalized()
	var pull := 0.0
	if _state == ShotState.AIMING:
		pull = _pull.distance_to(POUCH)
	var head := POUCH - direction * pull * 0.26
	var tube_back := head - direction * 54.0

	# 导轨与弹簧
	draw_line(POUCH - direction * 96.0, POUCH + direction * 30.0, Color("262b27"), 6.0, true)
	draw_line(POUCH - direction * 96.0, POUCH + direction * 30.0, Color("6b746c"), 2.0, true)
	var spring_start := tube_back - direction * 36.0
	var spring_end := tube_back
	var turns := 7
	for i in turns:
		var t := float(i) / float(turns)
		var center := spring_start.lerp(spring_end, t)
		var side := Vector2(-direction.y, direction.x)
		draw_line(center - side * 5.0, center + side * 5.0, Color("9aa39a"), 1.2)

	# 激光管
	draw_line(tube_back, head, Color("161a18"), 18.0, true)
	draw_line(tube_back, head, Color("3c443f"), 12.0, true)
	draw_line(tube_back + direction * 6.0, tube_back + direction * 12.0, Color("c9a55f"), 14.0, true)
	draw_circle(head, 7.0, Color("20261f"))
	draw_circle(head, 4.4, Color(1.0, 0.42, 0.28, 0.85))
	draw_circle(head + direction * 2.0, 2.0, Color(1.0, 0.90, 0.78, 0.95))

	# 支架：从镜筒落到平台
	var mount := head - direction * 26.0
	draw_line(mount, Vector2(mount.x, 560.0), Color("3d453f"), 7.0, true)
	draw_rect(Rect2(mount.x - 15.0, 552.0, 30.0, 8.0), Color("4a554e"))
	draw_circle(mount + Vector2(-10.0, 0.0), 4.0, Color("2f3731"))
	draw_circle(mount + Vector2(-10.0, 0.0), 2.0, Color("c9a55f"))

	# 电缆接左上机柜
	var cable := PackedVector2Array([tube_back, Vector2(214.0, 472.0), Vector2(206.0, 438.0), Vector2(214.0, 420.0)])
	draw_polyline(cable, Color("2a2f2b"), 3.0, true)

	# 拉索：把玩家拖拽的位置连到激光头
	if _state == ShotState.AIMING:
		draw_line(tube_back, _pull, Color(0.80, 0.42, 0.28, 0.55), 1.6, true)
		draw_circle(_pull, 6.0, Color(0.16, 0.10, 0.07, 0.35))
		draw_circle(_pull, 3.4, Color("ff8a5e"))
	_tag(Vector2(128.0, 548.0), "准直激光")


func _draw_first_light() -> void:
	if _room.station_lit:
		var glow := _room.first_light
		var exit := Vector2(MIRROR_B.x, STATION.y)
		draw_line(exit, STATION, Color(0.55, 1.0, 0.68, 0.10 * glow), 6.0, true)
		draw_line(exit, STATION, Color(0.72, 1.0, 0.80, 0.22 * glow), 2.0, true)
		draw_circle(MIRROR_B, 14.0 + 10.0 * glow, Color(0.60, 1.0, 0.72, 0.10 * glow))
		var shaft := PackedVector2Array([
			Vector2(STATION.x - 8.0, STATION.y),
			Vector2(STATION.x + 8.0, STATION.y),
			Vector2(STATION.x + 96.0, 720.0),
			Vector2(STATION.x - 96.0, 720.0),
		])
		draw_colored_polygon(shaft, Color(0.62, 1.0, 0.70, 0.035 * glow))


func _draw_effects() -> void:
	if _room.failure_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.failure_flash))
	if _room.screen_seen:
		var pulse := 0.5 + 0.5 * sin(_room.elapsed * 4.0)
		draw_arc(SCREEN, 26.0 + 3.0 * pulse, 0.0, TAU, 32, Color(0.62, 1.0, 0.70, 0.18), 1.2, true)
	if _room.station_lit:
		var flicker := 0.7 + 0.3 * sin(_room.elapsed * 6.0)
		draw_arc(STATION, 62.0, 0.0, TAU, 48, Color(0.62, 1.0, 0.70, 0.10 * _room.first_light * flicker), 2.0, true)


func _draw_pulse(center: Vector2) -> void:
	draw_circle(center, 16.0, Color(1.0, 0.36, 0.22, 0.08))
	draw_circle(center, 9.0, Color(1.0, 0.48, 0.28, 0.26))
	draw_circle(center, 4.6, Color(1.0, 0.82, 0.66, 0.92))
	draw_circle(center, 2.2, Color(1.0, 0.98, 0.92, 1.0))


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.16, 0.10, 0.07, 0.45), 3.2, true)
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.52, 0.92), 1.6, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 2.0, Color(0.16, 0.10, 0.07, 0.40))
	draw_circle(position + Vector2(7.0, -7.0), 1.5, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _tag(position: Vector2, text: String, tint := Color("e6dfc4")) -> void:
	var font_size := 11
	var width := float(text.length() * font_size + 8)
	draw_rect(Rect2(position.x - 3.0, position.y - float(font_size), width, float(font_size) + 6.0),
		Color(0.06, 0.05, 0.035, 0.66))
	_text(position, text, font_size, tint)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
