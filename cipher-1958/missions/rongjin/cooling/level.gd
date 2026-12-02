extends Control

const Fridge = preload("./fridge.gd")
const SIZE := Fridge.SIZE
const ANCHOR_POINTS := {
	"flange": Vector2(446, 200),
	"loom": Vector2(700, 306),
	"vacuum": Vector2(716, 420),
	"stage": Vector2(560, 490),
}
const ANCHOR_LABELS := {
	"flange": "复紧法兰",
	"loom": "接衰减",
	"vacuum": "抽真空",
	"stage": "减振",
}
const LABEL_OFFSETS := {
	"flange": Vector2(-37, -46),
	"loom": Vector2(16, -10),
	"vacuum": Vector2(16, -10),
	"stage": Vector2(68, 16),
}
const HEAT_RADIUS := 30.0
const CHIP_CENTER := Vector2(560, 526)
const CHIP_PICK := 42.0
const SCREEN_RECT := Rect2(904, 300, 252, 140)
const SAMPLE_DURATION := 3.8
const ENDING_WIN := 3.0
const ENDING_LOSE := 2.4
const PLATE_WIDTHS: Array[float] = [252.0, 226.0, 196.0, 166.0, 130.0]
const PLATE_TOPS: Array[float] = [246.0, 298.0, 348.0, 396.0, 440.0]

enum Phase { COOLING, SAMPLING, ENDING, FINISHED }

var _phase := Phase.COOLING
var _won := false
var _failure := ""
var _result_timer := 0.0
var _sample_timer := 0.0
var _elapsed := 0.0
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _toast_tween: Tween
var _last_warn := false
var _first_heat := true
var _last_active := 0
var _flash_anchor := ""
var _flash_timer := 0.0

@onready var _room: Fridge = $Room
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
	_fit_scene()
	_show_stock()
	_update_status()
	_show_toast("《物理评论快报》的封面论文今天上线。把祖冲之三号降到十毫开尔文，天亮前跑完最后一组采样", 5.4)


func _fit_scene() -> void:
	_scene_scale = minf(size.x / SIZE.x, size.y / SIZE.y)
	_scene_offset = (size - SIZE * _scene_scale) * 0.5
	queue_redraw()


func _input(event: InputEvent) -> void:
	var handled := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed:
			handled = _pointer_press(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		handled = _pointer_press(event.position)
	if handled:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()
	elif not event.is_echo() and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		_restart()


func _pointer_press(position: Vector2) -> bool:
	if _scene_scale <= 0.0 or _phase != Phase.COOLING:
		return false
	var point := (position - _scene_offset) / _scene_scale
	for anchor in Fridge.ANCHORS:
		if _room.active.has(anchor) and point.distance_to(ANCHOR_POINTS[anchor]) <= HEAT_RADIUS:
			_clear_heat(str(anchor))
			return true
	if _room.cold() and (point.distance_to(CHIP_CENTER) <= CHIP_PICK or SCREEN_RECT.has_point(point)):
		_begin_sampling()
		return true
	return false


func _clear_heat(anchor: String) -> void:
	if not _room.clear_event(anchor):
		return
	Sfx.play("click")
	_flash_anchor = anchor
	_flash_timer = 0.55
	_show_toast("「%s」处理好了 · 降温快了一点" % ANCHOR_LABELS[anchor], 1.1)
	_update_status()
	queue_redraw()


func _on_cold() -> void:
	Sfx.play("target", 0.5)
	_show_toast("十毫开尔文 · 点芯片，跑随机线路采样", 3.0)
	_show_stock()
	_update_status()


func _begin_sampling() -> void:
	if _phase != Phase.COOLING or not _room.cold():
		return
	_phase = Phase.SAMPLING
	_sample_timer = SAMPLE_DURATION
	Sfx.play("open")
	_show_toast("采样开始 · 105 个比特跑随机线路", 2.6)
	_update_status()


func _win() -> void:
	_phase = Phase.ENDING
	_won = true
	_failure = ""
	_result_timer = ENDING_WIN
	Sfx.play("win")
	_show_toast("采样跑完 · 封面论文的数据齐了", 2.8)
	_show_stock()
	_update_status()


func _time_out() -> void:
	_phase = Phase.ENDING
	_won = false
	_failure = "天亮前，样品腔还停在 %s" % Fridge.format_temp(_room.temperature())
	_result_timer = ENDING_LOSE
	Sfx.play("target", 0.5)
	_show_toast(_failure, 2.8)
	_show_stock()
	_update_status()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	queue_redraw()
	if _phase == Phase.FINISHED:
		return
	if _phase == Phase.COOLING:
		_room.advance(delta)
		for event in _room.take_events():
			if event.has("cold"):
				_on_cold()
			elif event.has("time_out"):
				_time_out()
		if _room.active.size() > _last_active:
			if _first_heat:
				_first_heat = false
				Sfx.play("impact", 0.18)
				_show_toast("热噪起来了 · 点掉它，降温才不会变慢", 2.6)
		_last_active = _room.active.size()
		_show_stock()
		_update_status()
	elif _phase == Phase.SAMPLING:
		_sample_timer -= delta
		_show_stock()
		_update_status()
		if _sample_timer <= 0.0:
			_win()
	else:
		_result_timer -= delta
		if _result_timer <= 0.0:
			_finish(_won, _failure)


func _finish(won: bool, failure_title: String) -> void:
	if _phase == Phase.FINISHED:
		return
	_phase = Phase.FINISHED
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
	_stock.text = "温度  ·  %s" % Fridge.format_temp(_room.temperature())


func _update_status() -> void:
	if _phase == Phase.FINISHED:
		return
	var text := ""
	if _phase == Phase.ENDING:
		text = "采样完成 · 封面图有数据了" if _won else "时间到了 · 没冷下来"
	elif _phase == Phase.SAMPLING:
		text = "采样中 · 等它跑完"
	elif _room.cold():
		text = "十毫开尔文 · 点芯片跑采样"
	else:
		text = "降温中 · 点掉热噪"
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f1316"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_room()
	_draw_poster()
	_draw_rack()
	_draw_gas()
	_draw_fridge()
	_draw_heat_events()
	_draw_chip_ready()
	_draw_gauge()
	_draw_console()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.045, 0.050, 0.058, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.50, 0.58, 0.62, 0.40), 1.5)


func _draw_room() -> void:
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 344.0), Color("2a333a"))
	for i in range(1, 7):
		var x := float(i) * (SIZE.x / 7.0)
		draw_line(Vector2(x, 72.0), Vector2(x, 416.0), Color(0.16, 0.20, 0.23, 0.45), 1.0)
	draw_rect(Rect2(0.0, 416.0, SIZE.x, 54.0), Color("232b31"))
	draw_line(Vector2(0.0, 416.0), Vector2(SIZE.x, 416.0), Color(0.14, 0.17, 0.20, 0.70), 1.5)
	draw_rect(Rect2(0.0, 470.0, SIZE.x, 250.0), Color("171d21"))
	draw_rect(Rect2(0.0, 84.0, SIZE.x, 14.0), Color("1c2429"))
	for i in range(16):
		var x := 40.0 + float(i) * 80.0
		draw_line(Vector2(x, 84.0), Vector2(x, 98.0), Color(0.10, 0.12, 0.14, 0.80), 1.0)
	for x in [320.0, 900.0]:
		draw_rect(Rect2(x - 60.0, 80.0, 120.0, 5.0), Color(0.78, 0.86, 0.82, 0.55))
		draw_circle(Vector2(x, 96.0), 120.0, Color(0.65, 0.78, 0.72, 0.020))
	for i in range(1, 6):
		var y := 470.0 + float(i) * 42.0
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.10, 0.13, 0.15, 0.55), 1.0)
	for x in [80.0, 220.0, 360.0, 500.0, 640.0, 780.0, 920.0, 1060.0, 1200.0]:
		draw_line(Vector2(640.0 + (x - 640.0) * 0.35, 470.0), Vector2(x, 720.0),
			Color(0.10, 0.13, 0.15, 0.45), 1.0)
	draw_rect(Rect2(1204.0, 372.0, 48.0, 30.0), Color("20282d"))
	for i in range(4):
		draw_line(Vector2(1210.0, 377.0 + float(i) * 6.0), Vector2(1246.0, 377.0 + float(i) * 6.0),
			Color(0.12, 0.15, 0.17, 0.80), 1.2)


func _draw_poster() -> void:
	var frame := Rect2(86.0, 118.0, 148.0, 104.0)
	draw_rect(Rect2(frame.position + Vector2(4.0, 5.0), frame.size), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(frame, Color("3a3228"))
	draw_rect(Rect2(92.0, 124.0, 136.0, 92.0), Color("e6ddc8"))
	draw_line(Vector2(98.0, 139.0), Vector2(222.0, 139.0), Color("2b2a26"), 2.0)
	_text(Vector2(98.0, 134.0), "PRL", 17, Color("2b2a26"))
	_text_center(160.0, 153.0, "PHYSICAL REVIEW LETTERS", 6, Color(0.25, 0.24, 0.22, 0.90))
	for row in 4:
		for col in 6:
			var c := Vector2(112.0 + float(col) * 17.0, 168.0 + float(row) * 11.0)
			draw_circle(c, 2.2, Color(0.16, 0.38, 0.32, 0.90) if (row + col) % 3 != 0
				else Color(0.55, 0.52, 0.45, 0.60))
	_text_center(160.0, 212.0, "Zuchongzhi 3.0", 6, Color(0.25, 0.24, 0.22, 0.80))


func _draw_rack() -> void:
	_ellipse(Vector2(162.0, 566.0), 102.0, 10.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(72.0, 244.0, 180.0, 316.0), Color("20282d"))
	draw_rect(Rect2(72.0, 244.0, 180.0, 26.0), Color("171e22"))
	_text_center(162.0, 263.0, "微波测控", 13, Color(0.62, 0.72, 0.68, 0.95))
	for unit in 4:
		var top := 276.0 + float(unit) * 58.0
		draw_rect(Rect2(80.0, top, 164.0, 50.0), Color("283137"))
		draw_rect(Rect2(90.0, top + 8.0, 92.0, 30.0), Color("0a1512"))
		var points := PackedVector2Array()
		for i in 15:
			var t := float(i) / 14.0
			points.append(Vector2(93.0 + t * 86.0,
				top + 23.0 + sin(t * TAU * (1.5 + float(unit) * 0.5) + _elapsed * 1.6) * 6.0))
		draw_polyline(points, Color(0.45, 0.82, 0.68, 0.65), 1.2, true)
		draw_circle(Vector2(196.0, top + 16.0), 5.0, Color("454f55"))
		draw_line(Vector2(196.0, top + 16.0), Vector2(193.0, top + 12.0), Color("c9d2d0"), 1.2)
		draw_circle(Vector2(214.0, top + 16.0), 5.0, Color("454f55"))
		draw_line(Vector2(214.0, top + 16.0), Vector2(217.0, top + 20.0), Color("c9d2d0"), 1.2)
		draw_circle(Vector2(198.0, top + 38.0), 2.2, Color(0.48, 0.90, 0.62, 0.90))
		draw_circle(Vector2(210.0, top + 38.0), 2.2, Color(0.85, 0.62, 0.30, 0.90))
	for i in range(5):
		draw_line(Vector2(90.0, 516.0 + float(i) * 7.0), Vector2(234.0, 516.0 + float(i) * 7.0),
			Color(0.10, 0.13, 0.15, 0.70), 2.0)
	draw_rect(Rect2(80.0, 560.0, 16.0, 10.0), Color("141a1e"))
	draw_rect(Rect2(228.0, 560.0, 16.0, 10.0), Color("141a1e"))


func _draw_gas() -> void:
	_ellipse(Vector2(328.0, 532.0), 54.0, 8.0, Color(0.0, 0.0, 0.0, 0.30))
	_text_center(330.0, 314.0, "氦-3 / 氦-4", 12, Color(0.58, 0.66, 0.62, 0.90))
	for cylinder in [
		{"body": Rect2(288.0, 340.0, 36.0, 186.0), "cap": Vector2(306.0, 340.0), "r": 18.0},
		{"body": Rect2(334.0, 356.0, 32.0, 170.0), "cap": Vector2(350.0, 356.0), "r": 16.0},
	]:
		var body: Rect2 = cylinder["body"]
		var cap: Vector2 = cylinder["cap"]
		draw_circle(cap, float(cylinder["r"]), Color("58685f"))
		draw_rect(body, Color("58685f"))
		draw_line(Vector2(body.position.x + 6.0, body.position.y),
			Vector2(body.position.x + 6.0, body.end.y - 8.0), Color(0.78, 0.84, 0.80, 0.18), 3.0)
		draw_rect(Rect2(cap.x - 6.0, cap.y - 26.0, 12.0, 14.0), Color("a98a4f"))
		draw_circle(Vector2(cap.x, cap.y - 30.0), 5.0, Color("cfae66"))
	draw_rect(Rect2(284.0, 524.0, 44.0, 8.0), Color("1a2226"))
	draw_rect(Rect2(330.0, 524.0, 40.0, 8.0), Color("1a2226"))
	_draw_hose(Vector2(306.0, 310.0), Vector2(410.0, 220.0))
	_draw_hose(Vector2(350.0, 326.0), Vector2(412.0, 250.0))


func _draw_fridge() -> void:
	_ellipse(Vector2(560.0, 610.0), 196.0, 16.0, Color(0.0, 0.0, 0.0, 0.35))
	_draw_hose(Vector2(534.0, 126.0), Vector2(470.0, 96.0))
	_draw_hose(Vector2(586.0, 126.0), Vector2(650.0, 96.0))

	draw_rect(Rect2(396.0, 196.0, 12.0, 390.0), Color("525f67"))
	draw_rect(Rect2(712.0, 196.0, 12.0, 390.0), Color("525f67"))
	for post_x in [396.0, 712.0]:
		draw_line(Vector2(post_x + 2.0, 200.0), Vector2(post_x + 2.0, 582.0),
			Color(0.75, 0.82, 0.82, 0.22), 1.6)
	for y in [260.0, 380.0, 500.0]:
		draw_circle(Vector2(402.0, y), 2.0, Color("9aa7ab"))
		draw_circle(Vector2(718.0, y), 2.0, Color("9aa7ab"))

	draw_rect(Rect2(392.0, 584.0, 336.0, 22.0), Color("2f383e"))
	draw_line(Vector2(392.0, 584.0), Vector2(728.0, 584.0), Color("59666d"), 2.0)
	draw_rect(Rect2(410.0, 606.0, 28.0, 12.0), Color("1b2227"))
	draw_rect(Rect2(694.0, 606.0, 28.0, 12.0), Color("1b2227"))
	draw_rect(Rect2(500.0, 589.0, 120.0, 12.0), Color("222a2f"))
	_text_center(560.0, 599.0, "稀释制冷机", 9, Color(0.55, 0.60, 0.58, 0.85))

	draw_rect(Rect2(534.0, 112.0, 52.0, 12.0), Color("6f7a81"))
	draw_rect(Rect2(524.0, 122.0, 72.0, 64.0), Color("79858c"))
	draw_rect(Rect2(548.0, 186.0, 24.0, 12.0), Color("68747b"))
	for x in [534.0, 552.0, 572.0, 588.0]:
		draw_line(Vector2(x, 128.0), Vector2(x, 180.0), Color(0.20, 0.25, 0.27, 0.45), 2.0)
	draw_rect(Rect2(416.0, 198.0, 288.0, 16.0), Color("6a757e"))
	draw_line(Vector2(416.0, 198.0), Vector2(704.0, 198.0), Color(0.86, 0.90, 0.90, 0.35), 1.6)
	for i in 8:
		draw_circle(Vector2(430.0 + float(i) * 36.0, 206.0), 2.6, Color("39434a"))

	draw_rect(Rect2(556.0, 214.0, 8.0, 260.0), Color("8a6a36"))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		draw_line(Vector2(560.0 + side * 48.0, 214.0), Vector2(560.0 + side * 48.0, 468.0),
			Color(0.72, 0.56, 0.30, 0.65), 3.0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		for j in 3:
			var x := 560.0 + side * (34.0 + float(j) * 6.0)
			draw_line(Vector2(x, 214.0), Vector2(x, 470.0), Color(0.42, 0.60, 0.62, 0.30), 1.2)

	for i in PLATE_WIDTHS.size():
		var w := PLATE_WIDTHS[i]
		var top := PLATE_TOPS[i]
		var left := 560.0 - w * 0.5
		draw_rect(Rect2(left + 4.0, top + 9.0, w - 8.0, 4.0), Color(0.0, 0.0, 0.0, 0.22))
		draw_rect(Rect2(left, top, w, 9.0), Color("b98d4a"))
		draw_line(Vector2(left + 4.0, top + 1.0), Vector2(left + w - 4.0, top + 1.0), Color("e4c07c"), 1.6)
		draw_line(Vector2(left + 4.0, top + 8.0), Vector2(left + w - 4.0, top + 8.0), Color("7d5c2e"), 1.4)
		draw_circle(Vector2(left + 3.0, top + 4.5), 3.2, Color("8f6b34"))
		draw_circle(Vector2(left + w - 3.0, top + 4.5), 3.2, Color("8f6b34"))

	draw_rect(Rect2(510.0, 474.0, 100.0, 28.0), Color("b98d4a"))
	draw_line(Vector2(514.0, 476.0), Vector2(606.0, 476.0), Color("e4c07c"), 1.4)
	draw_line(Vector2(514.0, 500.0), Vector2(606.0, 500.0), Color("7d5c2e"), 1.4)
	draw_rect(Rect2(520.0, 502.0, 80.0, 8.0), Color("8a6a36"))
	draw_rect(Rect2(557.0, 500.0, 6.0, 10.0), Color("8a6a36"))

	draw_rect(Rect2(684.0, 294.0, 32.0, 24.0), Color("3b474e"))
	draw_line(Vector2(684.0, 300.0), Vector2(668.0, 300.0), Color("56646b"), 2.0)
	draw_line(Vector2(684.0, 312.0), Vector2(668.0, 312.0), Color("56646b"), 2.0)
	draw_circle(Vector2(720.0, 420.0), 12.0, Color("4a565e"))
	draw_circle(Vector2(720.0, 420.0), 6.0, Color("2a3338"))
	draw_line(Vector2(710.0, 408.0), Vector2(730.0, 432.0), Color("8a969c"), 2.0)

	draw_rect(Rect2(530.0, 508.0, 60.0, 36.0), Color("1d3a31"))
	draw_rect(Rect2(530.0, 508.0, 60.0, 36.0), Color("cfae66"), false, 1.4)
	for i in 5:
		var x := 538.0 + float(i) * 10.0
		draw_line(Vector2(x, 504.0), Vector2(x, 508.0), Color("cfae66"), 1.0)
		draw_line(Vector2(x, 544.0), Vector2(x, 548.0), Color("cfae66"), 1.0)
	draw_rect(Rect2(548.0, 518.0, 24.0, 16.0), Color("aebfc4"))
	for i in 3:
		draw_line(Vector2(552.0, 521.0 + float(i) * 4.0), Vector2(568.0, 521.0 + float(i) * 4.0),
			Color(0.20, 0.30, 0.32, 0.80), 0.8)

	var coldness := clampf((_room.progress - 0.55) / 0.45, 0.0, 1.0)
	if coldness > 0.0:
		for i in 3:
			draw_circle(CHIP_CENTER, 26.0 + 22.0 * float(i), Color(0.55, 0.85, 0.92, 0.03 * coldness))
		draw_arc(CHIP_CENTER, 30.0, 0.0, TAU, 40, Color(0.62, 0.90, 0.94, 0.30 * coldness), 1.4, true)


func _draw_heat_events() -> void:
	for anchor in Fridge.ANCHORS:
		var key := str(anchor)
		if not _room.active.has(key):
			continue
		var p: Vector2 = ANCHOR_POINTS[key]
		var pulse := 0.5 + 0.5 * sin(_elapsed * 7.0)
		draw_circle(p, 26.0 + 4.0 * pulse, Color(1.0, 0.55, 0.25, 0.10))
		draw_arc(p, 20.0 + 3.0 * pulse, 0.0, TAU, 32, Color(1.0, 0.62, 0.30, 0.85), 2.4, true)
		draw_circle(p, 3.8, Color(1.0, 0.78, 0.45, 0.95))
		var offset: Vector2 = LABEL_OFFSETS[key]
		var pill := Rect2(p + offset, Vector2(74.0, 20.0))
		draw_rect(pill, Color(0.08, 0.07, 0.06, 0.85))
		draw_rect(pill, Color(1.0, 0.62, 0.30, 0.65), false, 1.2)
		_text_center(pill.get_center().x, pill.position.y + 14.0, ANCHOR_LABELS[key], 12,
			Color(1.0, 0.86, 0.68))
	if _flash_timer > 0.0 and not _flash_anchor.is_empty():
		var fp: Vector2 = ANCHOR_POINTS[_flash_anchor]
		var t := _flash_timer / 0.55
		draw_arc(fp, 20.0 + (1.0 - t) * 16.0, 0.0, TAU, 32, Color(0.45, 0.92, 0.62, 0.70 * t), 2.2, true)


func _draw_chip_ready() -> void:
	if not _room.cold() or _phase != Phase.COOLING:
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.2)
	draw_arc(CHIP_CENTER, 34.0 + 5.0 * pulse, 0.0, TAU, 40,
		Color(0.55, 0.95, 0.72, 0.45 + 0.35 * pulse), 2.2, true)
	_text_center(CHIP_CENTER.x, CHIP_CENTER.y + 54.0, "点芯片", 12, Color(0.72, 0.95, 0.80, 0.90))


func _draw_gauge() -> void:
	var panel := Rect2(878.0, 116.0, 304.0, 152.0)
	draw_rect(Rect2(panel.position + Vector2(4.0, 5.0), panel.size), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(panel, Color("131b20"))
	draw_rect(panel, Color("3c4a50"), false, 1.6)
	draw_line(Vector2(896.0, 146.0), Vector2(1164.0, 146.0), Color(0.35, 0.44, 0.46, 0.50), 1.0)
	_text(Vector2(896.0, 140.0), "样品腔温度 · %s" % _room.stage_name(), 13, Color(0.68, 0.78, 0.74))
	var remaining := ceili(_room.window_remaining)
	var warn := remaining <= 10 and not _room.cold()
	_text_right(1164.0, 140.0, "窗口 %d s" % remaining, 12,
		Color("ff9a72") if warn else Color(0.60, 0.68, 0.64, 0.90))
	var temp_color := Color("a8e8c8") if _room.cold() else Color("f2c98a")
	_text_center(1030.0, 197.0, Fridge.format_temp(_room.temperature()), 44, temp_color)

	var ranges: Array[float] = [0.1739, 0.2449, 0.5812]
	var names: Array[String] = ["预冷", "脉管", "稀释"]
	var x := 896.0
	for i in 3:
		var w := 268.0 * ranges[i]
		var from := 0.0
		if i == 1:
			from = 0.1739
		elif i == 2:
			from = 0.4188
		var fill := clampf((_room.progress - from) / ranges[i], 0.0, 1.0)
		draw_rect(Rect2(x, 212.0, w - 2.0, 16.0), Color("223036"))
		if fill > 0.0:
			draw_rect(Rect2(x, 212.0, (w - 2.0) * fill, 16.0), Color(0.36, 0.68, 0.58, 0.75))
		var current := _room.progress >= from and (_room.progress < from + ranges[i] or i == 2)
		if current:
			draw_rect(Rect2(x, 212.0, w - 2.0, 16.0), Color(0.65, 0.88, 0.78, 0.55), false, 1.2)
		_text_center(x + (w - 2.0) * 0.5, 224.0, names[i], 10, Color(0.78, 0.86, 0.82, 0.90))
		x += w
	_text(Vector2(896.0, 248.0), "300 K", 9, Color(0.52, 0.60, 0.57, 0.80))
	_text_right(1164.0, 248.0, "10 mK", 9, Color(0.52, 0.60, 0.57, 0.80))


func _draw_console() -> void:
	_ellipse(Vector2(1030.0, 584.0), 194.0, 12.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(842.0, 470.0, 376.0, 32.0), Color("2c353b"))
	draw_line(Vector2(842.0, 470.0), Vector2(1218.0, 470.0), Color("4b585f"), 1.8)
	draw_rect(Rect2(842.0, 502.0, 376.0, 58.0), Color("1e262b"))
	draw_rect(Rect2(860.0, 560.0, 18.0, 20.0), Color("161c20"))
	draw_rect(Rect2(1178.0, 560.0, 18.0, 20.0), Color("161c20"))

	draw_rect(Rect2(1014.0, 448.0, 32.0, 16.0), Color("1b2328"))
	draw_rect(Rect2(978.0, 464.0, 104.0, 6.0), Color("1b2328"))
	draw_rect(Rect2(896.0, 292.0, 268.0, 156.0), Color("1a2227"))
	draw_rect(Rect2(896.0, 292.0, 268.0, 156.0), Color("3a474e"), false, 1.4)
	var screen := Rect2(904.0, 300.0, 252.0, 140.0)
	draw_rect(screen, Color("07110d"))
	draw_rect(screen, Color("2c3a38"), false, 1.0)
	_text(Vector2(screen.position.x + 8.0, screen.position.y + 14.0), "RCS · 随机线路采样", 9,
		Color(0.55, 0.78, 0.68, 0.90))
	_text_right(screen.end.x - 8.0, screen.position.y + 14.0, "105 q", 9, Color(0.55, 0.78, 0.68, 0.90))
	var shown_win := (_phase == Phase.ENDING or _phase == Phase.FINISHED) and _won
	var shown_lose := (_phase == Phase.ENDING or _phase == Phase.FINISHED) and not _won
	if _phase == Phase.SAMPLING or shown_win:
		_draw_qubit_grid(screen)
	elif shown_lose:
		_text_center(screen.get_center().x, screen.get_center().y + 4.0, "超时 · 未采样", 13,
			Color(0.85, 0.48, 0.36, 0.90))
	else:
		_draw_temp_curve(screen)
		if _room.cold():
			var pulse := 0.5 + 0.5 * sin(_elapsed * 3.4)
			var pill := Rect2(screen.get_center().x - 62.0, screen.position.y + 96.0, 124.0, 26.0)
			draw_rect(pill, Color(0.16, 0.52, 0.34, 0.30 + 0.16 * pulse))
			draw_rect(pill, Color(0.45, 0.85, 0.60, 0.75), false, 1.6)
			_text_center(pill.get_center().x, pill.get_center().y + 5.0, "点芯片开始采样", 12,
				Color("d8f0e0"))

	draw_circle(Vector2(1150.0, 300.0), 1.6, Color("4a5a60"))
	draw_rect(Rect2(956.0, 478.0, 148.0, 20.0), Color("222a2f"))
	draw_rect(Rect2(956.0, 478.0, 148.0, 20.0), Color("3b464c"), false, 1.0)
	for i in range(4):
		draw_line(Vector2(962.0, 483.0 + float(i) * 4.0), Vector2(1098.0, 483.0 + float(i) * 4.0),
			Color(0.20, 0.25, 0.28, 0.70), 1.0)
	draw_circle(Vector2(1122.0, 488.0), 5.0, Color("222a2f"))


func _draw_temp_curve(screen: Rect2) -> void:
	var area := Rect2(screen.position.x + 8.0, screen.position.y + 22.0, screen.size.x - 16.0, 94.0)
	var ticks: Array[float] = [0.1739, 0.4188]
	for f in ticks:
		var y := area.position.y + area.size.y * f
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(0.25, 0.36, 0.33, 0.70), 1.0)
	_text(Vector2(area.position.x + 2.0, area.position.y + 7.0), "300 K", 6, Color(0.42, 0.54, 0.49, 0.85))
	_text(Vector2(area.end.x - 30.0, area.end.y - 3.0), "10 mK", 6, Color(0.42, 0.54, 0.49, 0.85))
	var p := maxf(_room.progress, 0.001)
	var points := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0 * p
		points.append(Vector2(area.position.x + area.size.x * t, area.position.y + area.size.y * t))
	if points.size() > 1:
		draw_polyline(points, Color(0.45, 0.85, 0.70, 0.90), 1.6, true)
	draw_circle(Vector2(area.position.x + area.size.x * p, area.position.y + area.size.y * p), 2.6,
		Color(0.65, 1.0, 0.85))
	if not _room.cold():
		_text_center(screen.get_center().x, screen.position.y + 88.0, "冷却中 · 待采样", 8,
			Color(0.45, 0.60, 0.54, 0.85))


func _draw_qubit_grid(screen: Rect2) -> void:
	var area := Rect2(screen.position.x + 8.0, screen.position.y + 20.0, screen.size.x - 16.0, 92.0)
	var cols := 10
	var rows := 11
	var total := cols * rows - 5
	var lit := 0
	if _phase == Phase.SAMPLING:
		lit = int(clampf(1.0 - _sample_timer / SAMPLE_DURATION, 0.0, 1.0) * float(total))
	elif (_phase == Phase.ENDING or _phase == Phase.FINISHED) and _won:
		lit = total
	for i in total:
		var col := i % cols
		var row := i / cols
		var c := Vector2(area.position.x + area.size.x * (float(col) + 0.5) / float(cols),
			area.position.y + area.size.y * (float(row) + 0.5) / float(rows))
		draw_circle(c, 2.4, Color(0.32, 0.78, 0.62, 0.95) if i < lit else Color(0.12, 0.22, 0.19, 0.80))
	if _phase == Phase.SAMPLING:
		var p := clampf(1.0 - _sample_timer / SAMPLE_DURATION, 0.0, 1.0)
		draw_rect(Rect2(area.position.x, area.end.y + 4.0, area.size.x, 3.0), Color(0.10, 0.20, 0.17))
		draw_rect(Rect2(area.position.x, area.end.y + 4.0, area.size.x * p, 3.0), Color(0.45, 0.85, 0.68))
		_text(Vector2(area.position.x, area.end.y + 16.0), "采样 %d%%" % int(p * 100.0), 8,
			Color(0.55, 0.78, 0.68, 0.90))
	else:
		_text_center(screen.get_center().x, screen.end.y - 6.0, "采样完成 · 105 比特", 9,
			Color(0.62, 0.90, 0.75, 0.95))


func _draw_hose(from: Vector2, to: Vector2) -> void:
	var mid := Vector2((from.x + to.x) * 0.5, minf(from.y, to.y) - 26.0)
	var points := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var u := 1.0 - t
		points.append(from * (u * u) + mid * (2.0 * u * t) + to * (t * t))
	draw_polyline(points, Color(0.10, 0.12, 0.13, 0.80), 7.0, true)
	draw_polyline(points, Color("566167"), 4.5, true)
	draw_polyline(points, Color(0.72, 0.78, 0.76, 0.25), 1.4, true)


func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(points, color)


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


func _text_right(right_x: float, baseline_y: float, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(right_x - width, baseline_y), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
