extends Control

const Classroom = preload("./classroom.gd")
const SIZE := Classroom.SIZE
const CABLE_TYPES := Classroom.CABLE_TYPES
const CABLE_NAMES := {
	"power": "电源",
	"net": "网线",
	"usb": "摄像头",
	"audio": "麦克风",
}
const PORT_LABELS := {
	"power": "电源",
	"net": "网线",
	"usb": "USB",
	"audio": "音频",
}
const LOOSE_ENDS := {
	"power": Vector2(372, 604),
	"net": Vector2(516, 612),
	"usb": Vector2(760, 612),
	"audio": Vector2(912, 602),
}
const CABLE_SOURCES := {
	"power": Vector2(930, 529),
	"net": Vector2(127, 390),
	"usb": Vector2(1008, 414),
	"audio": Vector2(866, 556),
}
const CABLE_SAGS := {
	"power": 16.0,
	"net": 44.0,
	"usb": 22.0,
	"audio": 12.0,
}
const CABLE_COLORS := {
	"power": Color("454b51"),
	"net": Color("7c98a6"),
	"usb": Color("5f8fc9"),
	"audio": Color("57a877"),
}
const PORT_POINTS := {
	"power": Vector2(604, 550),
	"net": Vector2(651, 550),
	"usb": Vector2(699, 550),
	"audio": Vector2(746, 550),
}
const HUB_RECT := Rect2(580, 530, 190, 50)
const LAPTOP_BASE := Rect2(552, 468, 216, 20)
const LAPTOP_PICK := Rect2(548, 330, 224, 160)
const SCREEN_RECT := Rect2(560, 336, 200, 132)
const SCREEN_INNER := Rect2(566, 342, 188, 120)
const RING_CENTER := Vector2(415, 430)
const RING_PICK := 56.0
const PICK_RADIUS := 26.0
const PORT_RADIUS := 22.0
const ENDING_WIN := 3.8
const ENDING_LOSE := 2.2
const BELL_TIME := 1.1

enum Phase { PREP, ENDING, FINISHED }

var _phase := Phase.PREP
var _dragging := ""
var _pointer := -1
var _drag_point := Vector2.ZERO
var _light_on := false
var _won := false
var _failure := ""
var _result_timer := 0.0
var _ending_time := 0.0
var _bell_rung := false
var _elapsed := 0.0
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _toast_tween: Tween
var _last_warn := false

@onready var _room: Classroom = $Room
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
	get_window().focus_exited.connect(_drop_cable)
	_fit_scene()
	_show_stock()
	_update_status()
	_show_toast("七点四十六。把电源、网线、摄像头和麦克风接到笔记本上，八点铃响前开播", 4.6)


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
		if _phase != Phase.PREP:
			return false
		if LAPTOP_PICK.has_point(point):
			_try_start()
			return true
		if point.distance_to(RING_CENTER) <= RING_PICK:
			_toggle_light()
			return true
		for cable in CABLE_TYPES:
			if _room.cable_connected(cable):
				continue
			if point.distance_to(LOOSE_ENDS[cable]) <= PICK_RADIUS:
				_dragging = str(cable)
				_pointer = pointer
				_drag_point = point
				Sfx.play("stretch", 0.25)
				queue_redraw()
				return true
	elif not _dragging.is_empty() and pointer == _pointer:
		if canceled:
			_drop_cable()
		else:
			_drag_point = point
			_release_cable()
		return true
	return false


func _pointer_motion(pointer: int, position: Vector2) -> bool:
	if _dragging.is_empty() or pointer != _pointer or _scene_scale <= 0.0:
		return false
	_drag_point = (position - _scene_offset) / _scene_scale
	queue_redraw()
	return true


func _release_cable() -> void:
	var cable := _dragging
	_dragging = ""
	_pointer = -1
	var point := _drag_point
	if point.distance_to(PORT_POINTS[cable]) <= PORT_RADIUS:
		if _room.connect_cable(cable):
			Sfx.play("click")
			if _room.all_connected():
				_show_toast("四根线都接好了 · 开补光灯，再点屏幕开播", 3.0)
			else:
				_show_toast("「%s」接上了 · 还差 %d 根" % [CABLE_NAMES[cable], _room.missing().size()], 1.8)
	else:
		for other in CABLE_TYPES:
			if other == cable:
				continue
			if point.distance_to(PORT_POINTS[other]) <= PORT_RADIUS:
				Sfx.play("impact", 0.2)
				_show_toast("那是「%s」口，插不进去" % PORT_LABELS[other], 1.8)
				break
	_update_status()
	queue_redraw()


func _drop_cable() -> void:
	if _dragging.is_empty():
		return
	_dragging = ""
	_pointer = -1
	queue_redraw()


func _toggle_light() -> void:
	if _phase != Phase.PREP:
		return
	_light_on = not _light_on
	Sfx.play("click")
	_show_toast("补光灯亮了" if _light_on else "补光灯关了", 1.6)
	_update_status()
	queue_redraw()


func _try_start() -> void:
	if _phase != Phase.PREP:
		return
	if not _room.all_connected():
		Sfx.play("impact", 0.2)
		var names := PackedStringArray()
		for cable in _room.missing():
			names.append(CABLE_NAMES[cable])
		_show_toast("还差：%s" % "、".join(names), 2.2)
		return
	if not _light_on:
		Sfx.play("impact", 0.2)
		_show_toast("天还没亮 · 先开补光灯", 2.2)
		return
	_begin_stream()


func _begin_stream() -> void:
	_phase = Phase.ENDING
	_won = true
	_failure = ""
	_result_timer = ENDING_WIN
	_ending_time = 0.0
	_room.snap_to_bell()
	Sfx.play("win")
	_show_toast("开播 · 学生正在进直播间", 2.6)
	_show_stock()
	_update_status()


func _time_up() -> void:
	_phase = Phase.ENDING
	_won = false
	_failure = "八点铃响了，直播间还没开播"
	_result_timer = ENDING_LOSE
	_ending_time = 0.0
	_bell_rung = true
	Sfx.play("target", 0.5)
	_show_toast(_failure, 2.6)
	_show_stock()
	_update_status()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _phase == Phase.FINISHED:
		return
	if _phase == Phase.PREP:
		_room.advance(delta)
		for event in _room.take_events():
			if event.has("time_up"):
				_time_up()
		_show_stock()
		_update_status()
	else:
		_ending_time += delta
		_result_timer -= delta
		if _won and not _bell_rung and _result_timer <= BELL_TIME:
			_bell_rung = true
			Sfx.play("target", 0.5)
			_show_toast("八点整 · 上课铃响", 2.0)
		if _result_timer <= 0.0:
			_finish(_won, _failure)


func _finish(won: bool, failure_title: String) -> void:
	if _phase == Phase.FINISHED:
		return
	_phase = Phase.FINISHED
	_drop_cable()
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
	var remaining := maxi(0, ceili(float(Classroom.BELL_MINUTES) - _room.minutes))
	_stock.text = "距上课  ·  %d 分" % remaining


func _update_status() -> void:
	if _phase == Phase.FINISHED:
		return
	var text := ""
	if _phase == Phase.ENDING:
		text = "开播了 · 学生正在进来" if _won else "铃响了 · 没开播"
	elif _room.all_connected():
		text = "点屏幕 · 进入直播间" if _light_on else "接齐了 · 先开补光灯"
	else:
		text = "把线接上 · 还差 %d 根" % _room.missing().size()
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("12161a"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_wall()
	_draw_window()
	_draw_blackboard()
	_draw_clock()
	_draw_bell()
	_draw_floor()
	_draw_empty_desks()
	_draw_light_glow()
	_draw_teacher_desk()
	_draw_wall_outlet()
	_draw_ring_light()
	_draw_camera()
	_draw_microphone()
	_draw_adapter()
	_draw_cables()
	_draw_hub()
	_draw_laptop()
	_draw_drag_plug()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.045, 0.050, 0.058, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.50, 0.58, 0.62, 0.40), 1.5)


func _draw_wall() -> void:
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 344.0), Color("39434c"))
	draw_rect(Rect2(0.0, 416.0, SIZE.x, 54.0), Color("2c343c"))
	draw_line(Vector2(0.0, 416.0), Vector2(SIZE.x, 416.0), Color(0.20, 0.25, 0.29, 0.6), 1.5)
	for i in range(1, 6):
		var x := float(i) * 213.0
		draw_line(Vector2(x, 72.0), Vector2(x, 416.0), Color(0.17, 0.21, 0.25, 0.35), 1.0)
	draw_line(Vector2(0.0, 470.0), Vector2(SIZE.x, 470.0), Color(0.10, 0.12, 0.14, 0.9), 3.0)


func _draw_window() -> void:
	var frame := Rect2(58.0, 150.0, 168.0, 190.0)
	draw_rect(frame.grow(6.0), Color("4e463a"))
	var sky := Rect2(64.0, 156.0, 156.0, 178.0)
	var progress := clampf((_room.minutes - float(Classroom.START_MINUTES)) / 14.0, 0.0, 1.0)
	var top := Color("141d30").lerp(Color("1b2a44"), progress)
	var bottom := Color("34405a").lerp(Color("6b5b58"), progress)
	var bands := 10
	for i in bands:
		var t := float(i) / float(bands - 1)
		draw_rect(Rect2(sky.position.x, sky.position.y + sky.size.y / float(bands) * float(i),
			sky.size.x, sky.size.y / float(bands) + 1.0), top.lerp(bottom, t))
	draw_rect(Rect2(sky.position.x, sky.end.y - 18.0, sky.size.x, 18.0), Color(0.85, 0.62, 0.42, 0.10))
	draw_line(Vector2(sky.position.x + sky.size.x * 0.5, sky.position.y), Vector2(sky.position.x + sky.size.x * 0.5, sky.end.y), Color("3a342b"), 4.0)
	draw_line(Vector2(sky.position.x, sky.position.y + sky.size.y * 0.48), Vector2(sky.end.x, sky.position.y + sky.size.y * 0.48), Color("3a342b"), 4.0)
	draw_rect(frame, Color("3a342b"), false, 3.0)


func _draw_blackboard() -> void:
	draw_rect(Rect2(330.0, 152.0, 620.0, 282.0), Color("6b5138"))
	draw_rect(Rect2(340.0, 162.0, 600.0, 262.0), Color("1d2a25"))
	draw_line(Vector2(382.0, 222.0), Vector2(520.0, 214.0), Color(0.80, 0.85, 0.80, 0.035), 12.0)
	draw_line(Vector2(722.0, 382.0), Vector2(862.0, 374.0), Color(0.80, 0.85, 0.80, 0.035), 12.0)
	_text_center(640.0, 258.0, "开学第一课", 46, Color(0.92, 0.90, 0.83, 0.92))
	_text_center(640.0, 312.0, "2020 · 2 · 17", 20, Color(0.80, 0.78, 0.70, 0.70))
	draw_rect(Rect2(340.0, 424.0, 600.0, 7.0), Color("4a3a2c"))
	draw_line(Vector2(470.0, 421.0), Vector2(492.0, 421.0), Color("dcd8c8"), 4.0)
	draw_line(Vector2(500.0, 421.0), Vector2(514.0, 421.0), Color("dcd8c8"), 4.0)
	_text_center(640.0, 138.0, "红专并进 · 理实交融", 20, Color(0.72, 0.66, 0.55, 0.85))


func _draw_clock() -> void:
	var c := Vector2(1082.0, 190.0)
	draw_circle(c, 46.0, Color("22282d"))
	draw_circle(c, 42.0, Color("ddd5c2"))
	for i in 12:
		var a := TAU * float(i) / 12.0
		draw_line(c + Vector2.RIGHT.rotated(a) * 35.0, c + Vector2.RIGHT.rotated(a) * 40.0, Color("444038"), 2.0)
	var minute_angle := fmod(_room.minutes, 60.0) / 60.0 * TAU - PI / 2.0
	var hour_angle := fmod(_room.minutes, 720.0) / 720.0 * TAU - PI / 2.0
	draw_line(c, c + Vector2.RIGHT.rotated(hour_angle) * 20.0, Color("33302a"), 4.0)
	draw_line(c, c + Vector2.RIGHT.rotated(minute_angle) * 31.0, Color("33302a"), 2.4)
	draw_circle(c, 3.5, Color("8a2f24"))
	_text_center(c.x, c.y + 58.0, Classroom.clock_text(_room.minutes), 13, Color(0.78, 0.74, 0.62, 0.8))


func _draw_bell() -> void:
	var shake := 0.0
	var ringing := _bell_rung and _result_timer > 0.35 and _result_timer < 1.6
	if ringing:
		shake = sin(_elapsed * 42.0) * 2.2
	var o := Vector2(shake, 0.0)
	draw_rect(Rect2(1056.0, 298.0, 52.0, 46.0), Color("3a3f44"))
	draw_rect(Rect2(1059.0, 301.0, 46.0, 40.0), Color("2b2f33"))
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(1074.0 + 8.0 * side, 318.0) + o, 9.0, Color("6b5a3f"))
		draw_circle(Vector2(1074.0 + 8.0 * side, 318.0) + o, 5.2, Color("3f3528"))
	draw_circle(Vector2(1082.0, 337.0) + o, 3.0, Color("8a2f24") if _bell_rung else Color("4a4f54"))
	if ringing:
		for i in 2:
			draw_arc(Vector2(1082.0, 318.0) + o, 30.0 + 8.0 * float(i), -0.6, 0.6, 12,
				Color(1.0, 0.85, 0.55, 0.35 - 0.10 * float(i)), 1.6)


func _draw_floor() -> void:
	draw_rect(Rect2(0.0, 470.0, SIZE.x, 250.0), Color("242a2e"))
	for i in range(1, 6):
		var y := 470.0 + float(i) * 42.0
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.16, 0.19, 0.21, 0.5), 1.0)
	for x in [80.0, 220.0, 360.0, 500.0, 640.0, 780.0, 920.0, 1060.0, 1200.0]:
		draw_line(Vector2(640.0 + (x - 640.0) * 0.35, 470.0), Vector2(x, 720.0),
			Color(0.16, 0.19, 0.21, 0.35), 1.0)


func _draw_empty_desks() -> void:
	_draw_desk(Vector2(132.0, 498.0), 0.78)
	_draw_desk(Vector2(224.0, 498.0), 0.78)
	_draw_desk(Vector2(116.0, 556.0), 1.0)
	_draw_desk(Vector2(220.0, 556.0), 1.0)
	_draw_desk(Vector2(1150.0, 498.0), 0.78)
	_draw_desk(Vector2(1234.0, 498.0), 0.78)
	_draw_desk(Vector2(1148.0, 556.0), 1.0)
	_draw_desk(Vector2(1236.0, 556.0), 1.0)


func _draw_desk(pos: Vector2, s: float) -> void:
	var w := 86.0 * s
	var h := 14.0 * s
	draw_rect(Rect2(pos.x - w * 0.30, pos.y - 34.0 * s, w * 0.60, 20.0 * s), Color("2c2620"))
	draw_line(Vector2(pos.x - w * 0.26, pos.y - 14.0 * s), Vector2(pos.x - w * 0.26, pos.y), Color("2c2620"), 3.0 * s)
	draw_line(Vector2(pos.x + w * 0.26, pos.y - 14.0 * s), Vector2(pos.x + w * 0.26, pos.y), Color("2c2620"), 3.0 * s)
	draw_rect(Rect2(pos.x - w * 0.5, pos.y, w, h), Color("3d332a"))
	draw_line(Vector2(pos.x - w * 0.5, pos.y), Vector2(pos.x + w * 0.5, pos.y), Color("57493a"), 1.6 * s)
	draw_line(Vector2(pos.x - w * 0.5 + 6.0 * s, pos.y + h), Vector2(pos.x - w * 0.5 + 4.0 * s, pos.y + h + 26.0 * s), Color("2a241e"), 3.0 * s)
	draw_line(Vector2(pos.x + w * 0.5 - 6.0 * s, pos.y + h), Vector2(pos.x + w * 0.5 - 4.0 * s, pos.y + h + 26.0 * s), Color("2a241e"), 3.0 * s)


func _draw_light_glow() -> void:
	if not _light_on:
		return
	for r in [58.0, 88.0, 120.0]:
		draw_circle(RING_CENTER, r, Color(1.0, 0.88, 0.62, 0.045))


func _draw_teacher_desk() -> void:
	var surface := PackedVector2Array([
		Vector2(360.0, 490.0), Vector2(920.0, 490.0), Vector2(980.0, 640.0), Vector2(300.0, 640.0),
	])
	draw_colored_polygon(surface, Color("4a3b2b"))
	draw_line(Vector2(360.0, 490.0), Vector2(920.0, 490.0), Color("6a563f"), 3.0)
	draw_line(Vector2(300.0, 640.0), Vector2(980.0, 640.0), Color("2a2119"), 2.0)
	for i in 4:
		var y := 512.0 + float(i) * 28.0
		draw_line(Vector2(330.0 + float(i) * 6.0, y), Vector2(950.0 - float(i) * 4.0, y + 6.0),
			Color(0.30, 0.23, 0.15, 0.25), 1.2)
	var front := PackedVector2Array([
		Vector2(300.0, 640.0), Vector2(980.0, 640.0), Vector2(1000.0, 700.0), Vector2(280.0, 700.0),
	])
	draw_colored_polygon(front, Color("33291f"))
	draw_line(Vector2(300.0, 640.0), Vector2(280.0, 700.0), Color("241c15"), 2.0)
	draw_line(Vector2(980.0, 640.0), Vector2(1000.0, 700.0), Color("241c15"), 2.0)
	for x in [420.0, 640.0, 860.0]:
		draw_line(Vector2(x, 648.0), Vector2(x - 14.0, 698.0), Color(0.12, 0.09, 0.07, 0.6), 1.2)
	for x in [500.0, 780.0]:
		draw_line(Vector2(x - 26.0, 668.0), Vector2(x + 26.0, 664.0), Color("5c4a36"), 2.4)


func _draw_wall_outlet() -> void:
	var r := Rect2(104.0, 372.0, 46.0, 34.0)
	draw_rect(r, Color("cfc9b8"))
	draw_rect(Rect2(107.0, 375.0, 40.0, 28.0), Color("b8b2a2"))
	draw_rect(Rect2(112.0, 380.0, 14.0, 11.0), Color("2c3238"))
	draw_line(Vector2(114.0, 383.0), Vector2(124.0, 383.0), Color("8a949c"), 1.2)
	draw_line(Vector2(114.0, 386.0), Vector2(124.0, 386.0), Color("8a949c"), 1.2)
	draw_circle(Vector2(137.0, 386.0), 4.5, Color("2c3238"))
	draw_line(Vector2(135.0, 384.5), Vector2(135.0, 387.5), Color("8a949c"), 1.2)
	draw_line(Vector2(139.0, 384.5), Vector2(139.0, 387.5), Color("8a949c"), 1.2)


func _draw_ring_light() -> void:
	draw_line(Vector2(415.0, 466.0), Vector2(415.0, 522.0), Color("3a3f44"), 5.0)
	draw_line(Vector2(391.0, 525.0), Vector2(439.0, 525.0), Color("2b2f33"), 7.0)
	var ring_color := Color("ffe9b4") if _light_on else Color("b9b5a8")
	draw_arc(RING_CENTER, 33.0, 0.0, TAU, 48, ring_color, 9.0, true)
	draw_arc(RING_CENTER, 33.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.16 if _light_on else 0.05), 3.0, true)
	if _light_on:
		draw_circle(RING_CENTER, 27.0, Color(1.0, 0.93, 0.72, 0.10))
		draw_circle(RING_CENTER, 15.0, Color(1.0, 0.97, 0.86, 0.16))
	draw_rect(Rect2(403.0, 486.0, 24.0, 16.0), Color("2b2f33"))
	draw_circle(Vector2(415.0, 494.0), 3.2, Color("7fe0a0") if _light_on else Color("5c2a24"))


func _draw_camera() -> void:
	draw_line(Vector2(1024.0, 424.0), Vector2(992.0, 544.0), Color("2f3438"), 4.0)
	draw_line(Vector2(1024.0, 424.0), Vector2(1056.0, 544.0), Color("2f3438"), 4.0)
	draw_line(Vector2(1024.0, 424.0), Vector2(1024.0, 548.0), Color("2f3438"), 4.0)
	draw_line(Vector2(1005.0, 500.0), Vector2(1043.0, 500.0), Color("24282c"), 3.0)
	draw_rect(Rect2(1010.0, 400.0, 28.0, 12.0), Color("2f3438"))
	draw_rect(Rect2(1006.0, 392.0, 36.0, 18.0), Color("3a4046"))
	draw_circle(Vector2(1024.0, 401.0), 9.0, Color("14181c"))
	draw_circle(Vector2(1024.0, 401.0), 5.0, Color("4a6f8c"))
	draw_circle(Vector2(1024.0, 401.0), 2.0, Color("9fc4dc"))
	var live := _phase == Phase.ENDING and _won
	draw_circle(Vector2(1036.0, 396.0), 2.0, Color("7fe0a0") if live else Color("8a2f24"))


func _draw_microphone() -> void:
	draw_line(Vector2(846.0, 556.0), Vector2(886.0, 556.0), Color("2b2f33"), 5.0)
	draw_line(Vector2(866.0, 556.0), Vector2(866.0, 516.0), Color("2f3438"), 4.0)
	draw_circle(Vector2(866.0, 494.0), 8.0, Color("3a4046"))
	draw_rect(Rect2(858.0, 494.0, 16.0, 14.0), Color("3a4046"))
	draw_circle(Vector2(866.0, 508.0), 8.0, Color("3a4046"))
	for i in 3:
		draw_line(Vector2(859.0, 496.0 + float(i) * 4.0), Vector2(873.0, 496.0 + float(i) * 4.0),
			Color(0.12, 0.15, 0.17, 0.7), 1.0)


func _draw_adapter() -> void:
	draw_rect(Rect2(930.0, 518.0, 34.0, 22.0), Color("22262a"))
	draw_rect(Rect2(930.0, 518.0, 34.0, 6.0), Color("31363b"))
	draw_line(Vector2(964.0, 526.0), Vector2(982.0, 530.0), Color("454b51"), 2.0)


func _draw_cables() -> void:
	for cable in CABLE_TYPES:
		var source: Vector2 = CABLE_SOURCES[cable]
		var target: Vector2
		if _dragging == cable:
			target = _drag_point
		elif _room.cable_connected(cable):
			target = PORT_POINTS[cable]
		else:
			target = LOOSE_ENDS[cable]
		_draw_cable(source, target, CABLE_COLORS[cable], float(CABLE_SAGS[cable]))
		if not _room.cable_connected(cable) and _dragging != cable:
			_draw_plug(str(cable), target)


func _draw_cable(source: Vector2, target: Vector2, color: Color, sag: float) -> void:
	var points := PackedVector2Array()
	var mid := source.lerp(target, 0.5) + Vector2(0.0, sag)
	for i in 17:
		var t := float(i) / 16.0
		var u := 1.0 - t
		points.append(source * (u * u) + mid * (2.0 * u * t) + target * (t * t))
	draw_polyline(points, Color(0.05, 0.06, 0.07, 0.6), 4.0, true)
	draw_polyline(points, color, 2.2, true)


func _draw_plug(cable: String, p: Vector2) -> void:
	match cable:
		"power":
			draw_rect(Rect2(p.x - 6.0, p.y - 5.0, 12.0, 12.0), Color("23272b"))
			draw_line(Vector2(p.x - 3.0, p.y - 5.0), Vector2(p.x - 3.0, p.y - 11.0), Color("9aa4aa"), 2.0)
			draw_line(Vector2(p.x + 3.0, p.y - 5.0), Vector2(p.x + 3.0, p.y - 11.0), Color("9aa4aa"), 2.0)
		"net":
			draw_rect(Rect2(p.x - 7.0, p.y - 5.0, 14.0, 10.0), Color("9fb4bd"))
			draw_rect(Rect2(p.x - 4.0, p.y - 8.0, 8.0, 4.0), Color("8a9ea7"))
			draw_line(Vector2(p.x - 7.0, p.y + 5.0), Vector2(p.x + 7.0, p.y + 5.0), Color("7c8f98"), 1.6)
		"usb":
			draw_rect(Rect2(p.x - 7.0, p.y - 4.0, 12.0, 8.0), Color("c9d6e4"))
			draw_rect(Rect2(p.x + 5.0, p.y - 2.0, 4.0, 4.0), Color("9fb4c8"))
		"audio":
			draw_circle(p, 4.5, Color("c9cfd2"))
			draw_line(Vector2(p.x, p.y - 4.0), Vector2(p.x, p.y - 9.0), Color("b8bec2"), 2.0)


func _draw_hub() -> void:
	draw_rect(HUB_RECT, Color("1c2126"))
	draw_rect(HUB_RECT, Color("3a4248"), false, 1.6)
	for i in range(1, 4):
		var x := HUB_RECT.position.x + HUB_RECT.size.x / 4.0 * float(i)
		draw_line(Vector2(x, HUB_RECT.position.y + 4.0), Vector2(x, HUB_RECT.end.y - 18.0),
			Color(0.24, 0.28, 0.32, 0.8), 1.0)
	for cable in CABLE_TYPES:
		var p: Vector2 = PORT_POINTS[cable]
		var cell := Rect2(p.x - 23.0, HUB_RECT.position.y + 2.0, 46.0, HUB_RECT.size.y - 4.0)
		var highlight: bool = _dragging == str(cable)
		if _room.cable_connected(cable):
			draw_rect(cell, Color(0.35, 0.62, 0.45, 0.18))
		if highlight:
			var pulse := 0.5 + 0.5 * sin(_elapsed * 6.0)
			draw_rect(cell, Color(0.60, 0.90, 0.70, 0.18 + 0.12 * pulse), false, 2.0)
		var icon_color := Color("cfd8de") if (highlight or _room.cable_connected(cable)) else Color("7d878e")
		_draw_port_icon(str(cable), p, icon_color)
		_text_center(p.x, HUB_RECT.end.y - 5.0, PORT_LABELS[cable], 11, Color(0.62, 0.68, 0.72, 0.9))


func _draw_port_icon(cable: String, p: Vector2, color: Color) -> void:
	match cable:
		"power":
			draw_arc(p, 5.0, 0.0, TAU, 16, color, 1.6, true)
			draw_line(Vector2(p.x - 2.0, p.y - 5.0), Vector2(p.x - 2.0, p.y - 9.0), color, 1.4)
			draw_line(Vector2(p.x + 2.0, p.y - 5.0), Vector2(p.x + 2.0, p.y - 9.0), color, 1.4)
		"net":
			draw_rect(Rect2(p.x - 6.0, p.y - 4.0, 12.0, 8.0), color, false, 1.4)
			draw_line(Vector2(p.x - 3.0, p.y - 4.0), Vector2(p.x - 3.0, p.y - 1.0), color, 1.0)
			draw_line(Vector2(p.x + 1.0, p.y - 4.0), Vector2(p.x + 1.0, p.y - 1.0), color, 1.0)
		"usb":
			draw_line(Vector2(p.x, p.y + 5.0), Vector2(p.x, p.y - 5.0), color, 1.4)
			draw_circle(Vector2(p.x, p.y + 5.0), 1.8, color)
			draw_line(Vector2(p.x, p.y - 2.0), Vector2(p.x - 4.0, p.y - 5.0), color, 1.2)
			draw_line(Vector2(p.x, p.y + 1.0), Vector2(p.x + 4.0, p.y - 2.0), color, 1.2)
		"audio":
			draw_arc(p + Vector2(0.0, 2.0), 5.0, PI, TAU, 12, color, 1.5, true)
			draw_line(Vector2(p.x - 5.0, p.y + 2.0), Vector2(p.x - 5.0, p.y + 5.0), color, 1.4)
			draw_line(Vector2(p.x + 5.0, p.y + 2.0), Vector2(p.x + 5.0, p.y + 5.0), color, 1.4)


func _draw_laptop() -> void:
	draw_rect(SCREEN_RECT, Color("14181c"))
	draw_rect(SCREEN_INNER, Color("0a0f13"))
	if _phase == Phase.ENDING and _won:
		_draw_live_room(SCREEN_INNER)
	elif _room.all_connected() and _light_on:
		_draw_start_prompt(SCREEN_INNER)
	elif _room.all_connected():
		_draw_screen_hint(SCREEN_INNER, "补光灯未开\n\n天还没亮")
	else:
		_draw_screen_hint(SCREEN_INNER, "直播未开始\n\n线还没接齐")
	draw_rect(LAPTOP_BASE, Color("3a424a"))
	draw_rect(Rect2(LAPTOP_BASE.position.x, LAPTOP_BASE.position.y, LAPTOP_BASE.size.x, 4.0), Color("4b545d"))
	draw_line(Vector2(LAPTOP_BASE.position.x + 30.0, LAPTOP_BASE.end.y - 6.0),
		Vector2(LAPTOP_BASE.end.x - 30.0, LAPTOP_BASE.end.y - 6.0), Color("565f68"), 2.0)


func _draw_screen_hint(screen: Rect2, text: String) -> void:
	var lines := text.split("\n")
	for i in lines.size():
		_text_center(screen.get_center().x, screen.position.y + 46.0 + float(i) * 20.0, lines[i], 13,
			Color(0.45, 0.52, 0.58, 0.8))
	_text(screen.position + Vector2(screen.size.x - 30.0, 14.0), Classroom.clock_text(_room.minutes), 9,
		Color(0.38, 0.45, 0.50, 0.8))


func _draw_start_prompt(screen: Rect2) -> void:
	draw_rect(screen, Color(0.04, 0.09, 0.07))
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.4)
	var pill := Rect2(screen.get_center().x - 52.0, screen.position.y + 34.0, 104.0, 30.0)
	draw_rect(pill, Color(0.16, 0.52, 0.34, 0.30 + 0.16 * pulse))
	draw_rect(pill, Color(0.45, 0.85, 0.60, 0.75), false, 1.6)
	_text_center(pill.get_center().x, pill.get_center().y + 5.0, "进入直播间", 14, Color("d8f0e0"))
	_text_center(screen.get_center().x, screen.position.y + 86.0, "点屏幕开播", 11, Color(0.55, 0.70, 0.62, 0.85))


func _draw_live_room(screen: Rect2) -> void:
	draw_rect(screen, Color("0d1712"))
	draw_circle(screen.position + Vector2(10.0, 9.0), 3.0, Color("7fe0a0"))
	_text(screen.position + Vector2(17.0, 13.0), "直播中", 9, Color("a8e0bd"))
	var joined := clampi(int(_ending_time / 0.42), 0, 6)
	_text(Vector2(screen.end.x - 18.0 - 46.0, screen.position.y + 13.0), "在线 %d" % joined, 9, Color("a8e0bd"))
	var gap := 4.0
	var w := (screen.size.x - 12.0 - gap * 2.0) / 3.0
	var h := (screen.size.y - 22.0 - gap) / 2.0
	for i in 6:
		var col := i % 3
		var row := i / 3
		var cell := Rect2(screen.position.x + 6.0 + (w + gap) * float(col),
			screen.position.y + 20.0 + (h + gap) * float(row), w, h)
		draw_rect(cell, Color("16211c"))
		if i < joined:
			draw_rect(cell, Color(0.20, 0.38, 0.28, 0.35))
			draw_circle(Vector2(cell.get_center().x, cell.position.y + h * 0.40), h * 0.16, Color("8fa39a"))
			draw_rect(Rect2(cell.get_center().x - w * 0.22, cell.position.y + h * 0.62, w * 0.44, h * 0.20), Color("8fa39a"))
			draw_circle(cell.position + Vector2(w - 6.0, 6.0), 2.0, Color("7fe0a0"))
		else:
			_text_center(cell.get_center().x, cell.get_center().y + 4.0, "…", 11, Color(0.40, 0.48, 0.44, 0.7))


func _draw_drag_plug() -> void:
	if _dragging.is_empty() or _phase != Phase.PREP:
		return
	var port: Vector2 = PORT_POINTS[_dragging]
	if _drag_point.distance_to(port) <= PORT_RADIUS:
		draw_arc(port, 16.0, 0.0, TAU, 24, Color("8fe6a8"), 2.0, true)
	_draw_plug(_dragging, _drag_point)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _text_center(center_x: float, baseline_y: float, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(center_x - width * 0.5, baseline_y), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
