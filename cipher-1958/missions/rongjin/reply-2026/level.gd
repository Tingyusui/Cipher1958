# 《密信·1958》2026 回信 —— 倒着走完校史长廊，在第一展厅写下回信
extends Control

const Museum = preload("./museum.gd")
const SIZE := Museum.SIZE
const WORLD_W := Museum.WORLD_W
const SCROLL_MAX := Museum.SCROLL_MAX
const BAY_SPACING := Museum.BAY_SPACING
const BAY_CENTERS := Museum.BAY_CENTERS
const BAYS := Museum.BAYS

const LEFT_PAGE := Rect2(74.0, 96.0, 526.0, 534.0)
const RIGHT_PAGE := Rect2(680.0, 96.0, 526.0, 534.0)
const SEAL_CENTER := Vector2(1120.0, 594.0)
const SEAL_PICK := 40.0

const WALK_SPEED := 780.0
const WHEEL_STEP := 220.0
const FINALE_HOLD := 4.8
const SEAL_HOLD := 1.0
const TYPING_START := 0.9
const REPLY_FONT := 11
const REPLY_LINE := 19.0
const REPLY_WIDTH := 454.0
const GATE_AHEAD := 80.0

enum Phase { WALK, LETTER, SEAL, FINALE, FINISHED }

var _phase := Phase.WALK
var _scroll := SCROLL_MAX
var _scroll_goal := SCROLL_MAX
var _dragging := false
var _pointer := -1
var _drag_start_x := 0.0
var _drag_start_scroll := 0.0
var _active_bay := -1
var _active_puzzle := ""
var _drag_puzzle := ""
var _drag_pos := Vector2.ZERO
var _drag_offset := Vector2.ZERO
var _solved: Dictionary = {}
var _heat_done: Array[bool] = [false, false, false]
var _cool_stage := 0
var _elapsed := 0.0
var _letter_time := 0.0
var _seal_time := 0.0
var _finale_time := 0.0
var _result_timer := 0.0
var _visible_chars := 0
var _typing_done := false
var _reply_glyphs: Array[Dictionary] = []
var _reply_times: Array[float] = []
var _last_section := 3
var _has_walked := false
var _scene_scale := 1.0
var _scene_offset := Vector2.ZERO
var _toast_tween: Tween

@onready var _museum: Museum = $Room
@onready var _header: HBoxContainer = $Header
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
	_last_section = _section_index()
	_show_stock()
	_update_status()
	_show_toast("闭馆前最后一天 · 往回走", 4.0)


func _fit_scene() -> void:
	_scene_scale = minf(size.x / SIZE.x, size.y / SIZE.y)
	_scene_offset = (size - SIZE * _scene_scale) * 0.5
	queue_redraw()


# ============================================================ 输入

func _input(event: InputEvent) -> void:
	var handled := false
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.device != InputEvent.DEVICE_ID_EMULATION:
				handled = _pointer_button(-1, event.position, event.pressed)
		elif event.pressed and _phase == Phase.WALK:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_scroll_goal = _clamp_scroll(_scroll_goal - WHEEL_STEP)
				handled = true
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_scroll_goal = _clamp_scroll(_scroll_goal + WHEEL_STEP)
				handled = true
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
	if position.y < 80.0:
		return false
	var point := _scene_point(position)
	if pressed:
		if _phase == Phase.WALK:
			var world := point + Vector2(_scroll, 0.0)
			if _scroll <= 46.0 and Museum.LETTER_PICK.has_point(world):
				_try_open_letter()
				return true
			if _active_bay >= 0 and _puzzle_press(pointer, world):
				return true
			_dragging = true
			_pointer = pointer
			_drag_start_x = point.x
			_drag_start_scroll = _scroll
			return true
		elif _phase == Phase.LETTER:
			if not _typing_done:
				if _letter_time > 1.2:
					_finish_typing()
				return true
			if point.distance_to(SEAL_CENTER) <= SEAL_PICK:
				_seal_reply()
			return true
		return false
	if not _drag_puzzle.is_empty() and pointer == _pointer:
		var world := point + Vector2(_scroll, 0.0)
		var puzzle := _drag_puzzle
		_drag_puzzle = ""
		_pointer = -1
		if canceled or _prop_rect(_active_bay, puzzle).grow(6.0).has_point(world):
			queue_redraw()
		else:
			_drop_puzzle(puzzle, world)
		return true
	if _dragging and pointer == _pointer:
		var moved := absf(point.x - _drag_start_x) > 8.0
		_dragging = false
		_pointer = -1
		_scroll_goal = _scroll
		if not moved and not canceled:
			_walk_step(-1.0 if point.x < SIZE.x * 0.5 else 1.0)
		return true
	return false


func _pointer_motion(pointer: int, position: Vector2) -> bool:
	if _scene_scale <= 0.0:
		return false
	if not _drag_puzzle.is_empty() and pointer == _pointer:
		_drag_pos = _scene_point(position) + Vector2(_scroll, 0.0)
		queue_redraw()
		return true
	if not _dragging or pointer != _pointer:
		return false
	var point := _scene_point(position)
	_scroll = _clamp_scroll(_drag_start_scroll - (point.x - _drag_start_x))
	_scroll_goal = _scroll
	queue_redraw()
	return true


func _scene_point(position: Vector2) -> Vector2:
	return (position - _scene_offset) / _scene_scale


func _walk_step(direction: float) -> void:
	if _phase != Phase.WALK:
		return
	_scroll_goal = _clamp_scroll(_scroll_goal + direction * BAY_SPACING)


func _cancel_drag() -> void:
	if not _dragging and _drag_puzzle.is_empty():
		return
	_dragging = false
	_drag_puzzle = ""
	_pointer = -1
	_scroll_goal = _scroll
	queue_redraw()


func _clamp_scroll(value: float) -> float:
	return clampf(value, _scroll_floor(), SCROLL_MAX)


func _scroll_floor() -> float:
	var floor_scroll := 0.0
	for i in BAYS.size():
		if str(BAYS[i]["puzzle"]).is_empty() or _solved.has(i):
			continue
		floor_scroll = maxf(floor_scroll, BAY_CENTERS[i] - SIZE.x * 0.5 - GATE_AHEAD)
	return floor_scroll


func _all_solved() -> bool:
	for i in BAYS.size():
		if not str(BAYS[i]["puzzle"]).is_empty() and not _solved.has(i):
			return false
	return true


func _try_open_letter() -> void:
	if not _all_solved():
		_show_toast("先让五段记忆亮起来", 2.4)
		return
	_open_letter()


# ============================================================ 玩法

func _update_active_bay() -> void:
	if not _drag_puzzle.is_empty():
		return
	var center := _scroll + SIZE.x * 0.5
	var best := -1
	for i in BAYS.size():
		if str(BAYS[i]["puzzle"]).is_empty() or _solved.has(i):
			continue
		if absf(BAY_CENTERS[i] - center) < 300.0:
			best = i
			break
	if best == _active_bay:
		return
	_active_bay = best
	_active_puzzle = str(BAYS[best]["puzzle"]) if best >= 0 else ""
	_drag_puzzle = ""
	_update_status()


func _puzzle_press(pointer: int, world: Vector2) -> bool:
	if _active_bay < 0:
		return false
	if _active_puzzle == "cooling":
		if _cool_stage < 3:
			for i in 3:
				if not _heat_done[i] and _heat_rect(_active_bay, i).has_point(world):
					_heat_done[i] = true
					_cool_stage += 1
					if _cool_stage >= 3:
						_show_toast("到十毫开尔文了 · 点芯片采样", 2.8)
					queue_redraw()
					return true
			if _chip_rect(_active_bay).has_point(world):
				_show_toast("先点掉三处热噪", 1.8)
				return true
			return false
		if _chip_rect(_active_bay).has_point(world):
			_solve_active()
			return true
		return false
	var prop := _prop_rect(_active_bay, _active_puzzle)
	if not prop.grow(8.0).has_point(world):
		return false
	_drag_puzzle = _active_puzzle
	_pointer = pointer
	_drag_pos = world
	_drag_offset = world - prop.position
	queue_redraw()
	return true


func _drop_puzzle(puzzle: String, world: Vector2) -> void:
	if _active_bay < 0:
		return
	match puzzle:
		"chalk":
			if _chalk_target(_active_bay).grow(24.0).has_point(world):
				_solve_active()
			else:
				_reject("把粉笔拖到黑板中间")
		"mirror":
			if _mirror_target(_active_bay).grow(24.0).has_point(world):
				_solve_active()
			else:
				_reject("把反射镜拖到光路的缺口上")
		"beacon":
			if _beacon_target(_active_bay).grow(20.0).has_point(world):
				_solve_active()
			else:
				_reject("把红色信标拖到卫星上")
		"cable":
			var port := _port_at(_active_bay, world)
			if port == 2:
				_solve_active()
			elif port >= 0:
				_reject("这是电源口或 USB 口 · 找网口")
			else:
				_reject("把网线插进扩展坞的网口")
	queue_redraw()


func _reject(text: String) -> void:
	_show_toast(text, 1.8)
	queue_redraw()


func _solve_active() -> void:
	if _active_bay < 0:
		return
	var index := _active_bay
	_solved[index] = true
	_active_bay = -1
	_active_puzzle = ""
	_drag_puzzle = ""
	_pointer = -1
	if _all_solved():
		_show_toast("五段记忆都亮了 · 去第一展厅", 4.0)
	else:
		_show_toast("%s · %s" % [str(BAYS[index]["year"]), str(BAYS[index]["title"])], 3.2)
	_show_stock()
	_update_status()
	queue_redraw()


func _solved_count() -> int:
	return _solved.size()


func _heat_rect(index: int, slot: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	match slot:
		0:
			return Rect2(cx - 78.0, 322.0, 34.0, 34.0)
		1:
			return Rect2(cx + 44.0, 348.0, 34.0, 34.0)
	return Rect2(cx - 14.0, 290.0, 34.0, 34.0)


func _chip_rect(index: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	return Rect2(cx - 34.0, 306.0, 68.0, 70.0)


func _prop_rect(index: int, puzzle: String) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	match puzzle:
		"chalk":
			return Rect2(cx + 30.0, 396.0, 42.0, 18.0)
		"mirror":
			return Rect2(cx - 150.0, 440.0, 52.0, 34.0)
		"beacon":
			return Rect2(cx + 96.0, 264.0, 32.0, 32.0)
		"cable":
			return Rect2(cx - 36.0, 436.0, 42.0, 24.0)
	return Rect2(cx, 0.0, 1.0, 1.0)


func _chalk_target(index: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	return Rect2(cx - 96.0, 276.0, 192.0, 68.0)


func _mirror_target(index: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	return Rect2(cx - 28.0, 338.0, 56.0, 56.0)


func _beacon_target(index: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	return Rect2(cx - 30.0, 276.0, 60.0, 60.0)


func _port_rect(index: int, slot: int) -> Rect2:
	var cx: float = BAY_CENTERS[index]
	return Rect2(cx + 88.0, 400.0 + float(slot) * 16.0, 28.0, 12.0)


func _port_at(index: int, world: Vector2) -> int:
	var best := -1
	var best_distance := 18.0
	for slot in 3:
		var rect := _port_rect(index, slot)
		if rect.has_point(world):
			return slot
		var distance := rect.get_center().distance_to(world)
		if distance < best_distance:
			best_distance = distance
			best = slot
	return best


# ============================================================ 流程

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _phase == Phase.WALK:
		var direction := 0.0
		if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
			direction -= 1.0
		if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
			direction += 1.0
		if direction != 0.0:
			_scroll_goal = _clamp_scroll(_scroll_goal + direction * WALK_SPEED * delta)
		if not _dragging:
			_scroll = move_toward(_scroll, _scroll_goal, WALK_SPEED * 1.8 * delta)
		if _scroll < SCROLL_MAX - 80.0:
			_has_walked = true
		_update_active_bay()
		_update_walk_hints()
		_show_stock()
		_update_status()
	elif _phase == Phase.LETTER:
		_letter_time += delta
		_update_typing()
	elif _phase == Phase.SEAL:
		_seal_time += delta
		if _seal_time >= SEAL_HOLD:
			_begin_finale()
	elif _phase == Phase.FINALE:
		_finale_time += delta
		_result_timer -= delta
		if _result_timer <= 0.0:
			_finish(true)
	queue_redraw()


func _update_walk_hints() -> void:
	var section := _section_index()
	if _active_bay < 0 and section != _last_section:
		_last_section = section
		_show_toast(_section_text(section), 3.2)


func _section_index() -> int:
	var center := _scroll + SIZE.x * 0.5
	if center < 900.0:
		return 0
	if center < 2940.0:
		return 1
	if center < 3620.0:
		return 2
	return 3


func _section_text(index: int) -> String:
	match index:
		0:
			return "肇启京华 · 一九五八 — 一九六九"
		1:
			return "弦歌继起 · 一九七〇 — 一九九二"
		2:
			return "世纪新章 · 一九九三 — 二〇〇八"
	return "专题展区 · 二〇〇九 — 二〇二六"


func _current_bay_index() -> int:
	var center := _scroll + SIZE.x * 0.5
	var best := 0
	var best_distance := 1.0e20
	for i in BAY_CENTERS.size():
		var distance := absf(BAY_CENTERS[i] - center)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func _open_letter() -> void:
	if _phase != Phase.WALK or _scroll > 46.0 or not _all_solved():
		return
	_phase = Phase.LETTER
	_letter_time = 0.0
	_visible_chars = 0
	_typing_done = false
	_build_reply_layout()
	_scroll_goal = _scroll
	_toast.hide()
	_show_stock()
	_update_status()
	queue_redraw()


func _build_reply_layout() -> void:
	_reply_glyphs.clear()
	_reply_times.clear()
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var x0 := RIGHT_PAGE.position.x + 36.0
	var x := x0
	var y := RIGHT_PAGE.position.y + 118.0
	var t := 0.0
	var text: String = Museum.REPLY_TEXT
	for i in text.length():
		var ch := text[i]
		if ch == "\n":
			x = x0
			y += REPLY_LINE
			t += 0.22
			continue
		var width := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, REPLY_FONT).x
		if x + width > x0 + REPLY_WIDTH:
			x = x0
			y += REPLY_LINE
		_reply_glyphs.append({"ch": ch, "pos": Vector2(x, y), "w": width})
		_reply_times.append(t)
		var delay := 0.030
		if ch == "。":
			delay += 0.16
		elif ch == "，":
			delay += 0.07
		elif ch == "；" or ch == "：":
			delay += 0.10
		elif ch == "！" or ch == "？":
			delay += 0.16
		elif ch == "、":
			delay += 0.05
		t += delay
		x += width


func _update_typing() -> void:
	var t := _letter_time - TYPING_START
	if t <= 0.0:
		return
	while _visible_chars < _reply_times.size() and _reply_times[_visible_chars] <= t:
		_visible_chars += 1
	if not _typing_done and _visible_chars >= _reply_glyphs.size():
		_typing_done = true
		_show_toast("回信写完了 · 点红蜡", 2.8)
		_update_status()


func _finish_typing() -> void:
	if _typing_done:
		return
	_visible_chars = _reply_glyphs.size()
	_typing_done = true
	_show_toast("回信写完了 · 点红蜡", 2.8)
	_update_status()
	queue_redraw()


func _seal_reply() -> void:
	if _phase != Phase.LETTER or not _typing_done:
		return
	_phase = Phase.SEAL
	_seal_time = 0.0
	_show_toast("回信已封 · 闭馆", 2.4)
	_update_status()
	queue_redraw()


func _begin_finale() -> void:
	if _phase != Phase.SEAL:
		return
	_phase = Phase.FINALE
	_finale_time = 0.0
	_result_timer = FINALE_HOLD
	_header.hide()
	_toast.hide()
	queue_redraw()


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
	var text := "记忆 · %d / 5" % _solved_count()
	if _phase == Phase.LETTER or _phase == Phase.SEAL:
		text = "馆藏 · 一九五九"
	if _stock.text != text:
		_stock.text = text


func _update_status() -> void:
	if _phase == Phase.FINISHED:
		return
	var text := ""
	match _phase:
		Phase.WALK:
			if _scroll <= 46.0:
				text = "第一展厅 · 点开那封信" if _all_solved() else "第一展厅 · 还差几段记忆"
			elif _active_bay >= 0:
				text = "%s · %s" % [str(BAYS[_active_bay]["year"]), str(BAYS[_active_bay]["hint"])]
			else:
				text = "拖动 / ← 往回走 · 到一九五八"
		Phase.LETTER:
			if _typing_done:
				text = "点红蜡 · 封上回信"
			else:
				text = "读信 · 逐字写回信"
		Phase.SEAL:
			text = "回信已封 · 闭馆"
		Phase.FINALE:
			text = "主线终"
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b0906"))
	draw_set_transform(_scene_offset - Vector2(_scroll, 0.0) * _scene_scale, 0.0,
		Vector2.ONE * _scene_scale)
	_draw_corridor()
	_draw_end_walls()
	_draw_bays()
	_draw_letter_glow()

	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	_draw_air()
	_draw_vignette()
	if _phase == Phase.WALK:
		_draw_footer()
		_draw_walk_hint()
	_draw_letter_overlay()
	_draw_finale()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _phase != Phase.FINALE and _phase != Phase.FINISHED:
		draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.052, 0.043, 0.033, 0.94))
		draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0),
			Color(0.60, 0.49, 0.34, 0.40), 1.5)


func _draw_corridor() -> void:
	# 顶棚
	draw_rect(Rect2(0.0, 72.0, WORLD_W, 46.0), Color("332d24"))
	draw_rect(Rect2(0.0, 72.0, WORLD_W, 9.0), Color("272219"))
	draw_rect(Rect2(0.0, 108.0, WORLD_W, 10.0), Color("453d30"))
	draw_line(Vector2(0.0, 118.0), Vector2(WORLD_W, 118.0), Color(0.78, 0.65, 0.46, 0.22), 1.5)
	# 墙面分三带，做出上亮下暗
	draw_rect(Rect2(0.0, 118.0, WORLD_W, 180.0), Color("5d5544"))
	draw_rect(Rect2(0.0, 298.0, WORLD_W, 180.0), Color("575040"))
	draw_rect(Rect2(0.0, 478.0, WORLD_W, 126.0), Color("51493a"))
	for i in 24:
		var x := float(i) * 280.0
		draw_line(Vector2(x, 118.0), Vector2(x, 604.0), Color(0.18, 0.15, 0.11, 0.05), 16.0)
	# 墙裙与踢脚
	draw_rect(Rect2(0.0, 604.0, WORLD_W, 42.0), Color("463726"))
	draw_line(Vector2(0.0, 604.0), Vector2(WORLD_W, 604.0), Color(0.78, 0.63, 0.42, 0.24), 2.0)
	draw_line(Vector2(0.0, 646.0), Vector2(WORLD_W, 646.0), Color("1f1710"), 4.0)
	# 地面
	draw_rect(Rect2(0.0, 646.0, WORLD_W, 74.0), Color("2a2118"))
	for i in 34:
		var y := 652.0 + float(i) * 2.2
		draw_line(Vector2(0.0, y), Vector2(WORLD_W, y), Color(0.14, 0.11, 0.07, 0.18), 1.0)
	for i in 38:
		var x := float(i) * 180.0
		draw_line(Vector2(x, 646.0), Vector2(x - 60.0, 720.0), Color(0.12, 0.09, 0.06, 0.26), 1.0)
	# 柱与壁灯
	for i in 10:
		var x := 220.0 + float(i) * 680.0
		_draw_pilaster(x)
		if i > 0:
			_draw_sconce(x)
	_draw_sconce(6680.0 - 4.0)
	# 长凳
	_draw_bench(900.0)
	_draw_bench(5660.0)
	# 分区旗
	for sign in Museum.SECTION_SIGNS:
		_draw_section_banner(float(sign["x"]), str(sign["text"]))


func _draw_section_banner(x: float, text: String) -> void:
	var parts := text.split(" · ")
	var title := parts[0] if parts.size() > 0 else text
	var years := parts[1].split(" — ") if parts.size() > 1 else PackedStringArray()
	var banner := Rect2(x - 30.0, 172.0, 60.0, 296.0)
	draw_rect(Rect2(banner.position + Vector2(4.0, 5.0), banner.size), Color(0.02, 0.02, 0.015, 0.4))
	draw_rect(banner, Color("4c1f18"))
	draw_rect(banner, Color(0.78, 0.62, 0.36, 0.55), false, 1.2)
	draw_rect(Rect2(banner.position + Vector2(4.0, 4.0), banner.size - Vector2(8.0, 8.0)),
		Color(0.86, 0.70, 0.42, 0.18), false, 1.0)
	var y := 216.0
	for i in title.length():
		_text_center(x, y, title[i], 21, Color(0.94, 0.84, 0.62), true)
		y += 27.0
	draw_line(Vector2(x - 16.0, 322.0), Vector2(x + 16.0, 322.0), Color(0.80, 0.64, 0.38, 0.45), 1.0)
	y = 338.0
	for part in years:
		for i in part.length():
			_text_center(x, y, part[i], 11, Color(0.84, 0.73, 0.53))
			y += 14.0
		_text_center(x, y + 1.0, "—", 10, Color(0.70, 0.58, 0.40, 0.85))
		y += 15.0


func _draw_pilaster(x: float) -> void:
	draw_rect(Rect2(x - 11.0, 118.0, 22.0, 486.0), Color("3f382b"))
	draw_rect(Rect2(x - 11.0, 118.0, 5.0, 486.0), Color("585040"))
	draw_rect(Rect2(x + 5.0, 118.0, 6.0, 486.0), Color("332c21"))
	draw_line(Vector2(x - 11.0, 118.0), Vector2(x - 11.0, 604.0), Color(0.74, 0.60, 0.40, 0.14), 1.0)
	draw_rect(Rect2(x - 17.0, 596.0, 34.0, 8.0), Color("4a3b28"))
	draw_line(Vector2(x - 17.0, 596.0), Vector2(x + 17.0, 596.0), Color(0.78, 0.63, 0.42, 0.25), 1.0)


func _draw_sconce(x: float) -> void:
	var p := Vector2(x, 146.0)
	draw_rect(Rect2(p.x - 12.0, p.y, 24.0, 14.0), Color("6b5332"))
	draw_rect(Rect2(p.x - 15.0, p.y + 14.0, 30.0, 3.0), Color("a8885a"))
	draw_circle(p + Vector2(0.0, 6.0), 24.0, Color(1.0, 0.84, 0.55, 0.035))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-6.0, 20.0), p + Vector2(6.0, 20.0),
		p + Vector2(54.0, 118.0), p + Vector2(-54.0, 118.0),
	]), Color(1.0, 0.86, 0.58, 0.022))


func _draw_bench(x: float) -> void:
	draw_rect(Rect2(x - 74.0, 548.0, 148.0, 11.0), Color("4b3522"))
	draw_rect(Rect2(x - 74.0, 559.0, 148.0, 4.0), Color("2a1e14"))
	for dx in [-62.0, 62.0]:
		draw_line(Vector2(x + dx, 562.0), Vector2(x + dx, 594.0), Color("6a5034"), 5.0)
	draw_line(Vector2(x - 58.0, 574.0), Vector2(x + 58.0, 574.0), Color("6a5034"), 2.0)
	draw_line(Vector2(x - 74.0, 548.0), Vector2(x + 74.0, 548.0), Color(0.84, 0.68, 0.44, 0.22), 1.0)


func _draw_end_walls() -> void:
	draw_rect(Rect2(0.0, 72.0, 26.0, 648.0), Color("191510"))
	draw_rect(Rect2(WORLD_W - 26.0, 72.0, 26.0, 648.0), Color("191510"))
	var left := Rect2(34.0, 168.0, 160.0, 340.0)
	draw_rect(left, Color(0.075, 0.064, 0.048, 0.94))
	draw_rect(left, Color(0.62, 0.50, 0.33, 0.55), false, 1.4)
	_text_center(left.get_center().x, 218.0, "第一展厅", 20, Color(0.91, 0.82, 0.66), true)
	draw_line(Vector2(left.position.x + 22.0, 236.0), Vector2(left.end.x - 22.0, 236.0),
		Color(0.66, 0.53, 0.35, 0.5), 1.0)
	_text_center(left.get_center().x, 266.0, "国 运 所 系", 11, Color(0.79, 0.68, 0.50))
	_text_center(left.get_center().x, 300.0, "一九五八 — 一九五九", 9, Color(0.68, 0.58, 0.43))
	_text_center(left.get_center().x, 442.0, "尾厅 · 一封信", 10, Color(0.82, 0.71, 0.53))
	var right := Rect2(WORLD_W - 194.0, 168.0, 156.0, 340.0)
	draw_rect(right, Color(0.075, 0.064, 0.048, 0.94))
	draw_rect(right, Color(0.62, 0.50, 0.33, 0.55), false, 1.4)
	_text_center(right.get_center().x, 224.0, "尾厅", 22, Color(0.91, 0.82, 0.66), true)
	draw_line(Vector2(right.position.x + 22.0, 242.0), Vector2(right.end.x - 22.0, 242.0),
		Color(0.66, 0.53, 0.35, 0.5), 1.0)
	_text_center(right.get_center().x, 274.0, "闭馆前", 12, Color(0.79, 0.68, 0.50))
	_text_center(right.get_center().x, 296.0, "最后一夜", 12, Color(0.79, 0.68, 0.50))
	_text_center(right.get_center().x, 444.0, "二〇二六 · 秋", 9, Color(0.68, 0.58, 0.43))


func _draw_bays() -> void:
	for i in BAYS.size():
		var cx: float = BAY_CENTERS[i]
		if cx < _scroll - 520.0 or cx > _scroll + SIZE.x + 520.0:
			continue
		_draw_bay(i, cx)
		if not str(BAYS[i]["puzzle"]).is_empty() and not _solved.has(i):
			_draw_gate(i, cx)


func _draw_bay(index: int, cx: float) -> void:
	var data: Dictionary = BAYS[index]
	var kind := str(data["kind"])
	var special := kind == "letter"
	var unsolved := not str(data["puzzle"]).is_empty() and not _solved.has(index)
	var frame := Rect2(cx - 190.0, 176.0, 380.0, 330.0)
	# 聚光灯
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 7.0, 139.0), Vector2(cx + 7.0, 139.0),
		Vector2(cx + 88.0, 186.0), Vector2(cx - 88.0, 186.0),
	]), Color(1.0, 0.85, 0.56, 0.028 if unsolved else 0.055))
	draw_rect(Rect2(cx - 9.0, 132.0, 18.0, 8.0), Color("6f5634"))
	draw_circle(Vector2(cx, 140.0), 30.0, Color(1.0, 0.86, 0.58, 0.03 if unsolved else 0.055))
	# 展龛
	draw_rect(Rect2(frame.position + Vector2(8.0, 10.0), frame.size), Color(0.02, 0.02, 0.015, 0.34))
	draw_rect(frame, Color("2c2117"))
	draw_rect(Rect2(frame.position + Vector2(8.0, 8.0), frame.size - Vector2(16.0, 16.0)),
		Color("77664b"))
	var inner := Rect2(frame.position + Vector2(16.0, 16.0), frame.size - Vector2(32.0, 32.0))
	draw_rect(inner, Color("5a2a22") if special else Color("6f6450"))
	for i in 8:
		var x := inner.position.x + inner.size.x * float(i + 1) / 9.0
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y),
			Color(0.12, 0.10, 0.07, 0.06), 1.0)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 16.0)), Color(0.0, 0.0, 0.0, 0.20))
	draw_rect(Rect2(inner.position, Vector2(16.0, inner.size.y)), Color(0.0, 0.0, 0.0, 0.12))
	draw_rect(Rect2(inner.end - Vector2(16.0, inner.size.y), Vector2(16.0, inner.size.y)),
		Color(0.0, 0.0, 0.0, 0.12))
	# 展品
	_draw_artifact(kind, cx, index)
	if unsolved:
		draw_rect(inner, Color(0.025, 0.030, 0.036, 0.30))
		_draw_puzzle(index, cx)
	# 玻璃与铜角
	draw_line(Vector2(inner.position.x + 28.0, inner.position.y + 20.0),
		Vector2(inner.position.x + 96.0, inner.position.y + 88.0), Color(1.0, 1.0, 1.0, 0.045), 3.0)
	draw_line(Vector2(inner.position.x + 46.0, inner.position.y + 20.0),
		Vector2(inner.position.x + 114.0, inner.position.y + 88.0), Color(1.0, 1.0, 1.0, 0.028), 1.5)
	draw_rect(inner, Color(0.84, 0.90, 0.92, 0.06), false, 1.0)
	var corners := PackedVector2Array([
		inner.position, Vector2(inner.end.x, inner.position.y),
		Vector2(inner.position.x, inner.end.y), inner.end,
	])
	for corner in corners:
		draw_circle(corner, 3.0, Color(0.78, 0.62, 0.37, 0.70))
	# 说明牌
	var plate := Rect2(cx - 232.0, 504.0, 464.0, 100.0)
	draw_rect(Rect2(plate.position + Vector2(5.0, 6.0), plate.size), Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(plate, Color(0.108, 0.090, 0.068, 0.96))
	draw_rect(plate, Color(0.68, 0.54, 0.35, 0.58), false, 1.2)
	draw_rect(Rect2(plate.position + Vector2(4.0, 4.0), plate.size - Vector2(8.0, 8.0)),
		Color(0.86, 0.72, 0.48, 0.10), false, 1.0)
	var tag_text := "%s · %s" % [str(data["year"]), str(data["tag"])]
	if unsolved:
		tag_text = "待亮 · %s · 第 %d 段" % [str(data["year"]), _puzzle_number(index)]
	_text(Vector2(plate.position.x + 18.0, plate.position.y + 20.0), tag_text, 10,
		Color(0.86, 0.70, 0.48, 0.95) if unsolved else Color(0.80, 0.67, 0.47, 0.92))
	_text(Vector2(plate.position.x + 18.0, plate.position.y + 47.0),
		str(data["title"]), 21, Color(0.96, 0.88, 0.72), true)
	if not unsolved and not str(data["puzzle"]).is_empty():
		draw_circle(Vector2(plate.end.x - 20.0, plate.position.y + 17.0), 3.2,
			Color(0.96, 0.79, 0.46, 0.95))
	var body := str(data["story"])
	var body_color := Color(0.79, 0.71, 0.57, 0.90)
	if unsolved:
		body = "玩法 · %s" % str(data["hint"])
		body_color = Color(0.88, 0.72, 0.50, 0.94)
	var lines := _wrap_line(body, 11, 424.0)
	for i in mini(lines.size(), 3):
		_text(Vector2(plate.position.x + 18.0, plate.position.y + 65.0 + float(i) * 13.0),
			lines[i], 11, body_color)


func _draw_letter_glow() -> void:
	if _phase != Phase.WALK or not _all_solved():
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed * 2.4)
	var alpha := 0.10 + 0.08 * pulse
	if _scroll <= 46.0:
		alpha += 0.10
	draw_rect(Rect2(Museum.LETTER_GLOW.position - Vector2(5.0, 5.0),
		Museum.LETTER_GLOW.size + Vector2(10.0, 10.0)),
		Color(1.0, 0.80, 0.46, alpha), false, 2.0)


func _puzzle_number(index: int) -> int:
	var number := 0
	for i in BAYS.size():
		if str(BAYS[i]["puzzle"]).is_empty():
			continue
		number += 1
		if i == index:
			return number
	return 0


func _draw_gate(index: int, cx: float) -> void:
	var gx := cx - 340.0
	var pulse := 0.5 + 0.5 * sin(_elapsed * 2.6)
	for side in [-1.0, 1.0]:
		var px := gx + (33.0 if side > 0.0 else 0.0)
		draw_rect(Rect2(px - 4.0, 540.0, 8.0, 102.0), Color("8a6a3e"))
		draw_rect(Rect2(px - 4.0, 540.0, 3.0, 102.0), Color("b78f55"))
		draw_circle(Vector2(px, 540.0), 5.5, Color("c9a25e"))
		draw_circle(Vector2(px, 540.0), 2.0, Color(0.98, 0.84, 0.58, 0.85))
		draw_rect(Rect2(px - 7.0, 636.0, 14.0, 8.0), Color("6b4c2c"))
	var p0 := Vector2(gx, 560.0)
	var p1 := Vector2(gx + 33.0, 586.0)
	var p2 := Vector2(gx + 66.0, 560.0)
	var rope := PackedVector2Array()
	for s in 13:
		var t := float(s) / 12.0
		rope.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
	draw_polyline(rope, Color(0.26, 0.07, 0.05, 0.95), 6.0, true)
	draw_polyline(rope, Color(0.64, 0.16, 0.11, 0.95), 4.0, true)
	draw_polyline(rope, Color(0.90, 0.44, 0.28, 0.22), 1.2, true)
	draw_line(Vector2(gx + 33.0, 588.0), Vector2(gx + 33.0, 598.0),
		Color(0.74, 0.59, 0.38, 0.85), 1.2)
	var tag := Rect2(gx + 33.0 - 38.0, 598.0, 76.0, 22.0)
	draw_rect(Rect2(tag.position + Vector2(2.0, 3.0), tag.size), Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(tag, Color("dccca8"))
	draw_rect(tag, Color(0.58, 0.40, 0.23, 0.72), false, 1.0)
	_text_center(tag.get_center().x, 613.0, "记忆未亮", 9, Color(0.39, 0.29, 0.18))
	draw_circle(Vector2(tag.position.x + 9.0, tag.position.y + 11.0), 4.0,
		Color(0.63, 0.13, 0.10, 0.75 + 0.2 * pulse))


func _draw_tip(center: Vector2, text: String) -> void:
	var width := 20.0 + float(text.length()) * 9.0
	var rect := Rect2(center.x - width * 0.5, center.y - 9.0, width, 18.0)
	draw_rect(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(rect, Color(0.12, 0.10, 0.075, 0.94))
	draw_rect(rect, Color(0.80, 0.65, 0.42, 0.60), false, 1.0)
	_text_center(center.x, center.y + 4.0, text, 9, Color(0.94, 0.84, 0.66))


func _draw_puzzle(index: int, cx: float) -> void:
	var puzzle := str(BAYS[index]["puzzle"])
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.4)
	var dragging := _drag_puzzle == puzzle
	match puzzle:
		"chalk":
			var target := _chalk_target(index)
			var near := dragging and target.grow(24.0).has_point(_drag_pos)
			draw_rect(target, Color(0.98, 0.86, 0.58, 0.18 + 0.12 * pulse), false, 1.6)
			_draw_dashed_rect(target.grow(4.0), Color(0.98, 0.88, 0.62, 0.24 + 0.14 * pulse))
			_text_center(cx, 310.0, "1978.3.8", 13,
				Color(0.96, 0.93, 0.82, 0.16 + 0.10 * pulse), true)
			_text_center(cx, 330.0, "把日期写回黑板", 9, Color(0.87, 0.86, 0.76, 0.38))
			var shelf := Rect2(cx + 24.0, 412.0, 54.0, 5.0)
			draw_rect(shelf, Color("6a4f30"))
			draw_line(shelf.position, Vector2(shelf.end.x, shelf.position.y),
				Color(0.86, 0.68, 0.44, 0.40), 1.0)
			if dragging:
				_draw_prop("chalk", Rect2(_drag_pos - _drag_offset, _prop_rect(index, puzzle).size))
				if near:
					draw_rect(target, Color(0.60, 0.95, 0.62, 0.18), false, 2.0)
			else:
				_draw_prop("chalk", _prop_rect(index, puzzle))
				_draw_tip(_prop_rect(index, puzzle).get_center() + Vector2(0.0, -18.0), "拖")
		"mirror":
			var target := _mirror_target(index)
			var near := dragging and target.grow(24.0).has_point(_drag_pos)
			draw_dashed_line(Vector2(cx - 96.0, 366.0), Vector2(cx + 88.0, 366.0),
				Color(0.94, 0.76, 0.46, 0.25 + 0.10 * pulse), 2.0, 6.0)
			draw_rect(target, Color(0.94, 0.78, 0.50, 0.18 + 0.12 * pulse), false, 1.6)
			draw_line(Vector2(cx - 20.0, 378.0), Vector2(cx + 20.0, 338.0),
				Color(0.94, 0.80, 0.54, 0.30 + 0.16 * pulse), 2.0)
			_text_center(cx, 414.0, "光路缺口", 9, Color(0.88, 0.78, 0.58, 0.60))
			if dragging:
				_draw_prop("mirror", Rect2(_drag_pos - _drag_offset, _prop_rect(index, puzzle).size))
				if near:
					draw_rect(target, Color(0.60, 0.95, 0.62, 0.18), false, 2.0)
			else:
				_draw_prop("mirror", _prop_rect(index, puzzle))
				_draw_tip(_prop_rect(index, puzzle).get_center() + Vector2(0.0, -18.0), "拖")
		"beacon":
			var target := _beacon_target(index)
			var near := dragging and target.grow(20.0).has_point(_drag_pos)
			draw_dashed_line(Vector2(cx + 112.0, 288.0), Vector2(cx + 4.0, 300.0),
				Color(0.92, 0.32, 0.24, 0.30 + 0.14 * pulse), 1.8, 5.0)
			draw_rect(target, Color(0.94, 0.52, 0.36, 0.20 + 0.12 * pulse), false, 1.6)
			draw_circle(Vector2(cx + 22.0, 380.0), 3.0 + 1.5 * pulse,
				Color(0.38, 0.95, 0.56, 0.25 + 0.25 * pulse))
			_text_center(cx, 414.0, "信标未对准", 9, Color(0.90, 0.70, 0.54, 0.65))
			if dragging:
				_draw_prop("beacon", Rect2(_drag_pos - _drag_offset, _prop_rect(index, puzzle).size))
				if near:
					draw_rect(target, Color(0.60, 0.95, 0.62, 0.18), false, 2.0)
			else:
				_draw_prop("beacon", _prop_rect(index, puzzle))
				_draw_tip(_prop_rect(index, puzzle).get_center() + Vector2(0.0, -18.0), "拖")
		"cable":
			var net_port := _port_rect(index, 2)
			draw_rect(net_port.grow(2.0), Color(0.96, 0.80, 0.48, 0.50 + 0.35 * pulse), false, 1.4)
			_draw_pulse_corner(net_port.grow(6.0), Color(0.96, 0.82, 0.50, 0.55 + 0.3 * pulse))
			draw_dashed_line(Vector2(cx + 4.0, 448.0), net_port.get_center(),
				Color(0.86, 0.74, 0.52, 0.30 + 0.10 * pulse), 1.4, 5.0)
			for slot in 3:
				if dragging and _port_at(index, _drag_pos) == slot:
					draw_rect(_port_rect(index, slot).grow(3.0),
						Color(0.60, 0.95, 0.62, 0.80), false, 1.6)
			_text_center(cx, 462.0, "找网口", 9, Color(0.88, 0.78, 0.58, 0.55))
			if dragging:
				_draw_prop("cable", Rect2(_drag_pos - _drag_offset, _prop_rect(index, puzzle).size))
			else:
				_draw_prop("cable", _prop_rect(index, puzzle))
				_draw_tip(_prop_rect(index, puzzle).get_center() + Vector2(0.0, -18.0), "拖")
		"cooling":
			for slot in 3:
				if _heat_done[slot]:
					continue
				var heat := _heat_rect(index, slot)
				var center := heat.get_center()
				draw_circle(center, 19.0 + 3.0 * pulse, Color(0.95, 0.42, 0.18, 0.09 + 0.05 * pulse))
				draw_circle(center, 14.0, Color(0.90, 0.36, 0.16, 0.30))
				for k in 3:
					var y := center.y - 7.0 + float(k) * 6.0
					draw_line(Vector2(center.x - 9.0, y), Vector2(center.x - 5.0, y - 3.0),
						Color(1.0, 0.66, 0.32, 0.75), 1.4)
					draw_line(Vector2(center.x - 5.0, y - 3.0), Vector2(center.x, y + 2.0),
						Color(1.0, 0.66, 0.32, 0.75), 1.4)
					draw_line(Vector2(center.x, y + 2.0), Vector2(center.x + 5.0, y - 3.0),
						Color(1.0, 0.66, 0.32, 0.75), 1.4)
					draw_line(Vector2(center.x + 5.0, y - 3.0), Vector2(center.x + 9.0, y),
						Color(1.0, 0.66, 0.32, 0.75), 1.4)
			if _cool_stage < 3:
				_text_center(cx, 292.0, "点掉三处热噪", 9, Color(0.94, 0.72, 0.50, 0.70))
			else:
				draw_rect(_chip_rect(index).grow(3.0),
					Color(0.60, 0.94, 0.96, 0.30 + 0.25 * pulse), false, 2.0)
				_draw_tip(Vector2(cx, 300.0), "点芯片采样")


func _draw_dashed_rect(rect: Rect2, color: Color) -> void:
	draw_dashed_line(rect.position, Vector2(rect.end.x, rect.position.y), color, 1.2, 5.0)
	draw_dashed_line(Vector2(rect.end.x, rect.position.y), rect.end, color, 1.2, 5.0)
	draw_dashed_line(rect.end, Vector2(rect.position.x, rect.end.y), color, 1.2, 5.0)
	draw_dashed_line(Vector2(rect.position.x, rect.end.y), rect.position, color, 1.2, 5.0)


func _draw_pulse_corner(rect: Rect2, color: Color) -> void:
	var length := 7.0
	for corner in [
		[rect.position, Vector2(1.0, 0.0), Vector2(0.0, 1.0)],
		[Vector2(rect.end.x, rect.position.y), Vector2(-1.0, 0.0), Vector2(0.0, 1.0)],
		[rect.end, Vector2(-1.0, 0.0), Vector2(0.0, -1.0)],
		[Vector2(rect.position.x, rect.end.y), Vector2(1.0, 0.0), Vector2(0.0, -1.0)],
	]:
		var p: Vector2 = corner[0]
		draw_line(p, p + corner[1] * length, color, 1.8)
		draw_line(p, p + corner[2] * length, color, 1.8)


func _draw_prop(puzzle: String, rect: Rect2) -> void:
	var c := rect.get_center()
	match puzzle:
		"chalk":
			draw_rect(Rect2(c - Vector2(18.0, 4.5), Vector2(36.0, 9.0)), Color("e8dfc8"))
			draw_rect(Rect2(c - Vector2(18.0, 4.5), Vector2(36.0, 3.0)), Color(1.0, 0.98, 0.90, 0.65))
			draw_rect(Rect2(c - Vector2(18.0, 4.5), Vector2(36.0, 9.0)),
				Color(0.55, 0.50, 0.40, 0.65), false, 1.0)
			draw_circle(c + Vector2(20.0, 0.0), 2.0, Color(0.94, 0.90, 0.80, 0.8))
		"mirror":
			draw_rect(Rect2(c.x - 16.0, c.y + 8.0, 32.0, 4.0), Color("4a3826"))
			for dx in [-11.0, 11.0]:
				draw_line(Vector2(c.x + dx, c.y + 12.0), Vector2(c.x + dx, c.y + 17.0),
					Color("6d5638"), 2.0)
				draw_circle(Vector2(c.x + dx, c.y + 18.0), 2.2, Color("8a7048"))
			var plate := PackedVector2Array([
				c + Vector2(-5.0, -14.0), c + Vector2(15.0, -10.0),
				c + Vector2(11.0, 9.0), c + Vector2(-9.0, 5.0),
			])
			draw_colored_polygon(plate, Color("b9d2d4"))
			draw_polyline(PackedVector2Array([
				plate[0], plate[1], plate[2], plate[3], plate[0],
			]), Color("e8f4f2"), 1.2, true)
			draw_line(c + Vector2(-2.0, -11.0), c + Vector2(8.0, -7.0),
				Color(1.0, 1.0, 1.0, 0.65), 1.4)
		"beacon":
			draw_rect(Rect2(c.x - 12.0, c.y + 8.0, 24.0, 5.0), Color("4a3a28"))
			draw_rect(Rect2(c.x - 8.0, c.y - 8.0, 16.0, 16.0), Color("7a2a20"))
			draw_circle(c, 10.0, Color(0.96, 0.32, 0.22, 0.18))
			draw_circle(c + Vector2(0.0, -2.0), 5.0, Color(0.94, 0.30, 0.22, 0.95))
			draw_circle(c + Vector2(-1.5, -3.5), 2.2, Color(1.0, 0.62, 0.48, 0.85))
			draw_line(c + Vector2(0.0, -10.0), c + Vector2(0.0, -15.0),
				Color("a88a54"), 1.6)
		"cable":
			var body := Rect2(c.x - 12.0, c.y - 8.0, 24.0, 16.0)
			draw_rect(body, Color("4b514f"))
			draw_rect(body, Color(0.68, 0.72, 0.68, 0.45), false, 1.0)
			draw_rect(Rect2(body.position.x + 3.0, body.position.y + 3.0, 18.0, 4.0),
				Color(0.82, 0.78, 0.60, 0.65))
			draw_line(Vector2(body.end.x - 4.0, body.position.y + 8.0),
				Vector2(body.end.x + 6.0, body.position.y + 14.0), Color(0.66, 0.76, 0.60, 0.9), 1.8)
			draw_line(Vector2(body.end.x + 6.0, body.position.y + 14.0),
				Vector2(body.end.x + 20.0, body.position.y + 12.0), Color(0.66, 0.76, 0.60, 0.9), 1.8)
			draw_rect(Rect2(body.position.x - 3.0, body.position.y + 5.0, 4.0, 6.0),
				Color("d0b878"))


# ------------------------------------------------------------ 展品

func _draw_artifact(kind: String, cx: float, index: int) -> void:
	match kind:
		"letter":
			_draw_letter_artifact(cx)
		"crate":
			_draw_crate(cx)
		"chalkboard":
			_draw_chalkboard(cx, index)
		"ring":
			_draw_ring(cx, index)
		"torch":
			_draw_torch(cx)
		"satellite":
			_draw_satellite(cx, index)
		"laptop":
			_draw_laptop(cx, index)
		"chip":
			_draw_chip(cx, index)
		"poster":
			_draw_poster(cx)


func _draw_letter_artifact(cx: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_elapsed * 2.0)
	draw_circle(Vector2(cx, 340.0), 120.0, Color(1.0, 0.82, 0.50, 0.05 + 0.03 * pulse))
	# 信封
	var env := Rect2(cx - 82.0, 390.0, 164.0, 82.0)
	draw_rect(Rect2(env.position + Vector2(3.0, 4.0), env.size), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(env, Color("d8c7a5"))
	draw_line(env.position, env.position + Vector2(82.0, 40.0), Color(0.52, 0.43, 0.30, 0.55), 1.2)
	draw_line(Vector2(env.end.x, env.position.y), env.position + Vector2(82.0, 40.0),
		Color(0.52, 0.43, 0.30, 0.55), 1.2)
	draw_circle(Vector2(cx, 430.0), 10.0, Color(0.52, 0.12, 0.09))
	draw_circle(Vector2(cx - 2.0, 428.0), 6.5, Color(0.72, 0.20, 0.13))
	# 信纸
	var paper := PackedVector2Array([
		Vector2(cx - 60.0, 322.0), Vector2(cx + 58.0, 314.0),
		Vector2(cx + 66.0, 404.0), Vector2(cx - 52.0, 412.0),
	])
	draw_colored_polygon(paper, Color("e9ddc3"))
	draw_polyline(PackedVector2Array([
		Vector2(cx - 60.0, 322.0), Vector2(cx + 58.0, 314.0),
		Vector2(cx + 66.0, 404.0), Vector2(cx - 52.0, 412.0), Vector2(cx - 60.0, 322.0),
	]), Color(0.45, 0.36, 0.23, 0.45), 1.0, true)
	for i in 5:
		var y := 342.0 + float(i) * 11.0
		draw_line(Vector2(cx - 46.0, y), Vector2(cx + 46.0, y - 2.0),
			Color(0.33, 0.26, 0.17, 0.32), 1.0)
	draw_circle(Vector2(cx + 36.0, 392.0), 11.0, Color(0.50, 0.10, 0.08))
	draw_circle(Vector2(cx + 34.0, 390.0), 7.0, Color(0.72, 0.19, 0.13))
	_text_center(cx, 478.0, "一九五九 · 郭沫若来信", 9, Color(0.94, 0.82, 0.60, 0.92))


func _draw_crate(cx: float) -> void:
	var box := Rect2(cx - 80.0, 348.0, 160.0, 132.0)
	draw_rect(Rect2(box.position + Vector2(4.0, 5.0), box.size), Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(box, Color("6b4a2c"))
	for i in 4:
		var y := box.position.y + 8.0 + float(i) * 31.0
		draw_line(Vector2(box.position.x + 4.0, y), Vector2(box.end.x - 4.0, y),
			Color(0.36, 0.24, 0.14, 0.55), 1.4)
	draw_rect(box, Color("3a2817"), false, 3.0)
	draw_line(Vector2(cx - 12.0, box.position.y), Vector2(cx - 12.0, box.end.y),
		Color("8d7245"), 5.0)
	draw_line(Vector2(cx + 22.0, box.position.y), Vector2(cx + 22.0, box.end.y),
		Color("8d7245"), 5.0)
	draw_line(Vector2(box.position.x, 400.0), Vector2(box.end.x, 400.0), Color("8d7245"), 5.0)
	var label := Rect2(cx - 48.0, 360.0, 96.0, 25.0)
	draw_rect(label, Color("d8c7a5"))
	_text_center(cx, 377.0, "北京 → 合肥", 8, Color(0.27, 0.20, 0.13))
	# 两块自己烧的红砖
	_draw_brick(cx - 130.0, 466.0)
	_draw_brick(cx + 92.0, 472.0)
	draw_line(Vector2(cx - 118.0, 454.0), Vector2(cx + 98.0, 460.0), Color(0.62, 0.48, 0.29, 0.55), 2.0)


func _draw_brick(x: float, y: float) -> void:
	var rect := Rect2(x, y, 34.0, 17.0)
	draw_rect(rect, Color("8b3b2b"))
	draw_rect(rect, Color("6d2b20"), false, 1.0)
	draw_line(Vector2(x, y + 8.0), Vector2(x + 34.0, y + 8.0), Color(0.55, 0.26, 0.19, 0.7), 1.0)
	draw_line(Vector2(x + 16.0, y), Vector2(x + 16.0, y + 8.0), Color(0.55, 0.26, 0.19, 0.7), 1.0)


func _draw_chalkboard(cx: float, index: int) -> void:
	var board := Rect2(cx - 106.0, 232.0, 212.0, 160.0)
	draw_rect(Rect2(board.position + Vector2(5.0, 6.0), board.size), Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(board, Color("4a3521"))
	draw_rect(Rect2(board.position + Vector2(7.0, 7.0), board.size - Vector2(14.0, 20.0)),
		Color("2f4234"))
	for i in 3:
		var y := 268.0 + float(i) * 32.0
		draw_line(Vector2(board.position.x + 18.0, y), Vector2(board.end.x - 18.0, y),
			Color(0.82, 0.85, 0.75, 0.04), 1.0)
	_text_center(cx, 298.0, "少年班 · 第一课", 18, Color(0.88, 0.87, 0.77, 0.92), true)
	if _solved.has(index):
		_text_center(cx, 331.0, "1978.3.8", 12, Color(0.92, 0.94, 0.84, 0.95))
		draw_line(Vector2(cx - 78.0, 310.0), Vector2(cx + 80.0, 310.0),
			Color(0.90, 0.90, 0.78, 0.55), 1.2)
	else:
		for i in 4:
			var x := cx - 60.0 + float(i) * 30.0
			draw_line(Vector2(x, 322.0), Vector2(x + 20.0, 322.0),
				Color(0.72, 0.76, 0.68, 0.07), 2.0)
	# 粉笔槽与粉笔头
	draw_rect(Rect2(board.position.x + 4.0, board.end.y - 14.0, board.size.x - 8.0, 9.0),
		Color("5c4429"))
	if _solved.has(index):
		draw_rect(Rect2(cx - 26.0, board.end.y - 13.0, 22.0, 6.0), Color("e4ddc8"))
		draw_rect(Rect2(cx + 4.0, board.end.y - 13.0, 15.0, 6.0), Color("d8d0ba"))
		draw_circle(Vector2(cx + 30.0, board.end.y - 9.0), 4.0, Color(0.85, 0.82, 0.70, 0.7))
	else:
		for i in 3:
			draw_circle(Vector2(cx - 26.0 + float(i) * 18.0, board.end.y - 10.0), 1.6,
				Color(0.86, 0.84, 0.76, 0.16))


func _draw_ring(cx: float, index: int) -> void:
	var center := Vector2(cx, 340.0)
	draw_circle(center, 96.0, Color(0.45, 0.55, 0.58, 0.04))
	draw_arc(center, 90.0, 0.0, TAU, 72, Color(0.60, 0.65, 0.63, 0.75), 5.0, true)
	draw_arc(center, 66.0, 0.0, TAU, 64, Color(0.70, 0.74, 0.70, 0.35), 1.5, true)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var p := center + Vector2(cos(angle), sin(angle)) * 90.0
		var box := Rect2(p - Vector2(10.0, 7.0), Vector2(20.0, 14.0))
		draw_rect(box, Color("6d7272"))
		draw_rect(box, Color("9a8a62"), false, 1.0)
		draw_line(p, center + Vector2(cos(angle), sin(angle)) * 66.0,
			Color(0.72, 0.74, 0.68, 0.28), 1.0)
	draw_line(Vector2(cx - 168.0, 366.0), Vector2(cx - 96.0, 366.0),
		Color(0.80, 0.68, 0.45, 0.75), 4.0)
	draw_rect(Rect2(cx - 172.0, 354.0, 28.0, 24.0), Color("4a4f4d"))
	if _solved.has(index):
		var mirror := PackedVector2Array([
			Vector2(cx - 26.0, 382.0), Vector2(cx - 18.0, 348.0),
			Vector2(cx - 4.0, 350.0), Vector2(cx - 12.0, 384.0),
		])
		draw_colored_polygon(mirror, Color("cfe0e0"))
		draw_polyline(PackedVector2Array([
			mirror[0], mirror[1], mirror[2], mirror[3], mirror[0],
		]), Color(1.0, 1.0, 1.0, 0.75), 1.2, true)
		draw_line(Vector2(cx - 20.0, 366.0), Vector2(cx + 82.0, 282.0),
			Color(0.96, 0.80, 0.50, 0.85), 4.0)
		draw_circle(Vector2(cx + 82.0, 282.0), 4.0, Color(1.0, 0.90, 0.62, 0.75))
		draw_line(Vector2(cx - 168.0, 366.0), Vector2(cx - 20.0, 366.0),
			Color(0.96, 0.80, 0.50, 0.85), 4.0)
	draw_circle(center, 5.0, Color(0.85, 0.82, 0.65, 0.8))
	_text_center(cx, 466.0, "800 MeV · 合肥光源", 9, Color(0.80, 0.72, 0.56, 0.86))


func _draw_torch(cx: float) -> void:
	# 展座
	draw_rect(Rect2(cx - 54.0, 452.0, 108.0, 26.0), Color("3a2b1b"))
	draw_rect(Rect2(cx - 54.0, 452.0, 108.0, 4.0), Color("8d7245"))
	# 银色纸卷握柄
	var grip := PackedVector2Array([
		Vector2(cx - 12.0, 452.0), Vector2(cx - 14.0, 376.0),
		Vector2(cx + 14.0, 376.0), Vector2(cx + 12.0, 452.0),
	])
	draw_colored_polygon(grip, Color("c9c4b6"))
	draw_line(Vector2(cx - 12.0, 452.0), Vector2(cx - 14.0, 376.0),
		Color(0.97, 0.95, 0.88, 0.85), 1.6)
	draw_line(Vector2(cx + 14.0, 376.0), Vector2(cx + 12.0, 452.0),
		Color(0.58, 0.54, 0.46, 0.70), 1.6)
	for i in 3:
		var y := 398.0 + float(i) * 16.0
		draw_line(Vector2(cx - 11.5, y), Vector2(cx + 11.5, y), Color(0.68, 0.28, 0.20, 0.28), 1.0)
	# 祥云纸卷
	var crown := PackedVector2Array([
		Vector2(cx - 15.0, 380.0), Vector2(cx - 22.0, 334.0),
		Vector2(cx - 14.0, 311.0), Vector2(cx - 5.0, 304.0),
		Vector2(cx + 2.0, 316.0), Vector2(cx + 10.0, 305.0),
		Vector2(cx + 21.0, 330.0), Vector2(cx + 15.0, 380.0),
	])
	draw_colored_polygon(crown, Color("9d2419"))
	draw_polyline(PackedVector2Array([
		crown[0], crown[1], crown[2], crown[3], crown[4],
		crown[5], crown[6], crown[7], crown[0],
	]), Color(0.90, 0.75, 0.48, 0.75), 1.4, true)
	draw_line(Vector2(cx - 15.0, 378.0), Vector2(cx + 15.0, 378.0),
		Color(0.92, 0.78, 0.50, 0.85), 2.0)
	# 云纹
	draw_arc(Vector2(cx - 7.0, 346.0), 8.0, PI * 0.25, PI * 1.35, 14,
		Color(0.96, 0.88, 0.70, 0.50), 1.3, true)
	draw_arc(Vector2(cx + 7.0, 358.0), 6.0, PI * 1.15, PI * 2.25, 12,
		Color(0.96, 0.88, 0.70, 0.42), 1.2, true)
	draw_arc(Vector2(cx, 328.0), 9.0, PI * 1.05, PI * 1.95, 12,
		Color(0.96, 0.88, 0.70, 0.35), 1.2, true)
	# 顶端开槽
	draw_line(Vector2(cx - 7.0, 309.0), Vector2(cx + 7.0, 309.0),
		Color(0.96, 0.88, 0.68, 0.65), 1.2)
	_text_center(cx, 474.0, "祥云 · 2008", 9, Color(0.94, 0.82, 0.60, 0.9))


func _draw_satellite(cx: float, index: int) -> void:
	var center := Vector2(cx, 344.0)
	draw_arc(center, 142.0, PI * 1.12, PI * 1.88, 40, Color(0.62, 0.70, 0.74, 0.22), 1.4, true)
	for i in 9:
		var angle := PI * (1.15 + 0.78 * float(i) / 8.0)
		var p := center + Vector2(cos(angle), sin(angle)) * 142.0
		draw_circle(p, 1.1, Color(0.85, 0.86, 0.78, 0.45))
	# 太阳翼
	for side in [-1.0, 1.0]:
		var panel := Rect2(cx + (44.0 if side > 0.0 else -158.0), 322.0, 114.0, 48.0)
		draw_rect(panel, Color("2b4a63"))
		draw_rect(panel, Color("8b7b52"), false, 1.6)
		for k in 3:
			var x := panel.position.x + panel.size.x * float(k + 1) / 4.0
			draw_line(Vector2(x, panel.position.y), Vector2(x, panel.end.y),
				Color(0.55, 0.70, 0.80, 0.35), 1.0)
		draw_line(Vector2(panel.position.x, panel.position.y + 16.0),
			Vector2(panel.end.x, panel.position.y + 16.0), Color(0.55, 0.70, 0.80, 0.35), 1.0)
		draw_line(Vector2(panel.position.x, panel.position.y + 32.0),
			Vector2(panel.end.x, panel.position.y + 32.0), Color(0.55, 0.70, 0.80, 0.35), 1.0)
	# 星体
	draw_rect(Rect2(cx - 34.0, 302.0, 68.0, 92.0), Color("b08a4b"))
	draw_rect(Rect2(cx - 34.0, 302.0, 68.0, 92.0), Color("6f5529"), false, 1.4)
	draw_rect(Rect2(cx - 22.0, 320.0, 44.0, 12.0), Color("d8bd7e"))
	draw_rect(Rect2(cx - 9.0, 274.0, 18.0, 10.0), Color("7a6440"))
	draw_line(Vector2(cx, 274.0), Vector2(cx, 258.0), Color("8a744c"), 2.0)
	if _solved.has(index):
		draw_circle(Vector2(cx, 282.0), 6.0, Color(0.92, 0.28, 0.20, 0.95))
		draw_circle(Vector2(cx - 1.5, 280.0), 2.4, Color(1.0, 0.62, 0.46, 0.85))
		draw_line(Vector2(cx + 34.0, 372.0), Vector2(cx + 96.0, 420.0),
			Color(0.38, 0.92, 0.54, 0.65), 1.8)
		draw_circle(Vector2(cx + 96.0, 420.0), 3.0, Color(0.42, 0.96, 0.58, 0.9))
		draw_circle(Vector2(cx + 22.0, 380.0), 3.0, Color(0.35, 0.95, 0.55, 0.95))
	else:
		draw_circle(Vector2(cx + 22.0, 380.0), 3.0, Color(0.35, 0.95, 0.55, 0.25))
	_text_center(cx, 470.0, "墨子号 · 2016", 9, Color(0.84, 0.74, 0.56, 0.88))


func _draw_laptop(cx: float, index: int) -> void:
	var live := _solved.has(index)
	# 课桌
	draw_rect(Rect2(cx - 116.0, 438.0, 232.0, 11.0), Color("5a422a"))
	draw_rect(Rect2(cx - 116.0, 438.0, 232.0, 3.0), Color("8b6b43"))
	for dx in [-100.0, 100.0]:
		draw_line(Vector2(cx + dx, 449.0), Vector2(cx + dx, 488.0), Color("3b2b1c"), 5.0)
	# 屏幕
	var screen := Rect2(cx - 72.0, 318.0, 144.0, 96.0)
	draw_rect(Rect2(screen.position + Vector2(4.0, 5.0), screen.size), Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(screen, Color("2c3030"))
	draw_rect(Rect2(screen.position + Vector2(6.0, 6.0), screen.size - Vector2(12.0, 12.0)),
		Color("1d3438"))
	for row in 3:
		for col in 3:
			var tile := Rect2(screen.position.x + 14.0 + float(col) * 40.0,
				screen.position.y + 14.0 + float(row) * 24.0, 34.0, 18.0)
			draw_rect(tile, Color(0.24, 0.46, 0.44, 0.58 if live else 0.26))
			draw_line(Vector2(tile.position.x + 4.0, tile.position.y + 6.0),
				Vector2(tile.position.x + 24.0, tile.position.y + 6.0),
				Color(0.55, 0.76, 0.70, 0.38 if live else 0.16), 1.0)
	draw_circle(Vector2(screen.position.x + 12.0, screen.position.y + 5.0),
		2.0, Color(0.42, 0.88, 0.62, 0.95 if live else 0.35))
	# 键盘
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 74.0, 414.0), Vector2(cx + 74.0, 414.0),
		Vector2(cx + 88.0, 432.0), Vector2(cx - 88.0, 432.0),
	]), Color("3c3e3b"))
	draw_line(Vector2(cx - 64.0, 426.0), Vector2(cx + 62.0, 426.0),
		Color(0.70, 0.72, 0.66, 0.20), 1.0)
	# 扩展坞与三口
	var dock := Rect2(cx + 80.0, 394.0, 42.0, 48.0)
	draw_rect(Rect2(dock.position + Vector2(3.0, 4.0), dock.size), Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(dock, Color("3a403f"))
	draw_rect(dock, Color(0.62, 0.66, 0.62, 0.35), false, 1.0)
	for slot in 3:
		var port := _port_rect(index, slot)
		var net := slot == 2
		draw_rect(port, Color(0.73, 0.67, 0.52, 0.95) if net else Color(0.38, 0.40, 0.38))
		_text_center(dock.end.x - 3.0, port.position.y + 9.0,
			"网" if net else ("U" if slot == 1 else "电"), 7,
			Color(0.94, 0.86, 0.68) if net else Color(0.66, 0.68, 0.64, 0.75))
	if live:
		var cable := PackedVector2Array([
			Vector2(cx - 15.0, 448.0), Vector2(cx + 12.0, 462.0),
			Vector2(cx + 56.0, 458.0), Vector2(cx + 86.0, 442.0),
			Vector2(cx + 102.0, 438.0),
		])
		draw_polyline(cable, Color(0.34, 0.42, 0.30), 4.0, true)
		draw_polyline(cable, Color(0.56, 0.72, 0.46, 0.85), 2.0, true)
		draw_circle(Vector2(cx + 116.0, 400.0), 2.4, Color(0.42, 0.96, 0.58, 0.95))
	_text_center(cx, 468.0, "线上开学 · 2020", 9, Color(0.80, 0.72, 0.56, 0.86))


func _draw_chip(cx: float, index: int) -> void:
	var cold := _solved.has(index)
	if cold:
		draw_circle(Vector2(cx, 376.0), 104.0, Color(0.55, 0.80, 0.95, 0.07))
		draw_circle(Vector2(cx, 372.0), 74.0, Color(0.60, 0.84, 0.98, 0.08))
	else:
		draw_circle(Vector2(cx, 376.0), 96.0, Color(0.95, 0.52, 0.28, 0.07))
	for i in 3:
		var width := 164.0 - float(i) * 32.0
		var y := 434.0 - float(i) * 22.0
		draw_rect(Rect2(cx - width * 0.5, y, width, 12.0), Color("b08a4b"))
		draw_rect(Rect2(cx - width * 0.5, y, width, 12.0), Color("7a5c2a"), false, 1.0)
		draw_line(Vector2(cx - width * 0.5, y + 3.0), Vector2(cx + width * 0.5, y + 3.0),
			Color(0.96, 0.82, 0.52, 0.35), 1.0)
	for side in [-1.0, 1.0]:
		draw_line(Vector2(cx + side * 64.0, 386.0), Vector2(cx + side * 64.0, 452.0),
			Color(0.68, 0.57, 0.36, 0.7), 3.0)
	# 芯片
	draw_rect(Rect2(cx - 26.0, 318.0, 52.0, 52.0), Color("8d9196"))
	draw_rect(Rect2(cx - 26.0, 318.0, 52.0, 52.0), Color("c7cbd0"), false, 1.0)
	draw_rect(Rect2(cx - 15.0, 329.0, 30.0, 30.0), Color("46545c"))
	for i in 5:
		var offset := -20.0 + float(i) * 10.0
		draw_line(Vector2(cx + offset, 310.0), Vector2(cx + offset, 318.0),
			Color(0.82, 0.74, 0.50, 0.8), 1.0)
		draw_line(Vector2(cx + offset, 370.0), Vector2(cx + offset, 378.0),
			Color(0.82, 0.74, 0.50, 0.8), 1.0)
	for side in [-1.0, 1.0]:
		draw_line(Vector2(cx + side * 26.0, 336.0), Vector2(cx + side * 44.0, 336.0),
			Color(0.82, 0.74, 0.50, 0.8), 1.0)
		draw_line(Vector2(cx + side * 26.0, 352.0), Vector2(cx + side * 44.0, 352.0),
			Color(0.82, 0.74, 0.50, 0.8), 1.0)
	_text_center(cx, 468.0, "10 mK · 祖冲之三号" if cold else "300 mK · 待降温", 9,
		Color(0.82, 0.74, 0.58, 0.88) if cold else Color(0.94, 0.62, 0.40, 0.85))


func _draw_poster(cx: float) -> void:
	var frame := Rect2(cx - 108.0, 214.0, 216.0, 282.0)
	draw_rect(Rect2(frame.position + Vector2(5.0, 7.0), frame.size), Color(0.0, 0.0, 0.0, 0.3))
	draw_rect(frame, Color("3d2c1b"))
	draw_rect(Rect2(frame.position + Vector2(7.0, 7.0), frame.size - Vector2(14.0, 14.0)),
		Color("e2d5b8"))
	# 空白信纸
	var paper := Rect2(cx - 66.0, 246.0, 132.0, 174.0)
	draw_rect(paper, Color("efe5cc"))
	draw_rect(paper, Color(0.46, 0.37, 0.24, 0.35), false, 1.0)
	for i in 7:
		var y := 274.0 + float(i) * 15.0
		draw_line(Vector2(paper.position.x + 12.0, y), Vector2(paper.end.x - 12.0, y),
			Color(0.48, 0.40, 0.28, 0.18), 1.0)
	draw_circle(Vector2(cx + 38.0, 394.0), 13.0, Color(0.48, 0.10, 0.08))
	draw_circle(Vector2(cx + 36.0, 392.0), 8.0, Color(0.72, 0.19, 0.13))
	_text_center(cx, 442.0, "待写 · 二〇二六", 9, Color(0.55, 0.44, 0.30, 0.85))
	# 走廊时间线
	draw_line(Vector2(cx - 86.0, 466.0), Vector2(cx + 86.0, 466.0),
		Color(0.44, 0.35, 0.22, 0.45), 1.2)
	for i in 9:
		var x := cx - 86.0 + float(i) * 21.5
		draw_circle(Vector2(x, 466.0), 2.2, Color(0.56, 0.42, 0.24, 0.7))
	_text(Vector2(cx - 88.0, 484.0), "1958", 8, Color(0.54, 0.44, 0.31, 0.75))
	_text(Vector2(cx + 54.0, 484.0), "2026", 8, Color(0.54, 0.44, 0.31, 0.75))


# ------------------------------------------------------------ 屏幕层

func _draw_air() -> void:
	for i in 40:
		var x := fmod(float(i) * 137.0 + _elapsed * 4.0 * (1.0 + float(i % 3)), SIZE.x)
		var y := 110.0 + fmod(float(i) * 97.0 + sin(_elapsed * 0.4 + float(i)) * 14.0, 560.0)
		var alpha := 0.04 + 0.04 * sin(_elapsed * 0.8 + float(i) * 1.7)
		if alpha > 0.0:
			draw_circle(Vector2(x, y), 1.2, Color(1.0, 0.88, 0.64, alpha))


func _draw_vignette() -> void:
	for i in 5:
		var alpha := 0.10 - float(i) * 0.018
		draw_rect(Rect2(float(i) * 62.0, 72.0, 62.0, 648.0), Color(0.0, 0.0, 0.0, alpha))
		draw_rect(Rect2(SIZE.x - float(i + 1) * 62.0, 72.0, 62.0, 648.0),
			Color(0.0, 0.0, 0.0, alpha))
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 26.0), Color(0.0, 0.0, 0.0, 0.16))
	draw_rect(Rect2(0.0, 666.0, SIZE.x, 54.0), Color(0.0, 0.0, 0.0, 0.18))


func _draw_footer() -> void:
	var y := 678.0
	draw_rect(Rect2(0.0, y, SIZE.x, 42.0), Color(0.045, 0.038, 0.030, 0.92))
	draw_line(Vector2(0.0, y), Vector2(SIZE.x, y), Color(0.55, 0.44, 0.30, 0.40), 1.0)
	var current := _current_bay_index()
	var count := BAYS.size()
	for i in count:
		var x := lerpf(66.0, SIZE.x - 66.0, float(i) / float(count - 1))
		var active := i == current
		draw_line(Vector2(x, y + 7.0), Vector2(x, y + 16.0),
			Color(0.80, 0.66, 0.46, 0.92 if active else 0.30), 2.0 if active else 1.0)
		if active:
			draw_circle(Vector2(x, y + 21.0), 2.4, Color(0.97, 0.82, 0.55))
		_text_center(x, y + 31.0, "%d" % int(BAYS[i]["year_num"]), 8,
			Color(0.84, 0.72, 0.53, 0.95 if active else 0.42))


func _draw_walk_hint() -> void:
	var alpha := 0.0
	if not _has_walked:
		alpha = clampf((8.0 - _elapsed) / 2.0, 0.0, 1.0) * 0.85
	if _scroll <= 46.0:
		var pulse := 0.5 + 0.5 * sin(_elapsed * 3.0)
		draw_rect(Rect2(440.0, 630.0, 400.0, 40.0), Color(0.075, 0.060, 0.042, 0.94))
		draw_rect(Rect2(440.0, 630.0, 400.0, 40.0),
			Color(0.74, 0.59, 0.38, 0.55 + 0.25 * pulse), false, 1.2)
		_text_center(640.0, 656.0, "点开 · 一九五九年的一封信", 13, Color(0.96, 0.86, 0.68))
		return
	if alpha > 0.0:
		_text_center(640.0, 654.0, "拖动 · 按 ← · 滚轮 · 往回走", 13,
			Color(0.90, 0.80, 0.62, alpha))


func _draw_letter_overlay() -> void:
	if _phase != Phase.LETTER and _phase != Phase.SEAL:
		return
	var open_alpha := clampf(_letter_time / 0.35, 0.0, 1.0)
	draw_rect(Rect2(0.0, 72.0, SIZE.x, 648.0), Color(0.015, 0.012, 0.008, 0.64 * open_alpha))
	_draw_page(LEFT_PAGE, open_alpha)
	_draw_page(RIGHT_PAGE, open_alpha)
	_draw_archive_page(open_alpha)
	_draw_reply_page(open_alpha)


func _draw_page(page: Rect2, alpha: float) -> void:
	draw_rect(Rect2(page.position + Vector2(10.0, 14.0), page.size),
		Color(0.0, 0.0, 0.0, 0.45 * alpha))
	draw_rect(Rect2(page.position - Vector2(2.0, 2.0), page.size + Vector2(4.0, 4.0)),
		Color(0.62, 0.50, 0.34, 0.36 * alpha))
	draw_rect(page, Color(0.89, 0.82, 0.67, alpha))
	draw_rect(Rect2(page.position + Vector2(7.0, 7.0), page.size - Vector2(14.0, 14.0)),
		Color(0.97, 0.91, 0.78, alpha), false, 1.0)
	for i in 26:
		var x := page.position.x + fmod(float(i) * 97.0, page.size.x)
		var y := page.position.y + fmod(float(i) * 53.0, page.size.y)
		draw_circle(Vector2(x, y), 0.7, Color(0.45, 0.36, 0.24, 0.05 * alpha))
	# 书脊阴影
	draw_rect(Rect2(page.position.x, page.position.y, 10.0, page.size.y),
		Color(0.32, 0.24, 0.15, 0.10 * alpha))


func _draw_archive_page(alpha: float) -> void:
	var p := LEFT_PAGE
	var faint := Color(0.46, 0.37, 0.25, 0.78 * alpha)
	var ink := Color(0.25, 0.18, 0.11, alpha)
	_text(Vector2(p.position.x + 36.0, p.position.y + 40.0), "馆藏 · 一九五九", 9, faint)
	var stamp := Rect2(p.end.x - 118.0, p.position.y + 22.0, 82.0, 26.0)
	draw_rect(stamp, Color(0.56, 0.14, 0.10, 0.62 * alpha), false, 1.2)
	_text_center(stamp.get_center().x, p.position.y + 39.0, "馆藏档案", 10,
		Color(0.58, 0.15, 0.11, 0.82 * alpha))
	_text(Vector2(p.position.x + 36.0, p.position.y + 80.0), "郭沫若校长致郁文同志", 18, ink, true)
	draw_line(Vector2(p.position.x + 36.0, p.position.y + 94.0),
		Vector2(p.end.x - 36.0, p.position.y + 94.0), Color(0.44, 0.34, 0.21, 0.42 * alpha), 1.0)
	_draw_paragraphs(Museum.ARCHIVE_LETTER, p.position.x + 36.0, p.position.y + 128.0,
		p.size.x - 72.0, 21.0, 12, ink)
	draw_line(Vector2(p.position.x + 36.0, p.end.y - 54.0),
		Vector2(p.end.x - 36.0, p.end.y - 54.0), Color(0.48, 0.18, 0.14, 0.28 * alpha), 1.0)
	_text(Vector2(p.position.x + 36.0, p.end.y - 30.0),
		"原件藏中国科学技术大学档案文博院", 9, Color(0.47, 0.38, 0.26, 0.74 * alpha))
	_text_center(p.get_center().x, p.end.y - 12.0, "一 / 二", 8, Color(0.50, 0.41, 0.28, 0.55 * alpha))


func _draw_reply_page(alpha: float) -> void:
	var p := RIGHT_PAGE
	var ink := Color(0.25, 0.18, 0.11, alpha)
	var faint := Color(0.46, 0.37, 0.25, 0.78 * alpha)
	_text(Vector2(p.position.x + 36.0, p.position.y + 40.0), "回信 · 二〇二六", 9, faint)
	_text_center(p.get_center().x, p.position.y + 82.0, "回信", 26, ink, true)
	draw_line(Vector2(p.position.x + 36.0, p.position.y + 94.0),
		Vector2(p.end.x - 36.0, p.position.y + 94.0), Color(0.44, 0.34, 0.21, 0.42 * alpha), 1.0)
	var count := mini(_visible_chars, _reply_glyphs.size())
	for i in count:
		var glyph: Dictionary = _reply_glyphs[i]
		var glyph_pos: Vector2 = glyph["pos"]
		_text(glyph_pos, str(glyph["ch"]), REPLY_FONT, ink)
	if not _typing_done and _letter_time > TYPING_START and _visible_chars > 0:
		var last: Dictionary = _reply_glyphs[_visible_chars - 1]
		var cursor_pos: Vector2 = last["pos"]
		var cursor_width: float = last["w"]
		if fmod(_elapsed, 1.0) < 0.55:
			draw_rect(Rect2(cursor_pos + Vector2(cursor_width + 1.0, -10.0), Vector2(2.0, 13.0)),
				Color(0.55, 0.20, 0.12, 0.72 * alpha))
	if _typing_done or _phase == Phase.SEAL:
		_draw_seal(alpha)
		if _phase == Phase.LETTER:
			_text(Vector2(p.position.x + 36.0, p.end.y - 18.0),
				"点红蜡 · 封上回信", 10, Color(0.34, 0.25, 0.16, 0.86 * alpha))
		else:
			_text(Vector2(p.position.x + 36.0, p.end.y - 18.0),
				"回信已封 · 闭馆", 10, Color(0.34, 0.25, 0.16, 0.86 * alpha))
	_text_center(p.get_center().x, p.end.y - 12.0, "二 / 二", 8, Color(0.50, 0.41, 0.28, 0.55 * alpha))


func _draw_seal(alpha: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_elapsed * 3.0)
	var center := SEAL_CENTER
	var radius := 27.0
	if _phase == Phase.SEAL:
		var impact := clampf(_seal_time / 0.32, 0.0, 1.0)
		radius = 27.0 + 5.0 * sin(impact * PI)
		var ring := 30.0 + _seal_time * 40.0
		draw_arc(center, ring, 0.0, TAU, 40,
			Color(0.70, 0.22, 0.14, 0.35 * (1.0 - clampf(_seal_time / SEAL_HOLD, 0.0, 1.0))), 2.0, true)
	else:
		draw_arc(center, radius + 5.0 + pulse * 4.0, 0.0, TAU, 36,
			Color(0.72, 0.22, 0.14, 0.28 * alpha), 2.0, true)
	draw_circle(center + Vector2(1.5, 2.5), radius + 1.0, Color(0.12, 0.03, 0.02, 0.42 * alpha))
	draw_circle(center, radius, Color(0.46, 0.10, 0.08, 0.95 * alpha))
	draw_circle(center, radius - 5.0, Color(0.69, 0.18, 0.12, 0.98 * alpha))
	draw_arc(center, radius - 8.0, 0.0, TAU, 32, Color(0.42, 0.08, 0.06, 0.55 * alpha), 1.2, true)
	_text_center(center.x, center.y + 6.0, "回", 16, Color(0.98, 0.85, 0.64, 0.92 * alpha), true)


func _draw_finale() -> void:
	if _phase != Phase.FINALE:
		return
	var fade := clampf(_finale_time / 0.9, 0.0, 1.0)
	draw_rect(Rect2(0.0, 0.0, SIZE.x, SIZE.y), Color(0.025, 0.020, 0.014, fade))
	var title := clampf((_finale_time - 0.7) / 1.1, 0.0, 1.0)
	if title <= 0.0:
		return
	_text_center(SIZE.x * 0.5, 330.0, "主线终", 62, Color(0.94, 0.85, 0.69, title), true)
	draw_line(Vector2(470.0, 358.0), Vector2(810.0, 358.0),
		Color(0.72, 0.58, 0.38, 0.50 * title), 1.0)
	_text_center(SIZE.x * 0.5, 392.0, "校史主线 · 一九五八 — 二〇二六", 13,
		Color(0.80, 0.68, 0.50, 0.92 * title))
	_text_center(SIZE.x * 0.5, 424.0, "中国科学技术大学", 10,
		Color(0.64, 0.54, 0.40, 0.80 * title))
	var seal_alpha := clampf((_finale_time - 1.8) / 1.0, 0.0, 1.0)
	if seal_alpha > 0.0:
		draw_circle(Vector2(640.0, 468.0), 20.0, Color(0.46, 0.10, 0.08, 0.92 * seal_alpha))
		draw_circle(Vector2(640.0, 468.0), 16.0, Color(0.69, 0.18, 0.12, 0.96 * seal_alpha))
		_text_center(640.0, 474.0, "回", 13, Color(0.98, 0.85, 0.64, 0.9 * seal_alpha), true)


# ============================================================ 文字

func _draw_paragraphs(text: String, x: float, baseline: float, max_width: float,
		line_height: float, font_size: int, color: Color) -> void:
	var y := baseline
	for paragraph in text.split("\n"):
		var lines := _wrap_line(paragraph, font_size, max_width)
		for line in lines:
			_text(Vector2(x, y), line, font_size, color)
			y += line_height
		y += line_height * 0.55


func _wrap_line(text: String, font_size: int, max_width: float) -> PackedStringArray:
	var font: Font = ThemeDB.fallback_font
	var lines := PackedStringArray()
	if font == null:
		lines.append(text)
		return lines
	var line := ""
	for i in text.length():
		var ch := text[i]
		var candidate := line + ch
		if not line.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT,
				-1, font_size).x > max_width:
			lines.append(line)
			line = ch
		else:
			line = candidate
	if not line.is_empty():
		lines.append(line)
	return lines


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
