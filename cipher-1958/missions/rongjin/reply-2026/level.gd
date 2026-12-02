# 《密信·1958》2026 回信 —— 校史馆临时展的最后一夜
extends Control

const Museum = preload("./museum.gd")
const SIZE := Museum.SIZE
const BOARD_RECT := Museum.BOARD_RECT
const BOARD_INNER := Museum.BOARD_INNER
const PIN_POINTS := Museum.PIN_POINTS
const PIN_YEARS := Museum.PIN_YEARS
const FINAL_PIN := Museum.FINAL_PIN
const SLOT_SIZE := Museum.SLOT_SIZE
const TABLE_RECTS := Museum.TABLE_RECTS
const TABLE_ORDER := Museum.TABLE_ORDER
const CASE_RECT := Museum.CASE_RECT
const CASE_LETTER := Museum.CASE_LETTER
const LETTER_PICK := Museum.LETTER_PICK
const LETTER_RECT := Museum.LETTER_RECT
const SEAL_CENTER := Museum.SEAL_CENTER
const SEAL_PICK := Museum.SEAL_PICK
const BELL_CENTER := Museum.BELL_CENTER
const BELL_PICK := Museum.BELL_PICK
const DRAG_PICK := Museum.DRAG_PICK
const PIN_DROP := Museum.PIN_DROP

const ENDING_TIME := 3.2

enum Phase { ARRANGE, LETTER, SEALED, ENDING, FINISHED }

var _phase := Phase.ARRANGE
var _dragging := ""
var _drag_offset := Vector2.ZERO
var _pointer := -1
var _drag_point := Vector2.ZERO
var _sealed := false
var _letter_time := 0.0
var _ending_time := 0.0
var _result_timer := 0.0
var _elapsed := 0.0
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _toast_tween: Tween
var _last_hint := ""

@onready var _museum: Museum = $Room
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
	get_window().focus_exited.connect(_cancel_drag)
	_fit_scene()
	_show_stock()
	_update_status()
	_show_toast("闭馆前 · 把五张记忆卡放回年份", 4.2)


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
		if _phase == Phase.ARRANGE:
			if _museum.all_placed() and LETTER_PICK.has_point(point):
				_open_letter()
				return true
			var id := _museum.card_at_table(point)
			if not id.is_empty():
				var rect := _museum.table_rect_for(id)
				_dragging = id
				_drag_offset = point - rect.position
				_pointer = pointer
				_drag_point = point
				queue_redraw()
				return true
			if LETTER_PICK.has_point(point) or CASE_RECT.has_point(point):
				_show_toast("先把五张记忆卡放回年份", 2.0)
				return true
		elif _phase == Phase.LETTER:
			if point.distance_to(SEAL_CENTER) <= SEAL_PICK:
				_seal_letter()
				return true
		elif _phase == Phase.SEALED:
			if point.distance_to(BELL_CENTER) <= BELL_PICK:
				_ring_bell()
				return true
		return false
	elif not _dragging.is_empty() and pointer == _pointer:
		if canceled:
			_cancel_drag()
		else:
			_drag_point = point
			_release_card()
		return true
	return false


func _pointer_motion(pointer: int, position: Vector2) -> bool:
	if _dragging.is_empty() or pointer != _pointer or _scene_scale <= 0.0:
		return false
	_drag_point = (position - _scene_offset) / _scene_scale
	queue_redraw()
	return true


func _release_card() -> void:
	var id := _dragging
	_dragging = ""
	_pointer = -1
	var year := _museum.year_for(id)
	var table_rect := _museum.table_rect_for(id)
	var card_center := _drag_point - _drag_offset + table_rect.size * 0.5
	var nearest := -1
	var best := 1.0e20
	for i in range(1, PIN_YEARS.size()):
		var pin: Vector2 = PIN_POINTS[i]
		var slot_center := Vector2(pin.x, pin.y + SLOT_SIZE.y * 0.5)
		var distance := card_center.distance_to(slot_center)
		if distance < best:
			best = distance
			nearest = i
	if nearest >= 0 and best <= PIN_DROP:
		if int(PIN_YEARS[nearest]) == year:
			if _museum.place(id):
				if _museum.all_placed():
					_show_toast("最后一张归位 · 展柜的灯亮了", 3.0)
				else:
					_show_toast(_museum.line_for(id), 2.6)
		else:
			_show_toast("这是 %d 年 · 不是它的年份" % int(PIN_YEARS[nearest]), 1.8)
	else:
		_show_toast("拖到展板的年份牌上", 1.6)
	_show_stock()
	_update_status()
	queue_redraw()


func _cancel_drag() -> void:
	if _dragging.is_empty():
		return
	_dragging = ""
	_pointer = -1
	queue_redraw()


func _open_letter() -> void:
	if _phase != Phase.ARRANGE or not _museum.all_placed():
		return
	_phase = Phase.LETTER
	_letter_time = 0.0
	_toast.hide()
	_update_status()
	queue_redraw()


func _seal_letter() -> void:
	if _phase != Phase.LETTER:
		return
	_phase = Phase.SEALED
	_sealed = true
	_show_toast("回信封好了 · 摇一下铃", 3.0)
	_update_status()
	queue_redraw()


func _ring_bell() -> void:
	if _phase != Phase.SEALED:
		return
	_phase = Phase.ENDING
	_ending_time = 0.0
	_result_timer = ENDING_TIME
	_show_toast("铃响了 · 明天开展", 2.6)
	_update_status()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _phase == Phase.FINISHED:
		return
	if _phase == Phase.LETTER:
		_letter_time += delta
	elif _phase == Phase.ENDING:
		_ending_time += delta
		_result_timer -= delta
		if _result_timer <= 0.0:
			_finish(true)


func _finish(won: bool) -> void:
	if _phase == Phase.FINISHED:
		return
	_phase = Phase.FINISHED
	_cancel_drag()
	var outcome := Game.finish_mission(self, won, {})
	if outcome.is_empty():
		return
	outcome.merge({
		"won": won,
		"scored": false,
		"failure_title": "",
	}, true)
	_toast.hide()
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "展签  ·  %d / 5" % _museum.placed_count()


func _update_status() -> void:
	if _phase == Phase.FINISHED:
		return
	var text := ""
	if _phase == Phase.ENDING:
		text = "闭馆了 · 明天开展"
	elif _phase == Phase.SEALED:
		text = "封好了 · 摇一下铃"
	elif _phase == Phase.LETTER:
		text = "读信 · 点红蜡封上回信"
	elif _museum.all_placed():
		text = "红线接上了 · 打开那封信"
	else:
		text = "把记忆卡放回年份 · 还差 %d 张" % (Museum.CARDS.size() - _museum.placed_count())
	if _status.text != text:
		_status.text = text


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
	draw_rect(Rect2(Vector2.ZERO, size), Color("14110d"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_wall()
	_draw_window()
	_draw_board()
	_draw_table()
	_draw_case()
	_draw_cards()
	_draw_drop_hint()
	_draw_dragging_card()
	_draw_letter_overlay()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.052, 0.043, 0.033, 0.94))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.60, 0.49, 0.34, 0.40), 1.5)


func _draw_wall() -> void:
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 398.0), Color("494338"))
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 26.0), Color("3d382e"))
	draw_line(Vector2(0.0, 112.0), Vector2(SIZE.x, 112.0), Color(0.68, 0.57, 0.40, 0.22), 2.0)
	draw_rect(Rect2(0.0, 420.0, SIZE.x, 50.0), Color("3b3327"))
	draw_line(Vector2(0.0, 420.0), Vector2(SIZE.x, 420.0), Color(0.70, 0.58, 0.41, 0.20), 2.0)
	draw_line(Vector2(0.0, 470.0), Vector2(SIZE.x, 470.0), Color("241d16"), 4.0)
	for i in range(1, 7):
		var x := float(i) * 210.0
		draw_line(Vector2(x, 112.0), Vector2(x, 420.0), Color(0.20, 0.17, 0.13, 0.16), 1.0)
	draw_rect(Rect2(0.0, 470.0, SIZE.x, 250.0), Color("221b14"))
	for i in range(1, 7):
		var y := 470.0 + float(i) * 42.0
		draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.13, 0.10, 0.08, 0.52), 1.0)
	for x in [90.0, 240.0, 390.0, 540.0, 690.0, 840.0, 990.0, 1140.0]:
		draw_line(Vector2(640.0 + (x - 640.0) * 0.42, 470.0), Vector2(x, 720.0),
			Color(0.13, 0.10, 0.08, 0.36), 1.0)
	var plaque := Rect2(44.0, 82.0, 208.0, 28.0)
	draw_rect(plaque, Color(0.10, 0.08, 0.06, 0.55))
	draw_rect(plaque, Color(0.64, 0.52, 0.34, 0.60), false, 1.0)
	_text(Vector2(56.0, 96.0), "校史馆 · 临时展厅", 11, Color(0.86, 0.75, 0.57, 0.90))
	_text(Vector2(56.0, 106.0), "219 楼 · 原艺术楼（1954）", 8, Color(0.66, 0.57, 0.44, 0.80))
	for i in 3:
		var x := 318.0 + float(i) * 300.0
		draw_rect(Rect2(x, 84.0, 96.0, 5.0), Color(0.93, 0.80, 0.58, 0.16))
		draw_circle(Vector2(x + 48.0, 90.0), 34.0, Color(0.95, 0.82, 0.58, 0.025))


func _draw_window() -> void:
	var frame := Rect2(34.0, 114.0, 216.0, 348.0)
	draw_rect(Rect2(frame.position + Vector2(7.0, 9.0), frame.size), Color(0.04, 0.04, 0.03, 0.35))
	draw_rect(frame, Color("3b3023"))
	draw_rect(Rect2(frame.position + Vector2(10.0, 10.0), frame.size - Vector2(20.0, 20.0)), Color("66523a"))
	var inner := Rect2(50.0, 130.0, 184.0, 310.0)
	draw_rect(inner, Color("b7a679"))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 108.0)), Color("c9b98c"))
	draw_rect(Rect2(inner.position + Vector2(0.0, 108.0), Vector2(inner.size.x, 86.0)), Color("a99770"))
	draw_rect(Rect2(inner.position + Vector2(0.0, 194.0), Vector2(inner.size.x, 116.0)), Color("8d8265"))
	var roof := PackedVector2Array([
		Vector2(50.0, 262.0), Vector2(86.0, 242.0), Vector2(124.0, 252.0), Vector2(160.0, 236.0),
		Vector2(198.0, 250.0), Vector2(234.0, 238.0), Vector2(234.0, 310.0), Vector2(50.0, 310.0),
	])
	draw_colored_polygon(roof, Color(0.24, 0.25, 0.20, 0.55))
	for i in 5:
		var x := 58.0 + float(i) * 38.0
		draw_line(Vector2(x, 310.0), Vector2(x + 10.0, 248.0), Color(0.14, 0.14, 0.11, 0.30), 1.0)
	draw_rect(Rect2(142.0, 130.0, 7.0, 310.0), Color("5a4832"))
	draw_rect(Rect2(50.0, 278.0, 184.0, 7.0), Color("5a4832"))
	draw_line(Vector2(50.0, 130.0), Vector2(50.0, 440.0), Color(0.82, 0.70, 0.50, 0.20), 1.4)
	draw_line(Vector2(234.0, 130.0), Vector2(234.0, 440.0), Color(0.10, 0.08, 0.05, 0.40), 1.4)
	draw_rect(Rect2(24.0, 452.0, 238.0, 18.0), Color("6d573c"))
	draw_rect(Rect2(24.0, 452.0, 238.0, 4.0), Color("8d7450"))
	var vine := Color("2f452d")
	var leaf := Color("3d5735")
	var stems := PackedVector2Array([
		Vector2(42.0, 132.0), Vector2(34.0, 150.0), Vector2(46.0, 172.0), Vector2(36.0, 194.0),
		Vector2(48.0, 216.0), Vector2(38.0, 240.0), Vector2(50.0, 264.0), Vector2(40.0, 292.0),
		Vector2(52.0, 318.0), Vector2(42.0, 344.0), Vector2(54.0, 370.0), Vector2(44.0, 398.0),
	])
	draw_polyline(stems, vine, 2.4, true)
	stems = PackedVector2Array([
		Vector2(242.0, 126.0), Vector2(252.0, 146.0), Vector2(240.0, 168.0), Vector2(250.0, 190.0),
		Vector2(238.0, 214.0), Vector2(248.0, 238.0), Vector2(236.0, 262.0), Vector2(246.0, 288.0),
		Vector2(234.0, 314.0), Vector2(244.0, 340.0), Vector2(232.0, 366.0), Vector2(242.0, 396.0),
	])
	draw_polyline(stems, vine, 2.4, true)
	for i in 11:
		var y := 138.0 + float(i) * 27.0
		draw_circle(Vector2(44.0 + sin(float(i) * 1.7) * 5.0, y), 5.0, leaf)
		draw_circle(Vector2(242.0 - cos(float(i) * 1.4) * 5.0, y + 8.0), 4.6, leaf)
	for i in 6:
		var x := 66.0 + float(i) * 26.0
		draw_circle(Vector2(x, 118.0 + sin(float(i) * 2.1) * 5.0), 4.0, leaf)
	draw_rect(Rect2(50.0, 130.0, 184.0, 310.0), Color(0.80, 0.70, 0.50, 0.10), false, 1.0)
	var light := PackedVector2Array([
		Vector2(50.0, 130.0), Vector2(234.0, 130.0), Vector2(520.0, 470.0), Vector2(190.0, 470.0),
	])
	draw_colored_polygon(light, Color(1.0, 0.88, 0.62, 0.045))


func _draw_board() -> void:
	draw_rect(Rect2(BOARD_RECT.position + Vector2(6.0, 9.0), BOARD_RECT.size), Color(0.03, 0.02, 0.02, 0.38))
	draw_rect(BOARD_RECT, Color("3f3020"))
	draw_rect(BOARD_INNER, Color("c8ba9a"))
	for i in range(1, 10):
		var x := BOARD_INNER.position.x + BOARD_INNER.size.x / 10.0 * float(i)
		draw_line(Vector2(x, BOARD_INNER.position.y), Vector2(x, BOARD_INNER.end.y),
			Color(0.35, 0.28, 0.18, 0.06), 1.0)
	for i in range(1, 6):
		var y := BOARD_INNER.position.y + BOARD_INNER.size.y / 6.0 * float(i)
		draw_line(Vector2(BOARD_INNER.position.x, y), Vector2(BOARD_INNER.end.x, y),
			Color(0.35, 0.28, 0.18, 0.05), 1.0)
	draw_rect(BOARD_INNER, Color(0.25, 0.19, 0.12, 0.55), false, 1.6)
	_text_center(BOARD_RECT.get_center().x, 156.0, "从第一课到回信", 26, Color("463321"), true)
	_text_center(BOARD_RECT.get_center().x, 174.0, "校史馆 · 临时展 · 一九五八 — 二〇二六", 9,
		Color(0.35, 0.27, 0.18, 0.82))
	for i in range(PIN_POINTS.size()):
		var a: Vector2 = PIN_POINTS[i]
		var b: Vector2 = PIN_POINTS[i + 1] if i + 1 < PIN_POINTS.size() else FINAL_PIN
		var lit := _museum.segment_lit(i)
		_draw_thread(a, b, lit)
	for i in range(PIN_POINTS.size()):
		_draw_pin(PIN_POINTS[i], _museum.segment_lit(i))
	_draw_pin(FINAL_PIN, _museum.all_placed())
	_draw_1958_envelope()
	for i in range(1, PIN_POINTS.size()):
		var pin: Vector2 = PIN_POINTS[i]
		var year: int = PIN_YEARS[i]
		var placed := _year_placed(year)
		var card_rect := Rect2(pin.x - SLOT_SIZE.x * 0.5, pin.y, SLOT_SIZE.x, SLOT_SIZE.y)
		if not placed:
			_draw_empty_slot(card_rect)
		_draw_year_tag(pin.x, year, placed)
	_draw_year_tag(FINAL_PIN.x, 2026, _museum.all_placed())
	if _museum.all_placed():
		var pulse := 0.5 + 0.5 * sin(_elapsed * 2.6)
		draw_circle(FINAL_PIN, 10.0, Color(0.95, 0.72, 0.32, 0.10 + 0.06 * pulse))
		_text_center(BOARD_RECT.get_center().x, 404.0, "红线接上了 · 展柜的灯亮了", 11,
			Color(0.36, 0.25, 0.14, 0.95))
	else:
		_text_center(BOARD_RECT.get_center().x, 404.0, "把记忆卡拖到对应的年份 · 红线会接下去", 11,
			Color(0.36, 0.27, 0.17, 0.72))


func _year_placed(year: int) -> bool:
	for card in Museum.CARDS:
		var data: Dictionary = card
		if int(data["year"]) == year:
			return _museum.placed.has(str(data["id"]))
	return false


func _draw_thread(a: Vector2, b: Vector2, lit: bool) -> void:
	var points := PackedVector2Array()
	var mid := a.lerp(b, 0.5) + Vector2(0.0, 7.0)
	for i in 17:
		var t := float(i) / 16.0
		var u := 1.0 - t
		points.append(a * (u * u) + mid * (2.0 * u * t) + b * (t * t))
	draw_polyline(points, Color(0.06, 0.03, 0.02, 0.42), 3.6, true)
	var color := Color(0.48, 0.16, 0.13, 0.58) if not lit else Color(0.84, 0.24, 0.18, 0.98)
	draw_polyline(points, color, 2.2, true)
	if lit:
		draw_circle(b, 3.0, Color(0.96, 0.45, 0.30, 0.65))


func _draw_pin(p: Vector2, lit: bool) -> void:
	draw_circle(p + Vector2(1.0, 1.5), 6.0, Color(0.05, 0.03, 0.02, 0.45))
	var brass := Color("b58b4f") if lit else Color("8e7148")
	draw_circle(p, 5.5, brass)
	draw_circle(p - Vector2(1.0, 1.2), 2.4, Color(0.96, 0.85, 0.63, 0.80))
	draw_arc(p, 7.0, 0.0, TAU, 18, Color(0.22, 0.16, 0.10, 0.55), 1.0, true)


func _draw_pin_at(p: Vector2) -> void:
	draw_circle(p + Vector2(1.0, 2.0), 6.0, Color(0.05, 0.03, 0.02, 0.40))
	draw_circle(p, 5.0, Color("b58b4f"))
	draw_circle(p - Vector2(1.0, 1.2), 2.0, Color(0.96, 0.85, 0.63, 0.82))


func _draw_empty_slot(rect: Rect2) -> void:
	draw_rect(rect, Color(0.78, 0.71, 0.57, 0.10))
	draw_dashed_line(rect.position, Vector2(rect.end.x, rect.position.y),
		Color(0.42, 0.33, 0.21, 0.42), 1.2, 5.0)
	draw_dashed_line(Vector2(rect.end.x, rect.position.y), rect.end,
		Color(0.42, 0.33, 0.21, 0.42), 1.2, 5.0)
	draw_dashed_line(rect.end, Vector2(rect.position.x, rect.end.y),
		Color(0.42, 0.33, 0.21, 0.42), 1.2, 5.0)
	draw_dashed_line(Vector2(rect.position.x, rect.end.y), rect.position,
		Color(0.42, 0.33, 0.21, 0.42), 1.2, 5.0)
	_text_center(rect.get_center().x, rect.get_center().y + 5.0, "待归位", 10, Color(0.42, 0.34, 0.23, 0.52))


func _draw_year_tag(center_x: float, year: int, lit: bool) -> void:
	var tag := Rect2(center_x - 23.0, 372.0, 46.0, 18.0)
	draw_rect(tag, Color(0.86, 0.78, 0.62, 0.88) if lit else Color(0.76, 0.68, 0.53, 0.72))
	draw_rect(tag, Color(0.34, 0.25, 0.15, 0.55), false, 1.0)
	draw_circle(Vector2(center_x, 374.0), 2.0, Color(0.36, 0.26, 0.15, 0.75))
	_text_center(center_x, 385.0, str(year), 10,
		Color(0.25, 0.18, 0.11, 0.95) if lit else Color(0.34, 0.26, 0.17, 0.80))


func _draw_1958_envelope() -> void:
	var pin: Vector2 = PIN_POINTS[0]
	var rect := Rect2(pin.x - 46.0, pin.y, 92.0, 64.0)
	draw_rect(Rect2(rect.position + Vector2(3.0, 4.0), rect.size), Color(0.05, 0.03, 0.02, 0.38))
	draw_rect(rect, Color("d6c6a4"))
	draw_rect(rect, Color("9c855f"), false, 1.0)
	draw_line(rect.position + Vector2(0.0, 1.0), Vector2(pin.x, rect.position.y + 34.0), Color("b29a72"), 1.0)
	draw_line(Vector2(rect.end.x, rect.position.y + 1.0), Vector2(pin.x, rect.position.y + 34.0), Color("b29a72"), 1.0)
	draw_line(Vector2(pin.x, rect.position.y + 34.0), Vector2(pin.x, rect.end.y), Color("b29a72"), 1.0)
	draw_circle(Vector2(pin.x, rect.position.y + 35.0), 8.0, Color("8f2f25"))
	draw_circle(Vector2(pin.x, rect.position.y + 35.0), 5.0, Color("b14636"))
	draw_circle(Vector2(pin.x - 1.5, rect.position.y + 33.5), 1.6, Color(0.98, 0.82, 0.62, 0.55))
	_text_center(pin.x, rect.end.y + 18.0, "开学信", 9, Color(0.34, 0.26, 0.17, 0.75))
	_draw_year_tag(pin.x, 1958, true)


func _draw_table() -> void:
	draw_rect(Rect2(140.0, 516.0, 860.0, 188.0), Color("4a3827"))
	draw_rect(Rect2(140.0, 516.0, 860.0, 7.0), Color("6a5338"))
	draw_rect(Rect2(140.0, 620.0, 860.0, 84.0), Color("392a1d"))
	draw_line(Vector2(140.0, 620.0), Vector2(1000.0, 620.0), Color("261b12"), 2.0)
	for x in [170.0, 970.0]:
		draw_rect(Rect2(x - 9.0, 660.0, 18.0, 48.0), Color("2b1f15"))
	draw_rect(Rect2(196.0, 532.0, 712.0, 170.0), Color("2e4a3c"))
	draw_rect(Rect2(196.0, 532.0, 712.0, 170.0), Color(0.15, 0.22, 0.17, 0.60), false, 1.0)
	for i in range(1, 12):
		var x := 196.0 + float(i) * 59.0
		draw_line(Vector2(x, 532.0), Vector2(x, 702.0), Color(0.58, 0.72, 0.55, 0.10), 1.0)
	for i in range(1, 4):
		var y := 532.0 + float(i) * 42.0
		draw_line(Vector2(196.0, y), Vector2(908.0, y), Color(0.58, 0.72, 0.55, 0.10), 1.0)
	draw_rect(Rect2(196.0, 532.0, 712.0, 170.0), Color(0.08, 0.12, 0.09, 0.30), false, 2.0)
	_draw_lamp()
	_draw_bell()
	_draw_thread_spool()
	_draw_gloves()
	if not _museum.all_placed():
		_text_center(560.0, 544.0, "记忆卡 · 按年份归位", 10, Color(0.78, 0.70, 0.55, 0.55))


func _draw_lamp() -> void:
	draw_rect(Rect2(946.0, 520.0, 38.0, 12.0), Color("6a5338"))
	draw_line(Vector2(966.0, 520.0), Vector2(966.0, 486.0), Color("8c7148"), 2.0)
	draw_line(Vector2(966.0, 486.0), Vector2(992.0, 492.0), Color("8c7148"), 2.0)
	var shade := PackedVector2Array([
		Vector2(942.0, 472.0), Vector2(990.0, 478.0), Vector2(1002.0, 508.0), Vector2(950.0, 502.0),
	])
	draw_colored_polygon(shade, Color("7d623c"))
	draw_line(Vector2(942.0, 472.0), Vector2(990.0, 478.0), Color("a88a58"), 1.4)
	draw_circle(Vector2(976.0, 510.0), 7.0, Color(1.0, 0.87, 0.58, 0.85))
	for r in [34.0, 58.0, 82.0]:
		draw_circle(Vector2(976.0, 510.0), r, Color(1.0, 0.86, 0.55, 0.020))


func _draw_bell() -> void:
	var p: Vector2 = BELL_CENTER
	draw_line(Vector2(p.x, p.y - 48.0), Vector2(p.x, p.y - 26.0), Color("5a4028"), 7.0)
	draw_circle(Vector2(p.x, p.y - 46.0), 5.0, Color("8a6a3e"))
	var body := PackedVector2Array([
		Vector2(p.x - 20.0, p.y + 16.0), Vector2(p.x - 12.0, p.y - 18.0),
		Vector2(p.x - 4.0, p.y - 26.0), Vector2(p.x + 4.0, p.y - 26.0),
		Vector2(p.x + 12.0, p.y - 18.0), Vector2(p.x + 20.0, p.y + 16.0),
	])
	draw_colored_polygon(body, Color("a98448"))
	draw_line(Vector2(p.x - 20.0, p.y + 16.0), Vector2(p.x + 20.0, p.y + 16.0), Color("d0ab68"), 3.0)
	draw_arc(Vector2(p.x, p.y - 24.0), 8.0, PI, TAU, 12, Color("8f6b3c"), 2.4, true)
	draw_circle(Vector2(p.x, p.y + 19.0), 4.0, Color("6b4c2c"))
	draw_line(Vector2(p.x - 14.0, p.y - 4.0), Vector2(p.x - 17.0, p.y + 8.0), Color(0.98, 0.86, 0.64, 0.35), 2.0)
	if _phase == Phase.SEALED:
		var pulse := 0.5 + 0.5 * sin(_elapsed * 4.0)
		draw_arc(p, 34.0 + pulse * 5.0, 0.0, TAU, 40, Color(1.0, 0.80, 0.44, 0.35 + 0.25 * pulse), 2.0, true)
		_text_center(p.x, p.y + 48.0, "摇铃 · 闭馆", 11, Color(0.95, 0.82, 0.60, 0.92))
	elif _phase == Phase.ENDING:
		for i in 3:
			var wave := fmod(_ending_time + float(i) / 3.0, 1.0)
			var r := 30.0 + wave * 52.0
			draw_arc(p, r, PI * 1.10, PI * 1.90, 20, Color(1.0, 0.82, 0.50, 0.32 * (1.0 - wave)), 2.0, true)
		_text_center(p.x, p.y + 48.0, "闭馆 · 明天开展", 10, Color(0.90, 0.78, 0.58, 0.85))


func _draw_thread_spool() -> void:
	var center := Vector2(176.0, 594.0)
	draw_rect(Rect2(center.x - 10.0, center.y - 22.0, 20.0, 44.0), Color("6a4c2d"))
	draw_rect(Rect2(center.x - 13.0, center.y - 26.0, 26.0, 6.0), Color("8a6a42"))
	draw_rect(Rect2(center.x - 13.0, center.y + 20.0, 26.0, 6.0), Color("8a6a42"))
	for i in 6:
		var y := center.y - 18.0 + float(i) * 7.0
		draw_line(Vector2(center.x - 9.0, y), Vector2(center.x + 9.0, y), Color("a83a2c"), 2.2)
	var thread := PackedVector2Array([
		Vector2(center.x + 10.0, center.y + 4.0), Vector2(center.x + 20.0, center.y + 10.0),
		Vector2(center.x + 16.0, center.y + 24.0), Vector2(center.x + 26.0, center.y + 34.0),
	])
	draw_polyline(thread, Color(0.70, 0.20, 0.15, 0.90), 1.6, true)
	_text_center(center.x, center.y + 44.0, "红线", 8, Color(0.78, 0.66, 0.50, 0.55))


func _draw_gloves() -> void:
	for i in 2:
		var base := Vector2(898.0 + float(i) * 22.0, 664.0)
		draw_circle(base, 9.0, Color("d5cbb6"))
		draw_rect(Rect2(base.x - 7.0, base.y, 14.0, 18.0), Color("d5cbb6"))
		draw_circle(base + Vector2(-5.0, -8.0), 3.0, Color("d5cbb6"))
		draw_circle(base + Vector2(0.0, -10.0), 3.0, Color("d5cbb6"))
		draw_circle(base + Vector2(5.0, -8.0), 3.0, Color("d5cbb6"))


func _draw_cards() -> void:
	for i in TABLE_ORDER.size():
		var id := TABLE_ORDER[i]
		if _museum.placed.has(id) or id == _dragging:
			continue
		var rect: Rect2 = TABLE_RECTS[i]
		_draw_card(_museum.card_by_id(id), rect, false)
	for card in Museum.CARDS:
		var data: Dictionary = card
		var id := str(data["id"])
		if _museum.placed.has(id):
			var rect := _museum.card_rect_for(id)
			_draw_card(data, rect, false)
			_draw_pin_at(Vector2(rect.get_center().x, rect.position.y))


func _draw_card(card: Dictionary, rect: Rect2, lifted: bool) -> void:
	if card.is_empty():
		return
	var scale := rect.size.x / 116.0
	var shadow_offset := Vector2(5.0, 7.0) if not lifted else Vector2(8.0, 11.0)
	draw_rect(Rect2(rect.position + shadow_offset, rect.size), Color(0.03, 0.02, 0.01, 0.40))
	draw_rect(rect, Color("2b2118"))
	var inner := rect.grow(-4.0 * scale)
	draw_rect(inner, Color("ddcfb1"))
	var image := Rect2(inner.position + Vector2(5.0, 5.0) * scale,
		Vector2(inner.size.x - 10.0 * scale, 82.0 * scale))
	var accent := Color(str(card["color"]))
	draw_rect(image, accent.darkened(0.52))
	draw_rect(Rect2(image.position, Vector2(image.size.x, image.size.y * 0.42)), accent.darkened(0.38))
	_draw_card_icon(str(card["icon"]), image, accent)
	draw_line(Vector2(inner.position.x + 5.0 * scale, image.end.y + 6.0 * scale),
		Vector2(inner.end.x - 5.0 * scale, image.end.y + 6.0 * scale),
		Color(0.32, 0.23, 0.13, 0.35), 1.0)
	_text_center(rect.get_center().x, rect.end.y - 23.0 * scale, str(card["title"]),
		maxi(13, int(round(19.0 * scale))), Color("372718"))
	_text_center(rect.get_center().x, rect.end.y - 8.0 * scale, str(card["sub"]),
		maxi(8, int(round(10.0 * scale))), Color(0.40, 0.31, 0.20, 0.88))
	draw_rect(rect, Color(0.12, 0.08, 0.05, 0.55), false, 1.0 * scale)


func _draw_card_icon(icon: String, rect: Rect2, accent: Color) -> void:
	var c := rect.get_center()
	var ink := Color(0.92, 0.86, 0.72, 0.92)
	var soft := Color(0.92, 0.86, 0.72, 0.48)
	match icon:
		"chalk":
			var board := Rect2(c.x - 32.0, c.y - 26.0, 64.0, 46.0)
			draw_rect(board, Color(0.11, 0.14, 0.12))
			draw_rect(board, Color(0.66, 0.60, 0.46, 0.72), false, 1.2)
			draw_line(Vector2(board.position.x + 6.0, board.position.y + 11.0),
				Vector2(board.end.x - 8.0, board.position.y + 11.0), soft, 1.2)
			draw_line(Vector2(board.position.x + 6.0, board.position.y + 19.0),
				Vector2(board.end.x - 18.0, board.position.y + 19.0), soft, 1.2)
			draw_rect(Rect2(board.position.x + 4.0, board.end.y - 5.0, 56.0, 3.0), Color("8a6a42"))
			draw_line(Vector2(c.x + 26.0, c.y + 24.0), Vector2(c.x + 34.0, c.y + 30.0), ink, 2.0)
			draw_circle(Vector2(c.x + 36.0, c.y + 31.0), 2.0, ink)
		"light":
			draw_line(Vector2(c.x - 38.0, c.y + 10.0), Vector2(c.x - 6.0, c.y + 10.0), accent.lightened(0.55), 2.0)
			var mirror := PackedVector2Array([
				Vector2(c.x - 10.0, c.y + 16.0), Vector2(c.x + 6.0, c.y - 12.0),
				Vector2(c.x + 11.0, c.y - 9.0), Vector2(c.x - 5.0, c.y + 19.0),
			])
			draw_colored_polygon(mirror, Color("b9d2cf"))
			draw_line(Vector2(c.x - 6.0, c.y + 10.0), Vector2(c.x + 16.0, c.y - 30.0), accent.lightened(0.60), 2.0)
			draw_circle(Vector2(c.x + 16.0, c.y - 30.0), 4.0, accent.lightened(0.75))
			draw_arc(Vector2(c.x + 16.0, c.y - 30.0), 9.0, 0.0, TAU, 20, soft, 1.0, true)
			draw_line(Vector2(c.x - 38.0, c.y + 22.0), Vector2(c.x + 38.0, c.y + 22.0), Color(0.24, 0.30, 0.28, 0.65), 1.0)
		"satellite":
			var body := Rect2(c.x - 12.0, c.y - 15.0, 24.0, 30.0)
			draw_rect(body, Color("c9c3b2"))
			draw_rect(Rect2(body.position.x - 27.0, body.position.y + 4.0, 18.0, 20.0), Color("6b8f9a"))
			draw_rect(Rect2(body.end.x + 9.0, body.position.y + 4.0, 18.0, 20.0), Color("6b8f9a"))
			for i in 3:
				var y := body.position.y + 8.0 + float(i) * 6.0
				draw_line(Vector2(body.position.x - 25.0, y), Vector2(body.position.x - 11.0, y), soft, 0.8)
				draw_line(Vector2(body.end.x + 11.0, y), Vector2(body.end.x + 25.0, y), soft, 0.8)
			draw_line(Vector2(c.x, body.position.y), Vector2(c.x, body.position.y - 9.0), Color("c9c3b2"), 1.6)
			draw_circle(Vector2(c.x, body.position.y - 10.0), 3.0, accent.lightened(0.65))
			draw_arc(c, 37.0, PI * 1.08, PI * 1.82, 24, Color(0.55, 0.72, 0.62, 0.55), 1.2, true)
			draw_circle(Vector2(c.x + 32.0, c.y - 12.0), 2.2, accent.lightened(0.75))
		"laptop":
			var screen := Rect2(c.x - 32.0, c.y - 30.0, 64.0, 42.0)
			draw_rect(screen, Color("1a211f"))
			draw_rect(screen.grow(-3.0), Color("273532"))
			for row in 2:
				for col in 3:
					var cell := Rect2(screen.position.x + 7.0 + float(col) * 17.5,
						screen.position.y + 7.0 + float(row) * 14.0, 13.0, 10.0)
					draw_rect(cell, Color(0.34, 0.48, 0.45, 0.65))
					draw_circle(cell.position + Vector2(6.5, 3.4), 1.8, Color(0.72, 0.80, 0.75, 0.80))
			draw_rect(Rect2(c.x - 38.0, c.y + 12.0, 76.0, 8.0), Color("9aa39c"))
			draw_line(Vector2(c.x - 3.0, c.y + 12.0), Vector2(c.x + 3.0, c.y + 12.0), Color(0.22, 0.28, 0.26), 1.0)
			var cable := PackedVector2Array([
				Vector2(c.x - 38.0, c.y + 17.0), Vector2(c.x - 44.0, c.y + 27.0),
				Vector2(c.x - 36.0, c.y + 34.0), Vector2(c.x - 42.0, c.y + 40.0),
			])
			draw_polyline(cable, Color("6b8f9a"), 1.6, true)
		"chip":
			for i in 3:
				var plate := Rect2(c.x - 26.0, c.y - 26.0 + float(i) * 10.0, 52.0, 7.0)
				draw_rect(plate, Color("c7a35a") if i != 1 else Color("b48d45"))
				draw_line(Vector2(plate.position.x + 4.0, plate.position.y + 2.0),
					Vector2(plate.end.x - 4.0, plate.position.y + 2.0), Color(1.0, 0.90, 0.68, 0.55), 1.0)
			draw_line(Vector2(c.x, c.y - 4.0), Vector2(c.x, c.y + 8.0), Color("6d5734"), 2.0)
			var chip := Rect2(c.x - 14.0, c.y + 8.0, 28.0, 20.0)
			draw_rect(chip, Color("4a3b28"))
			draw_rect(chip.grow(-3.0), Color("b08a3e"))
			draw_circle(chip.get_center(), 3.0, Color("e4cf9a"))
			for i in 4:
				var x := chip.position.x + 3.0 + float(i) * 7.0
				draw_line(Vector2(x, chip.end.y), Vector2(x, chip.end.y + 4.0), Color("c7a35a"), 1.0)
			draw_circle(Vector2(c.x + 30.0, c.y - 28.0), 3.0, Color(0.72, 0.86, 0.92, 0.55))


func _draw_drop_hint() -> void:
	if _dragging.is_empty() or _phase != Phase.ARRANGE:
		return
	var year := _museum.year_for(_dragging)
	var table_rect := _museum.table_rect_for(_dragging)
	var card_center := _drag_point - _drag_offset + table_rect.size * 0.5
	var nearest := -1
	var best := 1.0e20
	for i in range(1, PIN_YEARS.size()):
		var pin: Vector2 = PIN_POINTS[i]
		var slot_center := Vector2(pin.x, pin.y + SLOT_SIZE.y * 0.5)
		var distance := card_center.distance_to(slot_center)
		if distance < best:
			best = distance
			nearest = i
	if nearest < 0 or best > PIN_DROP:
		return
	var pin: Vector2 = PIN_POINTS[nearest]
	var correct := int(PIN_YEARS[nearest]) == year
	var color := Color(0.56, 0.86, 0.58, 0.90) if correct else Color(0.92, 0.52, 0.36, 0.90)
	var slot := Rect2(pin.x - SLOT_SIZE.x * 0.5, pin.y, SLOT_SIZE.x, SLOT_SIZE.y)
	draw_rect(slot.grow(6.0), Color(0.05, 0.03, 0.02, 0.40), false, 4.0)
	draw_rect(slot.grow(6.0), color, false, 2.0)


func _draw_dragging_card() -> void:
	if _dragging.is_empty() or _phase != Phase.ARRANGE:
		return
	var rect := _museum.table_rect_for(_dragging)
	if rect.size == Vector2.ZERO:
		return
	var moved := Rect2(_drag_point - _drag_offset, rect.size)
	_draw_card(_museum.card_by_id(_dragging), moved, true)


func _draw_case() -> void:
	draw_rect(Rect2(1000.0, 548.0, 224.0, 60.0), Color("43301e"))
	draw_rect(Rect2(1000.0, 548.0, 224.0, 6.0), Color("6a4e2e"))
	draw_rect(Rect2(1000.0, 284.0, 224.0, 14.0), Color("4a3521"))
	draw_rect(Rect2(1004.0, 298.0, 216.0, 250.0), Color("171a17"))
	draw_rect(Rect2(1004.0, 298.0, 216.0, 250.0), Color(0.54, 0.66, 0.62, 0.08))
	draw_line(Vector2(1004.0, 298.0), Vector2(1004.0, 548.0), Color(0.62, 0.52, 0.36, 0.55), 2.0)
	draw_line(Vector2(1220.0, 298.0), Vector2(1220.0, 548.0), Color(0.24, 0.18, 0.11, 0.65), 2.0)
	if _museum.all_placed():
		var glow := 0.5 + 0.5 * sin(_elapsed * 1.8)
		draw_circle(Vector2(1112.0, 400.0), 76.0, Color(1.0, 0.84, 0.54, 0.035 + 0.015 * glow))
		draw_circle(Vector2(1112.0, 336.0), 8.0, Color(1.0, 0.88, 0.60, 0.55))
		draw_line(Vector2(1112.0, 344.0), Vector2(1112.0, 360.0), Color(1.0, 0.88, 0.60, 0.16), 2.0)
	var has_letter := _phase != Phase.LETTER or _sealed
	draw_line(Vector2(1080.0, 462.0), Vector2(1112.0, 390.0), Color("6f5637"), 3.0)
	draw_line(Vector2(1144.0, 462.0), Vector2(1112.0, 390.0), Color("6f5637"), 3.0)
	draw_line(Vector2(1076.0, 462.0), Vector2(1148.0, 462.0), Color("6f5637"), 3.0)
	draw_rect(Rect2(1024.0, 534.0, 176.0, 18.0), Color("3a2918"))
	_text_center(1112.0, 547.0, "一九五八 · 开学信", 9, Color(0.82, 0.68, 0.45, 0.90))
	if has_letter:
		_draw_case_letter()
	draw_rect(Rect2(1004.0, 298.0, 216.0, 250.0), Color(0.58, 0.70, 0.64, 0.10), false, 1.0)
	draw_line(Vector2(1020.0, 318.0), Vector2(1070.0, 308.0), Color(1.0, 1.0, 1.0, 0.07), 2.0)
	draw_line(Vector2(1160.0, 520.0), Vector2(1206.0, 508.0), Color(1.0, 1.0, 1.0, 0.05), 3.0)
	_text_center(1112.0, 574.0, "临时展 · 回信", 9, Color(0.62, 0.52, 0.38, 0.70))


func _draw_case_letter() -> void:
	var rect: Rect2 = CASE_LETTER
	draw_rect(Rect2(rect.position + Vector2(3.0, 4.0), rect.size), Color(0.02, 0.02, 0.01, 0.42))
	draw_rect(rect, Color("d9c9a7"))
	draw_rect(rect, Color("9e875f"), false, 1.0)
	for i in 4:
		var y := rect.position.y + 16.0 + float(i) * 12.0
		draw_line(Vector2(rect.position.x + 12.0, y), Vector2(rect.end.x - 12.0, y),
			Color(0.36, 0.28, 0.18, 0.28), 1.0)
	draw_circle(Vector2(rect.get_center().x, rect.end.y - 16.0), 9.0, Color("8f2f25"))
	draw_circle(Vector2(rect.get_center().x, rect.end.y - 16.0), 5.5, Color("b14636"))
	draw_line(Vector2(rect.position.x + 8.0, rect.position.y + 8.0),
		Vector2(rect.position.x + 26.0, rect.position.y + 8.0), Color(0.34, 0.26, 0.16, 0.40), 1.4)


func _draw_letter_overlay() -> void:
	if _phase != Phase.LETTER:
		return
	var alpha := clampf(_letter_time / 0.35, 0.0, 1.0)
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 648.0), Color(0.02, 0.015, 0.01, 0.52 * alpha))
	var rect: Rect2 = LETTER_RECT
	draw_rect(Rect2(rect.position + Vector2(9.0, 12.0), rect.size), Color(0.01, 0.01, 0.005, 0.45 * alpha))
	draw_rect(Rect2(rect.position - Vector2(3.0, 3.0), rect.size + Vector2(6.0, 6.0)),
		Color(0.62, 0.52, 0.36, 0.35 * alpha))
	draw_rect(rect, Color(0.88, 0.80, 0.64, alpha))
	draw_rect(Rect2(rect.position + Vector2(6.0, 6.0), rect.size - Vector2(12.0, 12.0)),
		Color(0.95, 0.89, 0.75, alpha), false, 1.0)
	var ink := Color(0.22, 0.16, 0.10, alpha)
	var soft := Color(0.34, 0.26, 0.17, 0.78 * alpha)
	var faint := Color(0.42, 0.33, 0.22, 0.40 * alpha)
	_text(Vector2(372.0, 176.0), "一九五八年秋 · 开学信", 22, ink, true)
	var stamp := Rect2(832.0, 158.0, 64.0, 24.0)
	draw_rect(stamp, Color(0.58, 0.14, 0.11, 0.72 * alpha), false, 1.5)
	_text_center(stamp.get_center().x, 175.0, "未寄出", 11, Color(0.62, 0.14, 0.11, 0.88 * alpha))
	draw_line(Vector2(372.0, 190.0), Vector2(896.0, 190.0), Color(0.44, 0.34, 0.21, 0.45 * alpha), 1.2)
	_text(Vector2(372.0, 220.0), "学校办起来了。往后会是什么样，我们不知道；", 14, soft)
	_text(Vector2(372.0, 242.0), "这封信先留在这里。", 14, soft)
	_text(Vector2(372.0, 266.0), "—— 一九五八年秋，开学不久的几个年轻人", 10, faint)
	draw_line(Vector2(372.0, 286.0), Vector2(896.0, 286.0), Color(0.48, 0.18, 0.14, 0.42 * alpha), 1.2)
	_text_center(634.0, 310.0, "回信 · 二〇二六", 17, Color(0.34, 0.22, 0.13, alpha), true)
	for i in Museum.CARDS.size():
		var data: Dictionary = Museum.CARDS[i]
		var y := 342.0 + float(i) * 27.0
		draw_circle(Vector2(382.0, y - 5.0), 2.6, Color(0.58, 0.20, 0.15, 0.82 * alpha))
		_text(Vector2(396.0, y), str(data["line"]), 13, Color(0.25, 0.18, 0.11, alpha))
	var close_y := 486.0
	_text(Vector2(372.0, close_y), "二〇二六年，信收到了。我们在校史馆里，把它接着写下去。", 14, soft)
	_text(Vector2(372.0, close_y + 20.0), "—— 二〇二六年，校史馆", 10, faint)
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.2)
	draw_circle(SEAL_CENTER + Vector2(1.0, 2.0), 21.0, Color(0.16, 0.04, 0.03, 0.45 * alpha))
	draw_circle(SEAL_CENTER, 20.0, Color(0.44, 0.10, 0.08, 0.92 * alpha))
	draw_circle(SEAL_CENTER, 17.0, Color(0.69, 0.18, 0.13, 0.96 * alpha))
	draw_circle(SEAL_CENTER - Vector2(2.0, 2.0), 14.0, Color(0.79, 0.25, 0.16, 0.96 * alpha))
	draw_arc(SEAL_CENTER, 16.0, 0.0, TAU, 32, Color(0.40, 0.09, 0.07, 0.55 * alpha), 1.2, true)
	draw_arc(SEAL_CENTER, 23.0 + pulse * 3.0, 0.0, TAU, 32, Color(0.62, 0.18, 0.12, 0.32 * alpha), 2.0, true)
	_text_center(SEAL_CENTER.x, SEAL_CENTER.y + 5.0, "回", 15, Color(0.97, 0.84, 0.62, 0.86 * alpha))
	_text_center(SEAL_CENTER.x, SEAL_CENTER.y + 38.0, "点红蜡 · 封上回信", 11, Color(0.34, 0.24, 0.15, 0.85 * alpha))


func _text(pos: Vector2, text: String, font_size: int, color: Color, title := false) -> void:
	var font: Font = C1958Fonts.calligraphy() if title else ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _text_center(center_x: float, baseline_y: float, text: String, font_size: int, color: Color,
		title := false) -> void:
	var font: Font = C1958Fonts.calligraphy() if title else ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(center_x - width * 0.5, baseline_y), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
