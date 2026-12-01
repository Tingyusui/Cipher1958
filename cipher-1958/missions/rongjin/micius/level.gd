extends Control

const Station = preload("./station.gd")
const SIZE := Station.SIZE
const PIVOT := Station.PIVOT
const GRAB_RADIUS := 96.0
const DOME_SWITCH := Vector2(1164, 493)
const CRYO_SWITCH := Vector2(159, 596)
const SWITCH_RADIUS := 24.0
const PREP_DELAY := 2.2
const GAP_DELAY := 2.4
const LINK_DELAY := 3.2

enum Phase { PREP, PASS, GAP, ENDING, FINISHED }

var _phase := Phase.PREP
var _dome_open := false
var _cryo_on := false
var _dome_anim := 0.0
var _prep_started := false
var _prep_timer := 0.0
var _gap_timer := 0.0
var _link_time := 0.0
var _result_timer := 0.0
var _tracking := false
var _pointer := -1
var _tube_angle := -PI / 2.0
var _elapsed := 0.0
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _won := false
var _failure := ""
var _toast_tween: Tween
var _aligned_tick := 0.0
var _was_aligned := false
var _last_warn := false

@onready var _room: Station = $Station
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
	get_window().focus_exited.connect(_stop_tracking)
	_fit_scene()
	_show_stock()
	_update_status()
	_show_toast("先开圆顶，再给探测器制冷；星过境时按住手柄，把红信标咬住绿信标", 4.2)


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
		if _phase == Phase.PREP:
			if point.distance_to(DOME_SWITCH) <= SWITCH_RADIUS:
				_open_dome()
				return true
			if point.distance_to(CRYO_SWITCH) <= SWITCH_RADIUS:
				_cool_detector()
				return true
		elif _phase == Phase.PASS and point.distance_to(PIVOT) <= GRAB_RADIUS:
			_tracking = true
			_pointer = pointer
			_aim_at(point)
			Sfx.play("stretch", 0.3)
			return true
	elif _tracking and pointer == _pointer:
		if not canceled:
			_aim_at(point)
		_stop_tracking()
		return true
	return false


func _pointer_motion(pointer: int, position: Vector2) -> bool:
	if not _tracking or pointer != _pointer or _scene_scale <= 0.0:
		return false
	_aim_at((position - _scene_offset) / _scene_scale)
	return true


func _aim_at(point: Vector2) -> void:
	var direction := point - PIVOT
	if direction.length() < 24.0:
		return
	_room.aim(direction)
	_tube_angle = _room.beam_direction.angle()
	queue_redraw()


func _stop_tracking() -> void:
	if not _tracking:
		return
	_tracking = false
	_pointer = -1
	_was_aligned = false
	_room.stop_beam()
	queue_redraw()


func _open_dome() -> void:
	if _dome_open:
		return
	_dome_open = true
	Sfx.play("open")
	_show_toast("圆顶正在打开", 2.0)
	_update_status()


func _cool_detector() -> void:
	if _cryo_on:
		return
	_cryo_on = true
	Sfx.play("click")
	_show_toast("探测器开始制冷", 2.0)
	_update_status()


func _begin_pass() -> void:
	_phase = Phase.PASS
	_room.start_pass()
	_show_stock()
	_show_toast("墨子号过境 · 按住手柄咬住绿信标", 2.6)
	Sfx.play("target", 0.5)
	_update_status()


func _on_pass_missed() -> void:
	_stop_tracking()
	_room.passes_left -= 1
	_show_stock()
	if _room.passes_left <= 0:
		_failure = "五次过境都没锁住，星地光路没对上"
		_won = false
		_phase = Phase.ENDING
		_result_timer = 1.9
		Sfx.play("lose")
		_show_toast(_failure, 3.0)
	else:
		_phase = Phase.GAP
		_gap_timer = GAP_DELAY
		Sfx.play("impact", 0.35)
		_show_toast("这一轨没锁上 · 等下一轨", 2.2)
	_update_status()


func _on_locked() -> void:
	_stop_tracking()
	_won = true
	_failure = ""
	_phase = Phase.ENDING
	_link_time = 0.0
	_result_timer = LINK_DELAY
	Sfx.play("win")
	_show_toast("星地光路锁定 · 量子密钥开始下传", 3.0)
	_update_status()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _phase == Phase.FINISHED:
		return
	_room.advance(delta)
	for event in _room.take_events():
		if event.has("pass_missed"):
			_on_pass_missed()
		elif event.has("locked"):
			_on_locked()

	match _phase:
		Phase.PREP:
			if _dome_open:
				_dome_anim = minf(1.0, _dome_anim + delta * 0.9)
			if _dome_open and _cryo_on and _dome_anim >= 0.999:
				if not _prep_started:
					_prep_started = true
					_prep_timer = PREP_DELAY
					_show_toast("圆顶与探测器就绪 · 星要过境了", 2.2)
				_prep_timer -= delta
				if _prep_timer <= 0.0:
					_begin_pass()
		Phase.PASS:
			if _tracking:
				if _room.aligned and (not _was_aligned or _aligned_tick <= 0.0):
					Sfx.play("target", 0.18)
					_aligned_tick = 0.8
				_was_aligned = _room.aligned
			if _aligned_tick > 0.0:
				_aligned_tick -= delta
		Phase.GAP:
			_gap_timer -= delta
			if _gap_timer <= 0.0:
				_begin_pass()
		Phase.ENDING:
			_link_time += delta
			_result_timer -= delta
			if _result_timer <= 0.0:
				_finish(_won, _failure)
				return
	_update_status()


func _finish(won: bool, failure_title: String) -> void:
	if _phase == Phase.FINISHED:
		return
	_phase = Phase.FINISHED
	_stop_tracking()
	_room.stop_beam()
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
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "过境  ·  %d" % _room.passes_left


func _update_status() -> void:
	if _phase == Phase.FINISHED:
		return
	var text := "先开圆顶"
	if _room.link_established:
		text = "墨子号 · 链路建立"
	elif _phase == Phase.ENDING and not _won:
		text = "过境用尽 · 没锁上"
	elif not _dome_open:
		text = "先开圆顶"
	elif not _cryo_on:
		text = "圆顶开了 · 给探测器制冷"
	elif _phase == Phase.PREP:
		text = "圆顶与探测器就绪 · 等星"
	elif _phase == Phase.PASS:
		if _tracking:
			text = "咬住了 · 保持" if _room.aligned else "红信标偏了 · 咬住绿信标"
		else:
			text = "按住手柄 · 跟踪过境"
	else:
		text = "这一轨错过 · 等下一轨"
	if _status.text != text:
		_status.text = text
	var warn := _phase == Phase.ENDING and not _won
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b0f14"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_dome()
	_draw_sky()
	_draw_dome_frame()
	_draw_wall_fixtures()
	_draw_floor()
	_draw_cryo_rack()
	_draw_console()
	_draw_prediction()
	_draw_telescope()
	_draw_beam()
	_draw_satellite()
	_draw_link()
	_draw_meter()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.035, 0.045, 0.055, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.50, 0.58, 0.62, 0.40), 1.5)


func _slit_at(scale_x: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for corner in [Vector2(340.0, 70.0), Vector2(940.0, 70.0), Vector2(1030.0, 350.0), Vector2(250.0, 350.0)]:
		pts.append(Vector2(640.0 + (corner.x - 640.0) * scale_x, corner.y))
	return pts


func _dome_bounds(y: float, scale_x: float) -> Vector2:
	var t := clampf((y - 70.0) / 280.0, 0.0, 1.0)
	var left := lerpf(340.0, 250.0, t)
	var right := lerpf(940.0, 1030.0, t)
	return Vector2(640.0 + (left - 640.0) * scale_x, 640.0 + (right - 640.0) * scale_x)


func _draw_dome() -> void:
	draw_rect(Rect2(0.0, 0.0, SIZE.x, 720.0), Color("10161d"))
	for radius in [430.0, 520.0, 610.0]:
		draw_arc(Vector2(640.0, 760.0), radius, PI, TAU, 64, Color(0.30, 0.36, 0.43, 0.30), 2.0, true)
	for x in [120.0, 320.0, 960.0, 1160.0]:
		draw_line(Vector2(640.0, 760.0), Vector2(x, 0.0), Color(0.26, 0.32, 0.38, 0.16), 1.2)
	draw_rect(Rect2(0.0, 356.0, SIZE.x, 284.0), Color("141b23"))
	draw_line(Vector2(0.0, 356.0), Vector2(SIZE.x, 356.0), Color(0.24, 0.30, 0.36, 0.55), 2.0)
	for x in range(80, 1280, 160):
		draw_line(Vector2(float(x), 356.0), Vector2(float(x), 640.0), Color(0.22, 0.27, 0.32, 0.10), 1.0)


func _draw_sky() -> void:
	if _dome_anim <= 0.02:
		return
	var sky := _slit_at(_dome_anim)
	draw_colored_polygon(sky, Color("0a1321"))
	# 天光从上到下渐亮
	for band in 8:
		var y0 := 70.0 + float(band) * 35.0
		var y1 := y0 + 35.0
		var bounds0 := _dome_bounds(y0, _dome_anim)
		var bounds1 := _dome_bounds(y1, _dome_anim)
		var color := Color("0a1220").lerp(Color("1a2a3c"), float(band + 1) / 8.0)
		var quad := PackedVector2Array([
			Vector2(bounds0.x, y0), Vector2(bounds0.y, y0),
			Vector2(bounds1.y, y1), Vector2(bounds1.x, y1),
		])
		draw_colored_polygon(quad, color)
	# 星
	var rng := RandomNumberGenerator.new()
	rng.seed = 20160816
	for i in 96:
		var p := Vector2(rng.randf_range(258.0, 1022.0), rng.randf_range(76.0, 344.0))
		if not Geometry2D.is_point_in_polygon(p, sky):
			continue
		var radius := 0.5 + rng.randf() * 1.3
		var alpha := 0.20 + rng.randf() * 0.55
		draw_circle(p, radius, Color(0.82, 0.88, 1.0, alpha))
	for star in [Vector2(430.0, 128.0), Vector2(718.0, 96.0), Vector2(846.0, 292.0)]:
		draw_circle(star, 1.8, Color(0.92, 0.95, 1.0, 0.9))
		draw_line(star + Vector2(-4.0, 0.0), star + Vector2(4.0, 0.0), Color(0.9, 0.94, 1.0, 0.35), 1.0)
		draw_line(star + Vector2(0.0, -4.0), star + Vector2(0.0, 4.0), Color(0.9, 0.94, 1.0, 0.35), 1.0)


func _draw_dome_frame() -> void:
	var full := _slit_at(1.0)
	var closed := PackedVector2Array(full)
	closed.append(full[0])
	draw_polyline(closed, Color("2b343d"), 10.0, true)
	draw_polyline(closed, Color("49555f"), 2.0, true)
	if _dome_anim < 0.999:
		var open := _slit_at(_dome_anim)
		var left_panel := PackedVector2Array([full[0], open[0], open[3], full[3]])
		var right_panel := PackedVector2Array([open[1], full[1], full[2], open[2]])
		draw_colored_polygon(left_panel, Color("1c252d"))
		draw_colored_polygon(right_panel, Color("1c252d"))
		for i in 6:
			var y := 84.0 + float(i) * 44.0
			var lb := _dome_bounds(y, 1.0)
			var ob := _dome_bounds(y, _dome_anim)
			draw_line(Vector2(lb.x + 4.0, y), Vector2(ob.x - 2.0, y), Color(0.36, 0.43, 0.49, 0.25), 2.0)
			draw_line(Vector2(ob.y + 2.0, y), Vector2(lb.y - 4.0, y), Color(0.36, 0.43, 0.49, 0.25), 2.0)
		draw_line(open[0], open[3], Color("56636d"), 4.0)
		draw_line(open[1], open[2], Color("56636d"), 4.0)
		if _dome_anim < 0.05:
			draw_line(Vector2(640.0, 74.0), Vector2(640.0, 346.0), Color(0.40, 0.47, 0.53, 0.35), 2.0)
	# 圆顶下沿
	draw_rect(Rect2(236.0, 350.0, 808.0, 10.0), Color("232c34"))
	draw_rect(Rect2(236.0, 360.0, 808.0, 4.0), Color("0e141a"))
	for x in range(268, 1040, 72):
		draw_circle(Vector2(float(x), 355.0), 2.0, Color(0.42, 0.49, 0.55, 0.5))


func _draw_wall_fixtures() -> void:
	var plaque := Rect2(84.0, 292.0, 156.0, 54.0)
	draw_rect(plaque, Color("232c33"))
	draw_rect(Rect2(plaque.position + Vector2(3.0, 3.0), plaque.size - Vector2(6.0, 6.0)), Color("303b44"))
	_text(Vector2(96.0, 316.0), "兴隆站 · 圆顶", 15, Color("cfd8dd"))
	_text(Vector2(96.0, 334.0), "量子通信地面站", 10, Color("8d9aa3"))
	var clock := Rect2(84.0, 366.0, 156.0, 42.0)
	draw_rect(clock, Color("151c22"))
	draw_rect(Rect2(clock.position + Vector2(2.0, 2.0), clock.size - Vector2(4.0, 4.0)), Color("0b1014"))
	_text(Vector2(94.0, 394.0), "01:40", 24, Color("79e0a0"))
	_text(Vector2(160.0, 392.0), "2016-08-16", 10, Color("6f8d99"))


func _draw_floor() -> void:
	draw_rect(Rect2(0.0, 640.0, SIZE.x, 80.0), Color("1a2026"))
	draw_line(Vector2(0.0, 640.0), Vector2(SIZE.x, 640.0), Color(0.35, 0.40, 0.44, 0.35), 1.5)
	for x in range(0, 1280, 120):
		draw_line(Vector2(float(x), 640.0), Vector2(float(x) + 30.0, 720.0), Color(0.10, 0.12, 0.14, 0.35), 1.0)
	draw_circle(Vector2(PIVOT.x, 650.0), 64.0, Color(0.05, 0.07, 0.09, 0.35))


func _draw_cryo_rack() -> void:
	var rack := Rect2(84.0, 420.0, 150.0, 220.0)
	draw_rect(rack, Color("28313a"))
	draw_rect(Rect2(90.0, 426.0, 138.0, 208.0), Color("1a2129"))
	draw_circle(Vector2(105.0, 440.0), 3.0, Color("6fd8ff") if _cryo_on else Color("6b5a3a"))
	_text(Vector2(114.0, 445.0), "探测器", 12, Color("aebac2"))
	var panel := Rect2(94.0, 456.0, 130.0, 56.0)
	draw_rect(panel, Color("11171d"))
	_text(Vector2(102.0, 476.0), "APD", 16, Color("cfd8dd"))
	_text(Vector2(102.0, 494.0), "温度", 10, Color("7d8a93"))
	_text(Vector2(146.0, 494.0), "173 K" if _cryo_on else "293 K", 13,
		Color("79c8f0") if _cryo_on else Color("cbb48c"))
	if _cryo_on:
		for i in 4:
			draw_line(Vector2(100.0, 504.0), Vector2(100.0 + 24.0 + float(i) * 22.0, 504.0),
				Color(0.35, 0.75, 1.0, 0.20), 2.0)
	draw_rect(Rect2(94.0, 520.0, 130.0, 42.0), Color("141a20"))
	for i in 3:
		draw_rect(Rect2(100.0, 526.0 + float(i) * 12.0, 118.0, 6.0), Color("202932"))
		draw_circle(Vector2(108.0, 529.0 + float(i) * 12.0), 2.0, Color(0.30, 0.48, 0.56, 0.8))
	draw_rect(Rect2(94.0, 570.0, 130.0, 46.0), Color("161d24"))
	var switch_on := _cryo_on
	draw_circle(CRYO_SWITCH, 17.0, Color("0c1116"))
	draw_circle(CRYO_SWITCH, 13.0, Color("2f4a5c") if switch_on else Color("3a3630"))
	draw_circle(CRYO_SWITCH, 7.0, Color("6fd8ff") if switch_on else Color("8a7452"))
	if switch_on:
		draw_circle(CRYO_SWITCH, 23.0, Color(0.40, 0.85, 1.0, 0.10))
	_text(Vector2(CRYO_SWITCH.x - 16.0, CRYO_SWITCH.y + 34.0), "制冷", 14,
		Color("9fd8f0") if switch_on else Color("b8aa8e"))


func _draw_console() -> void:
	# 桌子
	draw_rect(Rect2(936.0, 480.0, 300.0, 26.0), Color("3a444c"))
	draw_rect(Rect2(936.0, 506.0, 300.0, 56.0), Color("2a333b"))
	draw_rect(Rect2(948.0, 562.0, 16.0, 78.0), Color("232b32"))
	draw_rect(Rect2(1208.0, 562.0, 16.0, 78.0), Color("232b32"))
	# 两块屏
	_draw_monitor(Rect2(950.0, 388.0, 120.0, 88.0), "星图", true)
	_draw_monitor(Rect2(1086.0, 388.0, 120.0, 88.0), "链路", false)
	# 键盘
	draw_rect(Rect2(956.0, 486.0, 118.0, 12.0), Color("171d22"))
	for i in 8:
		draw_line(Vector2(960.0 + float(i) * 14.0, 488.0), Vector2(960.0 + float(i) * 14.0, 496.0),
			Color(0.32, 0.38, 0.42, 0.5), 1.0)
	# 圆顶开关
	var open := _dome_open
	draw_circle(DOME_SWITCH, 17.0, Color("0c1116"))
	draw_circle(DOME_SWITCH, 13.0, Color("2f4a3c") if open else Color("3a3630"))
	draw_circle(DOME_SWITCH, 7.0, Color("7fe0a0") if open else Color("8a7452"))
	if open:
		draw_circle(DOME_SWITCH, 23.0, Color(0.45, 0.95, 0.60, 0.10))
	_text(Vector2(DOME_SWITCH.x - 16.0, DOME_SWITCH.y + 34.0), "圆顶", 14,
		Color("9fe8b4") if open else Color("b8aa8e"))


func _draw_monitor(rect: Rect2, label: String, star_map: bool) -> void:
	draw_rect(rect, Color("161d23"))
	draw_rect(Rect2(rect.position + Vector2(4.0, 4.0), rect.size - Vector2(8.0, 8.0)), Color("0b1420"))
	var inner := Rect2(rect.position + Vector2(4.0, 4.0), rect.size - Vector2(8.0, 8.0))
	if star_map:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20160817
		for i in 18:
			var p := inner.position + Vector2(rng.randf() * inner.size.x, rng.randf() * inner.size.y)
			draw_circle(p, 1.0, Color(0.72, 0.82, 1.0, 0.75))
		draw_line(inner.position + Vector2(14.0, 64.0), inner.position + Vector2(96.0, 22.0),
			Color(0.45, 0.85, 0.60, 0.55), 1.2)
		draw_circle(inner.position + Vector2(96.0, 22.0), 3.0, Color(0.60, 1.0, 0.72, 0.9))
	else:
		var center_y := inner.position.y + inner.size.y * 0.5
		var wave := PackedVector2Array()
		for i in 24:
			var x := inner.position.x + 8.0 + float(i) * (inner.size.x - 16.0) / 23.0
			wave.append(Vector2(x, center_y + sin(float(i) * 0.9 + _elapsed * 2.0) * 14.0))
		draw_polyline(wave, Color(0.45, 0.85, 1.0, 0.75), 1.4, true)
		draw_rect(Rect2(inner.position + Vector2(8.0, 8.0), Vector2(inner.size.x - 16.0, 8.0)), Color(0.20, 0.34, 0.28, 0.6))
		draw_rect(Rect2(inner.position + Vector2(8.0, 8.0), Vector2((inner.size.x - 16.0) * _room.lock, 8.0)), Color(0.45, 0.95, 0.60, 0.85))
	_text(Vector2(rect.position.x + 6.0, rect.end.y + 14.0), label, 11, Color("7d8a93"))


func _draw_prediction() -> void:
	if _dome_anim < 0.6 or _room.link_established:
		return
	if _phase == Phase.PASS:
		return
	for i in 26:
		var t := float(i) / 25.0
		draw_circle(_room.path_point(t), 2.0, Color(0.55, 0.78, 1.0, 0.14 + 0.16 * (1.0 - t)))


func _draw_telescope() -> void:
	# 底座与叉架
	draw_rect(Rect2(596.0, 596.0, 88.0, 44.0), Color("2a3138"))
	draw_rect(Rect2(604.0, 588.0, 72.0, 12.0), Color("3a444c"))
	draw_rect(Rect2(596.0, 640.0, 88.0, 6.0), Color("12171c"))
	draw_circle(Vector2(PIVOT.x, 588.0), 14.0, Color("1c2228"))
	# 镜筒
	draw_set_transform(PIVOT, _tube_angle, Vector2.ONE)
	draw_rect(Rect2(-58.0, -14.0, 208.0, 28.0), Color("d9d5c7"))
	draw_rect(Rect2(-58.0, -14.0, 208.0, 6.0), Color("f2eee2"))
	draw_rect(Rect2(-58.0, 8.0, 208.0, 6.0), Color("a9a598"))
	draw_rect(Rect2(-30.0, -14.0, 8.0, 28.0), Color("8f8b7c"))
	draw_rect(Rect2(60.0, -14.0, 8.0, 28.0), Color("8f8b7c"))
	draw_rect(Rect2(120.0, -17.0, 30.0, 34.0), Color("31383e"))
	draw_circle(Vector2(150.0, 0.0), 13.0, Color("0d1418"))
	draw_circle(Vector2(150.0, 0.0), 9.0, Color(0.42, 0.58, 0.64, 0.55))
	draw_rect(Rect2(-78.0, -12.0, 20.0, 24.0), Color("4a5258"))
	draw_circle(Vector2(0.0, 0.0), 10.0, Color("20262b"))
	draw_circle(Vector2(0.0, 0.0), 4.0, Color("c9a55f"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _beam_origin() -> Vector2:
	return PIVOT + Vector2.RIGHT.rotated(_tube_angle) * 150.0


func _draw_beam() -> void:
	if not _room.beam_on:
		return
	var start := _beam_origin()
	var direction := Vector2.RIGHT.rotated(_tube_angle)
	var end := start + direction * 520.0
	var clipped := false
	# 横幅下沿对应的场景纵坐标，光束不得画进半透明横幅
	var limit := (72.0 - _scene_offset.y) / _scene_scale
	if end.y < limit and end.y < start.y:
		end = start.lerp(end, clampf((limit - start.y) / (end.y - start.y), 0.0, 1.0))
		clipped = true
	draw_line(start, end, Color(1.0, 0.30, 0.22, 0.16), 10.0)
	draw_line(start, end, Color(1.0, 0.44, 0.32, 0.72), 2.6)
	if not clipped:
		var flicker := 3.6 + sin(_elapsed * 9.0) * 1.2
		draw_circle(end, flicker, Color(1.0, 0.48, 0.34, 0.45))
		draw_circle(end, 1.8, Color(1.0, 0.82, 0.70, 0.95))


func _draw_satellite() -> void:
	if not _room.satellite_visible:
		return
	var p := _room.satellite_position
	draw_rect(Rect2(p.x - 28.0, p.y - 3.0, 17.0, 6.0), Color("3e4d63"))
	draw_rect(Rect2(p.x + 11.0, p.y - 3.0, 17.0, 6.0), Color("3e4d63"))
	draw_rect(Rect2(p.x - 28.0, p.y - 3.0, 17.0, 2.0), Color("5b6c84"))
	draw_rect(Rect2(p.x + 11.0, p.y - 3.0, 17.0, 2.0), Color("5b6c84"))
	draw_rect(Rect2(p.x - 8.0, p.y - 6.0, 16.0, 12.0), Color("d8d2b8"))
	draw_rect(Rect2(p.x - 8.0, p.y - 6.0, 16.0, 3.0), Color("f2ecd2"))
	var blink := 0.55 + 0.45 * sin(_elapsed * 6.0)
	draw_circle(p, 10.0 + 7.0 * blink, Color(0.35, 1.0, 0.55, 0.10))
	draw_circle(p, 4.6, Color(0.50, 1.0, 0.62, 0.40))
	draw_circle(p, 2.2, Color(0.86, 1.0, 0.90, 0.95))
	if _room.beam_on:
		var to_satellite := (p - PIVOT).normalized()
		var off := absf(_room.beam_direction.angle_to(to_satellite))
		if off <= Station.TOLERANCE * 2.6:
			var color := Color("8fe6a8") if _room.aligned else Color("e8c27a")
			draw_arc(p, 21.0, 0.0, TAU, 32, color, 1.6, true)
			draw_arc(p, 27.0, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.35), 1.0, true)
			for corner in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
				draw_line(p + corner * 32.0, p + corner * 38.0, color, 1.6)


func _draw_link() -> void:
	if not _room.link_established:
		return
	var satellite := _room.satellite_position
	var aperture := _beam_origin()
	draw_line(satellite, aperture, Color(0.55, 1.0, 0.75, 0.16), 2.0)
	for i in 7:
		var t := fmod(_link_time * 0.55 + float(i) / 7.0, 1.0)
		var point := satellite.lerp(aperture, t)
		draw_circle(point, 2.6, Color(0.60, 1.0, 0.78, 0.85 * (1.0 - t * 0.5)))
	draw_circle(satellite, 26.0, Color(0.50, 1.0, 0.70, 0.10))
	draw_circle(satellite, 14.0, Color(0.60, 1.0, 0.78, 0.18))


func _draw_meter() -> void:
	var bar := Rect2(86.0, 664.0, 200.0, 10.0)
	draw_rect(bar, Color(0.04, 0.06, 0.08, 0.75))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _room.lock, bar.size.y)),
		Color("7fe0a0") if _room.link_established else Color("e0c07a"))
	draw_rect(bar, Color(0.55, 0.62, 0.66, 0.35), false, 1.0)
	_text(Vector2(86.0, 656.0), "光路对准", 13, Color("b9c6cf"))
	_text(Vector2(306.0, 656.0), "%d%%" % roundi(_room.lock * 100.0), 13, Color("b9c6cf"))


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
