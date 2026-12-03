extends Control

const ART_LAUNCHER_STAND = preload("res://assets/art/missions/roof-radio/prop_launcher_stand.png")
const ART_BACKGROUND = preload("res://assets/art/missions/roof-radio/bg_beijing_rooftops_1958.webp")
const ART_STONE = preload("res://assets/art/missions/roof-radio/prop_stone.png")
const ART_TOOLBOX = preload("res://assets/art/missions/roof-radio/prop_toolbox.png")
const ART_GENERATOR = preload("res://assets/art/missions/roof-radio/prop_generator.png")
const ART_TRANSMITTER = preload("res://assets/art/missions/roof-radio/prop_transmitter.png")
const ART_HORN = preload("res://assets/art/missions/roof-radio/prop_horn.png")
const ART_STAIRWELL = preload("res://assets/art/missions/roof-radio/prop_stairwell.png")
const ART_AERIAL_MAST = preload("res://assets/art/missions/roof-radio/prop_aerial_mast.png")
const ART_MAST_WEDGE = preload("res://assets/art/missions/roof-radio/prop_mast_wedge.png")

const Room = preload("./roof_radio.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const BOX_LATCH := Room.BOX_LATCH
const MAST_WEDGE := Room.MAST_WEDGE
const GUY_PIN := Room.GUY_PIN
const GEN_LEVER := Room.GEN_LEVER
const TX_KEY := Room.TX_KEY

const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := Room.SHOT_TIMEOUT
const RESULT_DELAY := 0.9
const BROADCAST_DELAY := 1.6
const GRAB_RADIUS := 46.0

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

@onready var _room: Room = $Roof
@onready var _stock: Label = %Stock
@onready var _status: Label = %Status
@onready var _toast: Label = %Toast
@onready var _result: C1958MissionResult = $Result
@onready var _soundscape := Sfx.attach_soundscape(
	self,
	preload("res://assets/audio/bgm/bgm_early_campus.ogg")
)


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
	_show_toast("先开设备箱，接上天线馈线", 2.8)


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
			Sfx.play("impact_stone", 0.55)
		return
	_struck = true
	var target := str(hit.get("target", ""))
	if hit.has("failure"):
		var failure := str(hit.get("failure", "试播中断"))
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
		_show_toast("发电机没转，发射机还没电", 2.4)
		_update_status()
		return
	match target:
		"box":
			Sfx.play("break_wood")
			_show_toast("设备箱开了，馈线接通", 2.4)
		"mast":
			Sfx.play("break_wood")
			_show_toast("天线杆立起来了 · 风大，快拉防风索", 2.8)
		"guy":
			Sfx.play("click")
			_show_toast("防风索吃上劲了", 2.2)
		"gen":
			Sfx.play("break_stone")
			_show_toast("发电机转起来了", 2.2)
		"tx":
			Sfx.play("paper")
			_show_toast("发射机合闸，开始试播", 2.4)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = BROADCAST_DELAY
	_update_status()


func _physics_process(delta: float) -> void:
	queue_redraw()
	var room_failure := _room.advance(delta)
	if not room_failure.is_empty() and _state != ShotState.FINISHED and _state != ShotState.ENDING:
		_pending_failure = room_failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		_show_toast(room_failure, 2.8)
		_update_status()
	elif not room_failure.is_empty() and _state == ShotState.ENDING and _won_pending:
		_pending_failure = room_failure
		_won_pending = false
		_result_timer = RESULT_DELAY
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
		var signal_level := _room.signal_level
		stars = 3 if signal_level >= 0.225 else (2 if signal_level >= 0.0875 else 1)
		score = 1000 + int(signal_level * 400.0) + maxi(0, 300 - int(_room.elapsed) * 2)
	var outcome := Game.finish_mission(self, won, {"score": score if won else 0, "stars": stars if won else 0})
	if outcome.is_empty():
		return
	outcome.merge({
		"won": won,
		"scored": won,
		"stars": stars,
		"score": score,
		"failure_title": failure_title,
	}, true)
	var left := _room.targets_left()
	if left > 0:
		outcome["targets_left"] = left
	Sfx.play("win" if won else "lose")
	_toast.hide()
	if won:
		_status.text = "广播已送出"
	elif _room.wind_failed:
		_status.text = "天线杆倒了 · 试播中断"
	elif _room.transmitter_failed:
		_status.text = "发射机烧了 · 试播中断"
	_soundscape.settle()
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "石子  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先开设备箱"
	if _room.transmitter_on:
		text = "广播已送出"
	elif _room.wind_failed:
		text = "天线杆倒了 · 试播中断"
	elif _room.transmitter_failed:
		text = "发射机烧了 · 试播中断"
	elif not _room.box_open:
		text = "先开设备箱"
	elif not _room.mast_up:
		text = "箱盖已开 · 立天线杆"
	elif not _room.guy_anchored:
		text = "风大了 · 快拉防风索"
	elif not _room.generator_on:
		text = "天线已稳 · 开发电机"
	else:
		text = "发电机已转 · 合闸试播"
	if _status.text != text:
		_status.text = text
	var warn := _room.wind_failed or _room.transmitter_failed or (_room.mast_up and not _room.guy_anchored)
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("101820"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_sky()
	_draw_roof()
	_draw_horn(Vector2(116.0, 420.0), 0.8)
	_draw_box()
	_draw_generator()
	_draw_transmitter()
	_draw_mast()
	_draw_guy()
	_draw_targets()
	_draw_sling()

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
			_draw_stone(_projectile.position)

	if _room.failure_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.16 * _room.failure_flash))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.06, 0.075, 0.085, 0.86))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.66, 0.49, 0.28, 0.55), 1.5)


func _draw_sky() -> void:
	draw_texture_rect(ART_BACKGROUND, Rect2(Vector2.ZERO, SIZE), false)




func _draw_horn(base: Vector2, scale_value: float) -> void:
	draw_texture_rect(ART_HORN, Rect2(base - Vector2(30.0, 34.0) * scale_value, Vector2(60.0, 34.0) * scale_value), false)


func _draw_roof() -> void:
	# 站牌
	draw_rect(Rect2(932.0, 488.0, 142.0, 26.0), Color("d8c49a"))
	draw_rect(Rect2(930.0, 486.0, 146.0, 3.0), Color("7a5d3c"))
	_text(Vector2(946.0, 508.0), "校广播站", 18, Color("4a2c18"))
	draw_circle(Vector2(1056.0, 501.0), 3.2, Color("a8362a"))

	# 屋面积水与碎砾
	for puddle in [Rect2(52.0, 566.0, 94.0, 10.0), Rect2(1128.0, 588.0, 78.0, 8.0)]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(puddle.position.x, puddle.position.y + puddle.size.y),
			Vector2(puddle.position.x + 14.0, puddle.position.y),
			Vector2(puddle.end.x - 10.0, puddle.position.y + 2.0),
			Vector2(puddle.end.x, puddle.position.y + puddle.size.y),
		]), Color(0.46, 0.46, 0.44, 0.10))
	for i in 34:
		var px := 310.0 + fmod(float(i) * 97.0, 940.0)
		var py := 544.0 + fmod(float(i) * 53.0, 156.0)
		draw_circle(Vector2(px, py), 1.2, Color(0.56, 0.50, 0.42, 0.16))
	_draw_stairwell()
	_draw_chimney()


func _draw_stairwell() -> void:
	draw_texture_rect(ART_STAIRWELL, Rect2(19.0, 387.0, 249.0, 235.0), false)


func _draw_chimney() -> void:
	var body := Rect2(1172.0, 414.0, 46.0, 206.0)
	draw_rect(Rect2(body.position.x - 3.0, 614.0, body.size.x + 6.0, 10.0), Color(0.02, 0.02, 0.015, 0.30))
	draw_rect(body, Color("44332a"))
	for row in 8:
		draw_line(Vector2(body.position.x, body.position.y + 8.0 + float(row) * 24.0),
			Vector2(body.end.x, body.position.y + 8.0 + float(row) * 24.0),
			Color(0.13, 0.09, 0.07, 0.28), 1.2)
	for col in 3:
		draw_line(Vector2(body.position.x + 6.0 + float(col) * 17.0, body.position.y),
			Vector2(body.position.x + 6.0 + float(col) * 17.0, body.end.y),
			Color(0.13, 0.09, 0.07, 0.20), 1.0)
	draw_rect(Rect2(1166.0, 406.0, 58.0, 12.0), Color("5e4938"))
	draw_rect(Rect2(1166.0, 406.0, 58.0, 3.0), Color("8a6a4e"))
	for i in 3:
		var sx := 1196.0 + float(i) * 13.0 + sin(_room.elapsed * 0.5 + float(i)) * 7.0
		draw_circle(Vector2(sx, 386.0 - float(i) * 16.0), 12.0 + float(i) * 4.0,
			Color(0.62, 0.58, 0.52, 0.05))


func _draw_box() -> void:
	var body := Rect2(340.0, 500.0, 120.0, 120.0)
	draw_rect(Rect2(336.0, 614.0, 128.0, 10.0), Color(0.02, 0.02, 0.015, 0.28))
	draw_texture_rect(ART_TOOLBOX, body, false)
	draw_rect(Rect2(352.0, 520.0, 96.0, 22.0), Color("3a2a1c"))
	_text(Vector2(362.0, 537.0), "天线馈线", 14, Color("d6bd91"))
	# 箱盖
	var lid_lift := _room.box_lid
	if lid_lift <= 0.01:
		draw_rect(Rect2(334.0, 492.0, 132.0, 12.0), Color("6b4b2d"))
		draw_rect(Rect2(334.0, 492.0, 132.0, 3.0), Color("9a7449"))
	else:
		var lift := 16.0 + 48.0 * lid_lift
		draw_colored_polygon(PackedVector2Array([
			Vector2(336.0, 498.0), Vector2(458.0, 498.0),
			Vector2(444.0, 498.0 - lift), Vector2(322.0, 498.0 - lift),
		]), Color("6b4b2d"))
		draw_line(Vector2(322.0, 498.0 - lift), Vector2(444.0, 498.0 - lift), Color("9a7449"), 3.0)
		draw_rect(Rect2(340.0, 500.0, 120.0, 12.0), Color("201610"))
		draw_rect(Rect2(342.0, 500.0, 116.0, 8.0), Color(0.08, 0.055, 0.035, 0.85))
		if _room.box_lid > 0.5:
			draw_line(Vector2(460.0, 596.0), Vector2(780.0, 602.0), Color("2a2018"), 4.0)
			draw_line(Vector2(460.0, 594.0), Vector2(778.0, 600.0), Color("8a6a42"), 1.5)
			draw_circle(Vector2(618.0, 598.0), 4.0, Color("3a2c1e"))
	# 搭扣
	if _room.targets.has("box"):
		draw_rect(Rect2(395.0, 548.0, 10.0, 26.0), Color("3a2b1c"))
		draw_circle(Vector2(BOX_LATCH.x, BOX_LATCH.y - 6.0), 7.0, Color("b08a55"))
		draw_circle(Vector2(BOX_LATCH.x, BOX_LATCH.y + 8.0), 6.0, Color("8a6a42"))
		draw_line(Vector2(BOX_LATCH.x, BOX_LATCH.y - 13.0), Vector2(BOX_LATCH.x, BOX_LATCH.y - 2.0),
			Color("d8b27a"), 2.0)


func _draw_generator() -> void:
	var body := Rect2(468.0, 540.0, 104.0, 80.0)
	var shake := sin(_room.elapsed * 41.0) * (1.2 if _room.generator_on else 0.0)
	draw_rect(Rect2(464.0, 614.0, 112.0, 10.0), Color(0.02, 0.02, 0.015, 0.28))
	draw_texture_rect(ART_GENERATOR, Rect2(body.position + Vector2(shake, -22.0), body.size + Vector2(0.0, 22.0)), false)
	_text(Vector2(486.0, 554.0), "发电机", 13, Color("d8c49a"))
	# 飞轮
	var wheel := Vector2(548.0, 584.0)
	draw_circle(wheel, 27.0, Color("24231f"))
	draw_circle(wheel, 23.0, Color("7e7d6c"))
	draw_circle(wheel, 18.0, Color("3a3a33"))
	for i in 5:
		var a := _room.gen_spin + float(i) * TAU / 5.0
		draw_line(wheel + Vector2.from_angle(a) * 4.0, wheel + Vector2.from_angle(a) * 18.0,
			Color("b8b49c"), 2.2)
	draw_circle(wheel, 5.0, Color("c9a55f"))
	# 排气管
	draw_line(Vector2(566.0, 540.0), Vector2(582.0, 526.0), Color("2a2520"), 6.0)
	draw_line(Vector2(582.0, 526.0), Vector2(582.0, 500.0), Color("2a2520"), 6.0)
	draw_line(Vector2(578.0, 500.0), Vector2(586.0, 500.0), Color("4a4238"), 4.0)
	if _room.generator_on:
		for i in 3:
			var p := fmod(_room.elapsed * 0.9 + float(i) / 3.0, 1.0)
			draw_circle(Vector2(582.0 + p * 18.0, 496.0 - p * 46.0), 4.0 + p * 8.0,
				Color(0.62, 0.60, 0.54, 0.10 * (1.0 - p)))
	# 启动柄
	var lever_up := 1.0 if not _room.generator_on else 0.0
	var pivot := Vector2(520.0, 546.0)
	var tip := pivot + Vector2.from_angle(-PI / 2.0 - lever_up * 0.9) * 30.0
	draw_line(pivot, tip, Color("2a2018"), 8.0)
	draw_line(pivot, tip, Color("b58a58"), 4.0)
	draw_circle(pivot, 5.0, Color("5e4630"))
	# 电缆与指示灯
	draw_line(Vector2(572.0, 604.0), Vector2(604.0, 604.0), Color("1d1a16"), 4.0)
	draw_line(Vector2(604.0, 604.0), Vector2(604.0, 500.0), Color("1d1a16"), 4.0)
	draw_circle(Vector2(482.0, 608.0), 4.0, Color("2a221a"))
	if _room.generator_on:
		draw_circle(Vector2(482.0, 608.0), 2.6, Color("9fe08a"))
		draw_circle(Vector2(482.0, 608.0), 8.0, Color(0.62, 0.88, 0.54, 0.12))


func _draw_transmitter() -> void:
	# 小桌
	draw_rect(Rect2(590.0, 500.0, 120.0, 12.0), Color("53391f"))
	draw_rect(Rect2(590.0, 500.0, 120.0, 3.0), Color("8a633c"))
	for x in [600.0, 700.0]:
		draw_line(Vector2(x, 512.0), Vector2(x, 620.0), Color("3a291c"), 7.0)
	draw_line(Vector2(600.0, 566.0), Vector2(700.0, 566.0), Color("3a291c"), 4.0)
	# 发射机
	var box := Rect2(600.0, 380.0, 100.0, 120.0)
	draw_texture_rect(ART_TRANSMITTER, box, false)
	draw_rect(Rect2(608.0, 388.0, 84.0, 20.0), Color("1f211d"))
	_text(Vector2(616.0, 402.0), "发射机", 12, Color("d8c49a"))
	# 信号表
	var meter := Vector2(676.0, 424.0)
	draw_circle(meter, 17.0, Color("1c1b18"))
	draw_circle(meter, 14.0, Color("d9c9a7"))
	for i in 7:
		var a := -2.5 + float(i) * 0.33
		draw_line(meter + Vector2.from_angle(a) * 10.0, meter + Vector2.from_angle(a) * 13.0,
			Color("6f5a42"), 1.2)
	var needle_angle := -0.82 + 1.55 * clampf(_room.needle, 0.0, 1.0)
	draw_line(meter + Vector2.from_angle(needle_angle) * 2.0,
		meter + Vector2.from_angle(needle_angle) * 11.0, Color("8a3225"), 1.6)
	draw_circle(meter, 2.0, Color("3a291b"))
	_text(Vector2(660.0, 458.0), "信号", 11, Color("cbb78f"))
	# 闸键
	var key_center := TX_KEY
	draw_circle(key_center, 9.0, Color("2a2018"))
	draw_circle(key_center, 7.0, Color("b08a55"))
	draw_line(key_center, key_center + Vector2(0.0, 6.0), Color("3a2515"), 3.0)
	# 指示灯与状态牌
	draw_circle(Vector2(616.0, 470.0), 4.0, Color("241d17"))
	if _room.generator_on:
		draw_circle(Vector2(616.0, 470.0), 2.6, Color("9fe08a"))
		draw_circle(Vector2(616.0, 470.0), 8.0, Color(0.62, 0.88, 0.54, 0.10))
	if _room.transmitter_on:
		draw_rect(Rect2(628.0, 478.0, 38.0, 15.0), Color("2f5436"))
		_text(Vector2(632.0, 490.0), "开播", 10, Color("c9e8b0"))
	elif _room.transmitter_failed:
		draw_rect(Rect2(628.0, 478.0, 38.0, 15.0), Color("4a241e"))
		_text(Vector2(632.0, 490.0), "烧毁", 10, Color("e8a892"))
	elif not _room.generator_on and _room.targets.has("tx"):
		draw_rect(Rect2(628.0, 478.0, 38.0, 15.0), Color("7a2c22"))
		_text(Vector2(632.0, 490.0), "待电", 10, Color("e8bfa0"))
	if _room.transmitter_failed:
		# 烧毁的焦痕与从机箱右上冒出的烟
		for i in 3:
			draw_circle(Vector2(662.0 + float(i) * 14.0, 392.0 + sin(float(i) * 1.9) * 5.0),
				6.0 - float(i), Color(0.05, 0.04, 0.03, 0.55))
		draw_rect(Rect2(604.0, 380.0, 92.0, 5.0), Color(0.05, 0.04, 0.03, 0.45))
		draw_circle(Vector2(644.0, 470.0), 12.0, Color(0.05, 0.04, 0.03, 0.35))
		for i in 3:
			var p := fmod(_room.elapsed * 0.42 + float(i) / 3.0, 1.0)
			draw_circle(Vector2(686.0 + sin(p * 8.0) * 5.0 + p * 10.0, 376.0 - p * 118.0),
				5.0 + p * 13.0, Color(0.20, 0.19, 0.17, 0.15 * (1.0 - p)))
	# 天线馈线接口
	draw_circle(Vector2(692.0, 484.0), 5.0, Color("8a6b45"))
	draw_line(Vector2(692.0, 484.0), Vector2(756.0, 520.0), Color("2a2018"), 2.0)
	draw_line(Vector2(756.0, 520.0), Vector2(786.0, 584.0), Color("2a2018"), 2.0)
	# 桌上的唱片机
	var platter := Vector2(650.0, 360.0)
	draw_rect(Rect2(618.0, 366.0, 64.0, 10.0), Color("3a2a1c"))
	draw_circle(platter, 25.0, Color("1c1a16"))
	draw_circle(platter, 22.0, Color("26241f"))
	for i in 3:
		draw_arc(platter, 18.0 - float(i) * 4.0, 0.0, TAU, 28, Color(0.62, 0.56, 0.44, 0.22), 1.0, true)
	var label_angle := _room.record_spin
	draw_circle(platter, 8.0, Color("a8733f"))
	draw_circle(platter + Vector2.from_angle(label_angle) * 12.0, 1.6, Color("d8c49a"))
	draw_line(Vector2(626.0, 350.0), Vector2(642.0, 334.0), Color("b08a55"), 3.0)
	draw_line(Vector2(642.0, 334.0), Vector2(668.0, 340.0), Color("b08a55"), 2.0)
	draw_circle(Vector2(670.0, 341.0), 3.5, Color("6b5639"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(692.0, 330.0), Vector2(712.0, 318.0), Vector2(712.0, 350.0), Vector2(692.0, 344.0),
	]), Color("8a6a42"))
	# 话筒
	draw_line(Vector2(724.0, 500.0), Vector2(724.0, 452.0), Color("2a2520"), 4.0)
	draw_circle(Vector2(724.0, 448.0), 7.0, Color("3a3a34"))
	draw_rect(Rect2(719.0, 441.0, 10.0, 8.0), Color("5e5e52"))
	if _room.transmitter_on:
		draw_circle(platter + Vector2(-11.0, -8.0), 2.0, Color(0.96, 0.82, 0.52, 0.7))
		draw_circle(platter + Vector2(9.0, 6.0), 1.6, Color(0.96, 0.82, 0.52, 0.5))


func _draw_mast() -> void:
	var base := _mast_base()
	# 底座
	draw_rect(Rect2(756.0, 588.0, 88.0, 32.0), Color("5a4e40"))
	draw_rect(Rect2(756.0, 588.0, 88.0, 6.0), Color("7d6d59"))
	draw_line(Vector2(768.0, 620.0), Vector2(768.0, 584.0), Color("2c241c"), 5.0)
	draw_line(Vector2(832.0, 620.0), Vector2(832.0, 584.0), Color("2c241c"), 5.0)
	draw_circle(Vector2(800.0, 596.0), 10.0, Color("2a2118"))
	draw_circle(Vector2(800.0, 596.0), 5.0, Color("8a6b45"))
	_text(Vector2(770.0, 604.0), "天线杆", 10, Color("d8c49a"))
	if _room.targets.has("mast"):
		draw_texture_rect(ART_MAST_WEDGE, Rect2(MAST_WEDGE - Vector2(11.0, 14.0), Vector2(22.0, 28.0)), false)
	# 杆身
	var height := _mast_height()
	var angle := _mast_angle()
	var up := Vector2.UP.rotated(angle)
	var side := Vector2.RIGHT.rotated(angle)
	var top := base + up * height
	draw_set_transform(_scene_offset + base * _scene_scale, angle, Vector2.ONE * _scene_scale)
	draw_texture_rect(ART_AERIAL_MAST, Rect2(-14.0, -height, 28.0, height), false)
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)
	# 天线横担
	var cross := top - up * 14.0
	draw_line(cross - side * 46.0, cross + side * 46.0, Color("3a2f23"), 4.0)
	draw_line(cross - side * 46.0, cross + side * 46.0, Color("a08054"), 1.5)
	for i in 5:
		var t := float(i) / 4.0
		var p := cross + side * (-40.0 + t * 80.0)
		draw_line(p, p - up * (10.0 + (4.0 if i % 2 == 0 else 0.0)), Color("8a6b45"), 1.2)
	# 顶灯与风向旗
	draw_circle(top, 4.0, Color("b8402e"))
	if _room.transmitter_on:
		draw_circle(top, 9.0 + sin(_room.elapsed * 5.0) * 2.0,
			Color(1.0, 0.38, 0.24, 0.35 * _room.broadcast))
	var flag_anchor := top + up * 6.0
	var flap := sin(_room.elapsed * 6.0) * 4.0
	draw_colored_polygon(PackedVector2Array([
		flag_anchor, flag_anchor + side * 22.0 + up * (-5.0 + flap * 0.2),
		flag_anchor + side * 16.0 + up * 8.0,
	]), Color("a83226"))
	# 杆脚钢丝
	var guy_attach := top - up * 14.0
	if _room.mast_up and not _room.wind_failed:
		var anchor := GUY_PIN
		var slack := 0.0 if _room.guy_anchored else 0.65
		var wire := PackedVector2Array()
		for i in 18:
			var t := float(i) / 17.0
			var p := guy_attach.lerp(anchor, t)
			p.y += sin(t * PI) * (58.0 * slack)
			wire.append(p)
		draw_polyline(wire, Color("2a2620"), 2.0, true)
		if _room.guy_anchored:
			draw_polyline(wire, Color(0.62, 0.54, 0.38, 0.55), 1.0, true)
	# 广播波
	if _room.transmitter_on:
		var a := _room.broadcast
		for i in 3:
			draw_arc(top, 26.0 + float(i) * 26.0, -PI * 0.82, -PI * 0.18, 20,
				Color(1.0, 0.78, 0.42, 0.20 * a), 2.0, true)
	# 倒杆烟尘
	if _room.dust > 0.01:
		for i in 4:
			draw_circle(base + Vector2(sin(float(i) * 2.1) * (28.0 + _room.dust * 30.0), -8.0),
				10.0 + _room.dust * 14.0, Color(0.55, 0.48, 0.40, 0.12 * _room.dust))


func _mast_base() -> Vector2:
	return Vector2(800.0, 604.0)


func _mast_height() -> float:
	return 84.0 + 356.0 * _room.mast_rise


func _mast_angle() -> float:
	return _room.mast_sway - _room.mast_fall * 1.12


func _draw_guy() -> void:
	# 锚柱
	draw_rect(Rect2(1096.0, 548.0, 32.0, 72.0), Color("4a3624"))
	draw_rect(Rect2(1096.0, 548.0, 32.0, 4.0), Color("7a5a3a"))
	draw_line(Vector2(1096.0, 566.0), Vector2(1060.0, 620.0), Color("3a2a1c"), 5.0)
	draw_rect(Rect2(1104.0, 566.0, 16.0, 8.0), Color("8a6a42"))
	_text(Vector2(1078.0, 540.0), "防风索", 13, Color("d8c49a"))
	if _room.targets.has("guy"):
		draw_line(Vector2(GUY_PIN.x, GUY_PIN.y - 12.0), Vector2(GUY_PIN.x, GUY_PIN.y + 12.0),
			Color("7a5530"), 4.0)
		draw_circle(GUY_PIN, 7.0, Color("c69b5e"))
		draw_circle(GUY_PIN + Vector2(-1.5, -2.0), 2.5, Color("f0d4a2"))
	if _room.guy_anchored:
		draw_line(Vector2(1104.0, 572.0), Vector2(1134.0, 580.0), Color("2a2620"), 2.0)
		draw_circle(Vector2(1132.0, 578.0), 3.5, Color("c9a55f"))
		draw_line(Vector2(1112.0, 580.0), Vector2(1128.0, 590.0), Color("8a6a42"), 2.0)


func _draw_targets() -> void:
	if _room.targets.has("box"):
		_target_ring(BOX_LATCH)
	if _room.targets.has("mast"):
		_target_ring(MAST_WEDGE)
	if _room.targets.has("guy"):
		_target_ring(GUY_PIN)
	if _room.targets.has("gen"):
		_target_ring(GEN_LEVER)
	if _room.targets.has("tx"):
		_target_ring(TX_KEY)


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.96, 0.78, 0.42, 0.62), 1.4, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 1.6, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _draw_sling() -> void:
	var fork_left := Vector2(224.0, 430.0)
	var fork_right := Vector2(276.0, 432.0)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(250.0, 614.0), Vector2(38.0, 6.0))
	draw_texture_rect(ART_LAUNCHER_STAND, Rect2(216.0, 423.0, 68.0, 190.0), false)
	draw_polyline(PackedVector2Array([fork_left, cup, fork_right]), Color("793f2b"), 5.0, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		_draw_stone(cup)


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.20, 0.12, 0.08, 0.22))


func _draw_stone(center: Vector2) -> void:
	draw_texture_rect(ART_STONE, Rect2(center - Vector2.ONE * Room.PROJECTILE_R, Vector2.ONE * Room.PROJECTILE_R * 2.0), false)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
