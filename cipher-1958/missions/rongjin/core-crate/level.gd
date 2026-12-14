extends Control

const ART_LAUNCHER_STAND = preload("res://assets/art/missions/core-crate/prop_launcher_stand.png")
const ART_BACKGROUND = preload("res://assets/art/missions/core-crate/bg_transport_apron_1970.webp")
const ART_BEARING = preload("res://assets/art/missions/core-crate/prop_bearing.png")
const ART_MAGNETIC_CORE = preload("res://assets/art/missions/core-crate/prop_magnetic_core.png")
const ART_TRANSPORT_PLANE = preload("res://assets/art/missions/core-crate/prop_transport_plane.png")
const ART_CRATE = preload("res://assets/art/missions/core-crate/prop_crate.png")
const ART_CRATE_LID = preload("res://assets/art/missions/core-crate/prop_crate_lid.png")

const Room = preload("./core_crate.gd")
const SIZE := Room.SIZE
const POUCH := Room.POUCH
const PULL_FLOOR := Room.PULL_FLOOR
const MIN_DRAG := Room.MIN_DRAG
const MAX_DRAG := Room.MAX_DRAG
const MAX_SPEED := Room.MAX_SPEED
const CORE_X := Room.CORE_X
const CORE_SIZE := Room.CORE_SIZE
const CRATE := Room.CRATE
const LID_CRANK := Room.LID_CRANK
const LOCK := Room.LOCK
const HATCH := Room.HATCH

const REST_SPEED := 26.0
const SETTLE_TIME := 0.35
const SHOT_TIMEOUT := 7.0
const RESULT_DELAY := 0.9
const WIN_DELAY := 2.4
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

@onready var _room: Room = $CoreCrate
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
	_show_toast("先松两组斜拉弹簧，再合盖、上锁、关舱门；球别碰磁芯", 3.8)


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
			Sfx.play("impact_wood", 0.55)
		return
	_struck = true
	var target := str(hit.get("target", ""))
	if hit.has("failure"):
		var failure := str(hit.get("failure", "装机停了"))
		_pending_failure = failure
		_won_pending = false
		_state = ShotState.ENDING
		_result_timer = RESULT_DELAY
		Sfx.play("break_stone" if target == "core" else "break_wood")
		_show_toast(failure, 2.8)
		_update_status()
		return
	match target:
		"spring":
			Sfx.play("click")
			if str(hit.get("state", "")) == "left":
				_show_toast("左组弹簧已松 · 磁芯歪着", 2.4)
			else:
				_show_toast("右组弹簧已松 · 磁芯歪着", 2.4)
		"lid":
			Sfx.play("break_wood")
			_show_toast("箱盖合上 · 扣上锁扣", 2.4)
		"lock":
			Sfx.play("click")
			_show_toast("锁扣扣好 · 可以关舱门", 2.4)
		"hatch":
			Sfx.play("break_stone")
			_show_toast("舱门关上 · 飞机准备起飞", 2.6)
			_won_pending = true
			_pending_failure = ""
			_state = ShotState.ENDING
			_result_timer = WIN_DELAY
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
		_pending_failure = "滚珠用完了，舱门还没关上"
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
	set_physics_process(false)
	queue_redraw()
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
		_status.text = "磁芯装机 · 飞机去合肥"
	elif _room.core_hit:
		_status.text = "磁芯被撞 · 装机停了"
	elif _room.lid_failed:
		_status.text = "箱盖压坏了磁芯"
	elif _room.hatch_closed:
		_status.text = "舱门一关 · 震坏了磁芯"
	else:
		_status.text = failure_title
	_soundscape.settle()
	_result.show_result(outcome)


func _show_stock() -> void:
	_stock.text = "滚珠  ·  %d" % _remaining


func _update_status() -> void:
	var text := "先松两组斜拉弹簧"
	if _state == ShotState.FINISHED:
		return
	if _room.failed:
		if _room.core_hit:
			text = "磁芯被撞 · 装机停了"
		elif _room.lid_failed:
			text = "箱盖压坏了磁芯"
		elif _room.hatch_closed:
			text = "舱门一关 · 震坏了磁芯"
		else:
			text = "装机停了"
	elif _room.hatch_closed:
		text = "舱门关上 · 等飞机起飞"
	elif _room.lid_locked:
		text = "箱盖锁好 · 关舱门"
	elif _room.lid_closed:
		text = "箱盖合上 · 扣锁扣"
	elif _room.left_released and _room.right_released:
		text = "磁芯落底 · 合箱盖"
	elif _room.left_released:
		text = "左组已松 · 松右组"
	elif _room.right_released:
		text = "右组已松 · 松左组"
	if _status.text != text:
		_status.text = text
	var warn := _room.failed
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
	draw_rect(Rect2(Vector2.ZERO, size), Color("12151c"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)

	_draw_sky()
	_draw_airfield()
	_draw_gantry()
	_draw_crate()
	_draw_plane()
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
			_draw_bearing(_projectile.position)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(0.0, 0.0, size.x, 72.0), Color(0.04, 0.05, 0.07, 0.92))
	draw_line(Vector2(0.0, 72.0), Vector2(size.x, 72.0), Color(0.62, 0.47, 0.28, 0.55), 1.5)


func _draw_sky() -> void:
	draw_texture_rect(ART_BACKGROUND, Rect2(Vector2.ZERO, SIZE), false)


func _draw_airfield() -> void:
	# 跑道与停机坪
	draw_rect(Rect2(0.0, 570.0, SIZE.x, 150.0), Color(0.10, 0.086, 0.068, 0.16))
	for x in range(40, 1240, 120):
		draw_rect(Rect2(float(x), 582.0, 58.0, 2.0), Color(0.86, 0.84, 0.72, 0.38))
	# 停机坪积水映着天光
	draw_colored_polygon(PackedVector2Array([
		Vector2(748, 580), Vector2(844, 574), Vector2(866, 592), Vector2(760, 600),
	]), Color(0.62, 0.58, 0.58, 0.12))
	draw_colored_polygon(PackedVector2Array([
		Vector2(332, 636), Vector2(396, 630), Vector2(410, 642), Vector2(342, 648),
	]), Color(0.62, 0.58, 0.58, 0.10))
	# 装机区标记
	draw_rect(Rect2(454.0, 634.0, 388.0, 3.0), Color(0.88, 0.78, 0.48, 0.30))
	_text(Vector2(586.0, 660.0), "装 机 区", 12, Color(0.88, 0.78, 0.48, 0.34))
	# 风向袋
	draw_line(Vector2(86.0, 330.0), Vector2(86.0, 600.0), Color("6a6f6c"), 5.0)
	draw_circle(Vector2(86.0, 328.0), 5.0, Color("8a8f88"))
	var wave := sin(_room.elapsed * 2.2) * 0.16
	for i in 3:
		var p0 := Vector2(90.0, 330.0 + float(i) * 5.0)
		var p1 := p0 + Vector2(46.0, -4.0 + float(i) * 7.0 + sin(_room.elapsed * 2.6 + float(i)) * 3.0)
		draw_line(p0, p1, Color("b8483a") if i != 1 else Color("e0d6c4"), 6.0)
	draw_line(Vector2(86.0, 330.0), Vector2(136.0, 334.0 + wave * 10.0), Color(0.9, 0.88, 0.8, 0.22), 1.0)
	# 木箱旁的一只旧搪瓷缸
	_draw_ellipse_shadow(Vector2(715.0, 669.0), Vector2(13.0, 3.0))
	draw_rect(Rect2(706.0, 646.0, 18.0, 22.0), Color("d8d0b8"))
	draw_rect(Rect2(708.0, 644.0, 14.0, 4.0), Color("8a3225"))
	draw_circle(Vector2(715.0, 657.0), 4.0, Color("a83828"))
	draw_arc(Vector2(725.0, 655.0), 5.5, -1.15, 1.15, 10, Color("cfc6ae"), 2.0)


func _draw_gantry() -> void:
	var left_post := 480.0
	var right_post := 760.0
	for x in [left_post, right_post]:
		draw_rect(Rect2(x - 7.0, 226.0, 14.0, 390.0), Color("4a3a28"))
		draw_rect(Rect2(x - 7.0, 226.0, 4.0, 390.0), Color("7a6040"))
		draw_rect(Rect2(x - 14.0, 590.0, 28.0, 14.0), Color("2f2820"))
	draw_rect(Rect2(left_post - 18.0, 220.0, right_post - left_post + 36.0, 16.0), Color("3f3021"))
	draw_rect(Rect2(left_post - 18.0, 220.0, right_post - left_post + 36.0, 4.0), Color("775c3a"))
	draw_line(Vector2(left_post, 340.0), Vector2(left_post + 70.0, 242.0), Color("40311f"), 6.0)
	draw_line(Vector2(right_post, 340.0), Vector2(right_post - 70.0, 242.0), Color("40311f"), 6.0)
	draw_line(Vector2(left_post + 22.0, 560.0), Vector2(right_post - 22.0, 560.0), Color(0.24, 0.19, 0.13, 0.5), 3.0)
	# 吊架滑轮
	draw_circle(Vector2(620.0, 244.0), 11.0, Color("2c2b26"))
	draw_circle(Vector2(620.0, 244.0), 7.0, Color("6a6a5c"))
	draw_circle(Vector2(620.0, 244.0), 2.4, Color("1c1b17"))
	# 两根立柱上的弹簧销
	for pin_x in [left_post, right_post]:
		draw_rect(Rect2(pin_x - 18.0, 286.0, 36.0, 30.0), Color("2f2c25"))
		draw_rect(Rect2(pin_x - 14.0, 290.0, 28.0, 22.0), Color("5a5446"))
		draw_circle(Vector2(pin_x, 300.0), 5.0, Color("1d1c18"))
		var released := _room.left_released if pin_x < 620.0 else _room.right_released
		var pin_target: Vector2 = Room.LEFT_PIN if pin_x < 620.0 else Room.RIGHT_PIN
		# 销座上的拉环：和命中目标重合，免得金圈悬在半空
		draw_line(Vector2(pin_x, 292.0), pin_target, Color("2a2822") if not released else Color("45433b"), 4.0)
		draw_circle(pin_target, 5.0, Color("2a2822") if not released else Color("45433b"))
		draw_circle(pin_target, 2.2, Color("8a8272") if not released else Color("55524a"))
		draw_line(Vector2(pin_x + (8.0 if not released else 9.0), 296.0),
			Vector2(pin_x + (22.0 if not released else 17.0), 302.0),
			Color("b8402e") if not released else Color("6a6f66"), 2.4)
		if not released:
			draw_circle(Vector2(pin_x + 23.0, 302.0), 2.2, Color("e0b070"))
	# 八根斜拉弹簧：左四右四，挂在吊架横梁与内箱之间
	var box_top := _room.core_y - 42.0
	var anchors := [
		Vector2(500, 236), Vector2(526, 236), Vector2(552, 236), Vector2(578, 236),
		Vector2(662, 236), Vector2(688, 236), Vector2(714, 236), Vector2(740, 236),
	]
	var hooks := [
		Vector2(CORE_X - 52.0, box_top + 6.0), Vector2(CORE_X - 36.0, box_top + 6.0),
		Vector2(CORE_X - 20.0, box_top + 6.0), Vector2(CORE_X - 4.0, box_top + 6.0),
		Vector2(CORE_X + 4.0, box_top + 6.0), Vector2(CORE_X + 20.0, box_top + 6.0),
		Vector2(CORE_X + 36.0, box_top + 6.0), Vector2(CORE_X + 52.0, box_top + 6.0),
	]
	for i in 8:
		var is_left := i < 4
		var released := _room.left_released if is_left else _room.right_released
		_spring(anchors[i], hooks[i], released, float(i))
	if _room.left_released and _room.right_released:
		# 松脱的弹簧垂在箱沿
		for i in 8:
			var base: Vector2 = anchors[i]
			var sag := 18.0 + sin(_room.elapsed * 1.6 + float(i)) * 3.0
			draw_line(base, base + Vector2(6.0 if i < 4 else -6.0, 34.0 + sag),
				Color(0.62, 0.58, 0.46, 0.55), 1.4)


func _spring(from: Vector2, to: Vector2, released: bool, phase: float) -> void:
	if released:
		var slack := from + Vector2(4.0 if to.x < from.x else -4.0, 26.0)
		draw_line(from, slack, Color(0.56, 0.52, 0.42, 0.62), 1.3)
		draw_arc(slack + Vector2(0.0, 5.0), 5.0, -0.6, 2.2, 10, Color(0.56, 0.52, 0.42, 0.55), 1.2)
		return
	var direction := (to - from).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var length := from.distance_to(to)
	var coils := 9
	var points := PackedVector2Array([from])
	for k in range(1, coils):
		var t := float(k) / float(coils)
		var offset := normal * (3.0 if k % 2 == 0 else -3.0)
		points.append(from + direction * (length * t) + offset)
	points.append(to)
	draw_polyline(points, Color("8a8272"), 1.8, true)
	draw_line(from, from + direction * 7.0, Color("3a362c"), 3.0)
	draw_line(to - direction * 7.0, to, Color("3a362c"), 3.0)


func _draw_crate() -> void:
	var shake := sin(_room.elapsed * 42.0) * _room.jolt * 5.0
	var base := CRATE.position + Vector2(shake, 0.0)
	# 拖车
	draw_rect(Rect2(base.x + 18.0, 596.0, CRATE.size.x - 36.0, 10.0), Color("3a3a34"))
	draw_rect(Rect2(base.x + 26.0, 606.0, CRATE.size.x - 52.0, 4.0), Color("25251f"))
	for wx in [base.x + 52.0, base.x + 148.0]:
		draw_circle(Vector2(wx, 616.0), 17.0, Color("1c1c18"))
		draw_circle(Vector2(wx, 616.0), 12.0, Color("4a4a40"))
		draw_circle(Vector2(wx, 616.0), 4.0, Color("8a8a78"))
		draw_line(Vector2(wx, 600.0), Vector2(wx, 632.0), Color(0.7, 0.7, 0.6, 0.18), 1.0)
	# 外层木箱内部
	draw_rect(Rect2(base.x, base.y, CRATE.size.x, CRATE.size.y), Color("3a2a1c"))
	draw_rect(Rect2(base.x + 8.0, base.y + 8.0, CRATE.size.x - 16.0, CRATE.size.y - 8.0), Color("2a2016"))
	for px in range(int(base.x) + 18, int(base.x + CRATE.size.x) - 10, 24):
		draw_line(Vector2(float(px), base.y + 12.0), Vector2(float(px), base.y + CRATE.size.y - 20.0),
			Color(0.30, 0.21, 0.13, 0.55), 1.4)
		for py in range(int(base.y) + 22, int(base.y + CRATE.size.y) - 24, 44):
			draw_line(Vector2(float(px) + 2.0, float(py)), Vector2(float(px) + 20.0, float(py) + 5.0),
				Color(0.26, 0.18, 0.11, 0.45), 1.0)
	_text(Vector2(base.x + 22.0, base.y + 38.0), "107", 16, Color(0.66, 0.52, 0.34, 0.35))
	# 箱底防震稻草
	for i in 9:
		var sx := base.x + 26.0 + float(i) * 16.0
		draw_line(Vector2(sx, 578.0), Vector2(sx + 12.0, 588.0), Color(0.72, 0.58, 0.30, 0.42), 1.3)
		draw_line(Vector2(sx + 12.0, 588.0), Vector2(sx + 22.0, 580.0), Color(0.62, 0.50, 0.26, 0.35), 1.1)
	# 内箱与磁芯（合盖以后被前板挡住）
	if _room.lid_progress < 0.86:
		_draw_inner_box()
	# 左右箱板与上沿
	for x in [base.x, base.x + CRATE.size.x - 18.0]:
		draw_rect(Rect2(x, base.y, 18.0, CRATE.size.y), Color("6a4a2c"))
		draw_rect(Rect2(x + 3.0, base.y, 4.0, CRATE.size.y), Color("9a7042"))
		for y in range(int(base.y) + 18, int(base.y + CRATE.size.y), 28):
			draw_line(Vector2(x + 1.0, float(y)), Vector2(x + 17.0, float(y)), Color(0.28, 0.20, 0.12, 0.55), 1.2)
	draw_rect(Rect2(base.x, base.y + CRATE.size.y - 18.0, CRATE.size.x, 18.0), Color("5a3e25"))
	draw_rect(Rect2(base.x, base.y + CRATE.size.y - 18.0, CRATE.size.x, 4.0), Color("8a6438"))
	# 箱口两侧的金属包角
	for x in [base.x, base.x + CRATE.size.x - 26.0]:
		draw_rect(Rect2(x, base.y, 26.0, 8.0), Color("45443c"))
		draw_circle(Vector2(x + 6.0, base.y + 4.0), 1.6, Color("b0ac94"))
		draw_circle(Vector2(x + 19.0, base.y + 4.0), 1.6, Color("b0ac94"))
	# 已合盖：前板封住箱口
	if _room.lid_progress > 0.55:
		var alpha := clampf((_room.lid_progress - 0.55) / 0.45, 0.0, 1.0)
		draw_texture_rect(ART_CRATE, Rect2(base, CRATE.size), false, Color(1.0, 1.0, 1.0, alpha))
		draw_rect(Rect2(base.x + 34.0, base.y + 32.0, CRATE.size.x - 68.0, 44.0),
			Color(0.82, 0.76, 0.58, 0.86 * alpha))
		_text(Vector2(base.x + 42.0, base.y + 48.0), "107 机 · 磁芯体", 10, Color(0.30, 0.22, 0.14, alpha))
		_text(Vector2(base.x + 42.0, base.y + 62.0), "小心轻放  ·  合肥", 8, Color(0.48, 0.30, 0.20, alpha))
		if _room.lid_locked:
			draw_rect(Rect2(base.x + 42.0, base.y + 70.0, 92.0, 14.0), Color(0.72, 0.22, 0.16, alpha))
			_text(Vector2(base.x + 48.0, base.y + 81.0), "已装箱 · 待运", 8, Color(0.98, 0.86, 0.62, alpha))
	# 箱盖
	var lid_t := _room.lid_progress
	var lid_open_rect := Rect2(base.x + CRATE.size.x - 4.0, 300.0, 18.0, 160.0)
	var lid_closed_rect := Rect2(base.x, CRATE.position.y - 14.0, CRATE.size.x, 16.0)
	var lid_rect := Rect2(
		lid_open_rect.position.lerp(lid_closed_rect.position, lid_t),
		lid_open_rect.size.lerp(lid_closed_rect.size, lid_t))
	draw_texture_rect(ART_CRATE_LID, lid_rect, false)
	# 盖沿的合页
	draw_circle(Vector2(base.x + CRATE.size.x - 8.0, CRATE.position.y - 10.0), 4.0, Color("3a352a"))
	draw_circle(Vector2(base.x + CRATE.size.x - 8.0, CRATE.position.y - 2.0), 4.0, Color("3a352a"))
	# 左前角的绞盘与拉索
	if _room.targets.has("lid"):
		var crank := LID_CRANK
		draw_rect(Rect2(crank.x - 14.0, crank.y - 8.0, 28.0, 24.0), Color("3e3a30"))
		draw_circle(crank, 9.0, Color("6a6454"))
		draw_circle(crank, 3.0, Color("26241e"))
		draw_line(crank, crank + Vector2(-15.0, -8.0), Color("8a5a32"), 3.0)
		draw_circle(crank + Vector2(-15.0, -8.0), 3.0, Color("b06a3a"))
		draw_line(Vector2(crank.x + 4.0, crank.y - 6.0), Vector2(base.x + 4.0, CRATE.position.y - 6.0),
			Color(0.72, 0.66, 0.52, 0.62), 1.4)
		draw_line(Vector2(base.x + 4.0, CRATE.position.y - 6.0), Vector2(base.x + 70.0, CRATE.position.y - 10.0),
			Color(0.72, 0.66, 0.52, 0.45), 1.2)
	# 左前角的锁扣
	draw_rect(Rect2(LOCK.x - 16.0, LOCK.y - 10.0, 32.0, 24.0), Color("3e3a30"))
	if _room.lid_closed:
		draw_line(Vector2(LOCK.x - 10.0, LOCK.y + 8.0), Vector2(LOCK.x + 10.0, LOCK.y + 8.0),
			Color("9a927a"), 3.0)
		draw_circle(Vector2(LOCK.x, LOCK.y + 12.0), 4.0, Color("b0a888") if _room.lid_locked else Color("6a6454"))
		if _room.lid_locked:
			draw_arc(Vector2(LOCK.x, LOCK.y + 10.0), 7.0, PI, TAU, 12, Color("d8c8a0"), 2.0)
	else:
		draw_arc(Vector2(LOCK.x, LOCK.y + 2.0), 7.0, 0.0, PI, 12, Color("6a6454"), 2.0)


func _draw_inner_box() -> void:
	var box_top := _room.core_y - 42.0
	var box := Rect2(CORE_X - 56.0, box_top, 112.0, 110.0)
	var tilt := _room.core_tilt + sin(_room.elapsed * 1.3) * 0.006
	var pivot := Vector2(CORE_X, box_top)
	# 内箱后板与稻草
	draw_set_transform(_scene_offset + pivot * _scene_scale, tilt, Vector2.ONE * _scene_scale)
	draw_rect(Rect2(box.position - pivot, box.size), Color("33261a"))
	draw_rect(Rect2(box.position - pivot + Vector2(6.0, 6.0), box.size - Vector2(12.0, 12.0)), Color("241b13"))
	for i in 6:
		var sx := -46.0 + float(i) * 17.0
		draw_line(Vector2(sx, 74.0), Vector2(sx + 10.0, 88.0), Color(0.70, 0.56, 0.30, 0.42), 1.2)
	# 磁芯体：一叠磁芯板与穿线
	var core := Rect2(Vector2(-CORE_SIZE.x / 2.0, _room.core_y - box_top - CORE_SIZE.y / 2.0), CORE_SIZE)
	draw_rect(core.grow(4.0), Color("1f2a36"))
	draw_texture_rect(ART_MAGNETIC_CORE, core, false)
	# 内箱前框
	draw_rect(Rect2(-56.0, 0.0, 10.0, 100.0), Color("7a5632"))
	draw_rect(Rect2(46.0, 0.0, 10.0, 100.0), Color("7a5632"))
	draw_rect(Rect2(-56.0, 92.0, 112.0, 10.0), Color("5e4026"))
	draw_rect(Rect2(-56.0, 0.0, 112.0, 5.0), Color("9a7042"))
	# 内箱吊耳
	for ex in [-48.0, 48.0]:
		draw_circle(Vector2(ex, 2.0), 3.2, Color("3a352a"))
	draw_set_transform(_scene_offset, 0.0, Vector2.ONE * _scene_scale)


func _draw_plane() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(880, 606), Vector2(1220, 590), Vector2(1260, 610), Vector2(900, 626),
	]), Color(0.08, 0.08, 0.08, 0.28))
	draw_texture_rect(ART_TRANSPORT_PLANE, Rect2(827.0, 414.0, 445.0, 188.0), false)
	# 舱门沿后机身展开，拉杆保留原来的操作位置。
	var door_open := 1.0 - _room.hatch_t
	var opening := Rect2(931.0, 489.0, 64.0, 44.0)
	draw_rect(opening, Color("292a20"))
	draw_rect(opening.grow(-4.0), Color("1e221a"))
	draw_rect(opening.grow(1.0), Color("a29b72"), false, 1.0)
	var panel := Rect2(opening.position + Vector2(-46.0, 2.0) * door_open,
		Vector2(lerpf(opening.size.x, 36.0, door_open), opening.size.y))
	draw_rect(panel, Color("5d5f46"))
	draw_rect(panel.grow(-3.0), Color("68694e"), false, 2.0)
	draw_line(panel.position + Vector2(4.0, 4.0), Vector2(panel.end.x - 4.0, panel.position.y + 4.0),
		Color(0.73, 0.69, 0.51, 0.63), 1.0)
	if door_open > 0.02:
		draw_line(panel.position + Vector2(1.0, 15.0), HATCH, Color("383429"), 2.0)
		draw_circle(HATCH, 5.0, Color("8a3a2a"))
		draw_circle(HATCH, 2.0, Color("d8a060"))
	# 机身货运标签。史料只记「小飞机」，不写机型与航空公司。
	draw_rect(Rect2(1005.0, 502.0, 42.0, 16.0), Color("dfd1ae"))
	_text(Vector2(1011.0, 513.0), "合肥", 9, Color("6a3a26"))
	if _room.hatch_closed and _room.lid_locked:
		draw_circle(Vector2(988.0, 480.0), 4.0, Color("9fe08a"))
		draw_circle(Vector2(988.0, 480.0), 8.0, Color(0.62, 0.82, 0.48, 0.10))
	# 装卸跳板
	var ramp := PackedVector2Array([
		Vector2(720, 600), Vector2(940, 529), Vector2(940, 543), Vector2(730, 616),
	])
	var ramp_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	draw_polygon(ramp, PackedColorArray([Color("b6a280")]), ramp_uv, ART_CRATE_LID)
	# 轮挡
	draw_colored_polygon(PackedVector2Array([
		Vector2(1136, 602), Vector2(1155, 602), Vector2(1151, 593), Vector2(1141, 593),
	]), Color("6a3f26"))


func _draw_targets() -> void:
	if _room.targets.has("spring_left"):
		_target_ring(Room.LEFT_PIN)
		_tag(Vector2(384.0, 244.0), "左组弹簧销")
	if _room.targets.has("spring_right"):
		_target_ring(Room.RIGHT_PIN)
		_tag(Vector2(716.0, 252.0), "右组弹簧销")
	if _room.targets.has("lid"):
		_target_ring(LID_CRANK)
		_tag(Vector2(410.0, 560.0), "箱盖绞盘")
	if _room.targets.has("lock"):
		_target_ring(LOCK)
		_tag(Vector2(424.0, 492.0), "锁扣")
	if _room.targets.has("hatch"):
		_target_ring(HATCH)
		_tag(Vector2(776.0, 414.0), "舱门拉杆")
	if _room.targets.has("core"):
		_draw_core_warning()


func _draw_core_warning() -> void:
	var pulse := 0.5 + 0.5 * sin(_room.elapsed * 3.2)
	var center := Vector2(CORE_X, _room.core_y)
	var radius := 62.0
	for i in 20:
		if i % 2 == 0:
			var a0 := float(i) / 20.0 * TAU
			var a1 := float(i + 1) / 20.0 * TAU
			draw_arc(center, radius, a0, a1, 3, Color(0.88, 0.34, 0.22, 0.40 + 0.22 * pulse), 1.6, true)
	draw_rect(Rect2(center.x - 52.0, center.y - 58.0, 104.0, 15.0), Color(0.18, 0.07, 0.05, 0.72))
	_text(Vector2(center.x - 47.0, center.y - 47.0), "磁芯体 · 勿碰", 9, Color(1.0, 0.66, 0.48, 0.75 + 0.2 * pulse))


func _target_ring(position: Vector2) -> void:
	draw_arc(position, 12.0, 0.0, TAU, 28, Color(0.96, 0.78, 0.42, 0.62), 1.4, true)
	var glint := 0.5 + 0.5 * sin(_room.elapsed * 2.6)
	draw_circle(position + Vector2(7.0, -7.0), 1.6, Color(1.0, 0.90, 0.64, 0.55 + 0.30 * glint))


func _tag(position: Vector2, text: String) -> void:
	var font_size := 11
	var width := float(text.length() * font_size + 8)
	draw_rect(Rect2(position.x - 3.0, position.y - float(font_size), width, float(font_size) + 6.0),
		Color(0.08, 0.08, 0.06, 0.68))
	_text(position, text, font_size, Color("e6cfa2"))


func _draw_sling() -> void:
	var fork_left := Vector2(224.0, 430.0)
	var fork_right := Vector2(276.0, 432.0)
	var cup := _pull if _state == ShotState.AIMING else POUCH
	_draw_ellipse_shadow(Vector2(250.0, 614.0), Vector2(38.0, 6.0))
	draw_texture_rect(ART_LAUNCHER_STAND, Rect2(216.0, 423.0, 68.0, 190.0), false)
	draw_polyline(PackedVector2Array([fork_left, cup, fork_right]), Color("703c2a"), 5.0, true)
	if _state == ShotState.READY or _state == ShotState.AIMING:
		_draw_bearing(cup)


func _draw_effects() -> void:
	if _room.flash > 0.01:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.82, 0.12, 0.05, 0.15 * _room.flash))
		if _room.core_hit:
			var center := Vector2(CORE_X, _room.core_y)
			for i in 7:
				var a := float(i) * TAU / 7.0 + _room.elapsed * 2.0
				draw_line(center, center + Vector2.from_angle(a) * (20.0 + 16.0 * _room.flash),
					Color(1.0, 0.58, 0.22, 0.55 * _room.flash), 1.6)
			draw_line(center + Vector2(-24.0, -18.0), center + Vector2(22.0, 20.0),
				Color(0.95, 0.34, 0.20, _room.flash), 2.4)
			draw_line(center + Vector2(24.0, -18.0), center + Vector2(-20.0, 20.0),
				Color(0.95, 0.34, 0.20, _room.flash), 2.0)
	if _room.jolt > 0.02:
		for i in 4:
			var p := Vector2(610.0 + float(i) * 28.0, 598.0)
			draw_circle(p + Vector2(0.0, -_room.jolt * 12.0), 3.0 + float(i), Color(0.52, 0.46, 0.36, 0.16 * _room.jolt))
	if _room.damaged:
		# 跟着磁芯走：悬着时在芯体左侧，落底后落到箱口下方
		_text(Vector2(CORE_X - 78.0, _room.core_y + 32.0), "芯体报废", 14,
			Color(0.95, 0.40, 0.26, 0.85))
	if _room.hatch_closed and _room.lid_locked:
		# 螺旋桨的气流与排烟
		var base := Vector2(1264.0, 452.0)
		for i in 3:
			var drift := fmod(_room.prop_t * 60.0 + float(i) * 24.0, 70.0)
			draw_circle(base + Vector2(drift, -4.0 - drift * 0.08), 3.0 + drift * 0.10,
				Color(0.72, 0.70, 0.62, 0.055 * (1.0 - drift / 70.0)))


func _draw_ellipse_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in 24:
		points.append(center + Vector2.from_angle(float(step) / 24.0 * TAU) * radius)
	draw_colored_polygon(points, Color(0.10, 0.09, 0.06, 0.24))


func _draw_bearing(center: Vector2) -> void:
	draw_texture_rect(ART_BEARING, Rect2(center - Vector2.ONE * Room.PROJECTILE_R, Vector2.ONE * Room.PROJECTILE_R * 2.0), false)


func _text(pos: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
