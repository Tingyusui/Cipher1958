extends Node2D

const Rocket := preload("rocket.gd")
const ANCHOR := Vector2(178, 482)
const FLOOR_Y := 620.0
const MAX_PULL := 124.0
const LAUNCH_SPEED := 1390.0
const SPLIT_ANGLE := 0.094
const INK := Color("503c2e")
const VERMILION := Color("a14032")
const SHOTS := 5

enum Module { PLAIN, LARGE, SPLIT }
enum Stage { FRONT, BACK }

var stage := Stage.FRONT
var armed := Module.PLAIN
var used := {}
var shots_left := SHOTS
var targets_left := 0
var targets_total := 0
var aiming := false
var flying := false
var finished := false
var pull := Vector2.ZERO
var flight_time := 0.0
var quiet_time := 0.0
var pieces: Array[C1958Block] = []
var rockets: Array[C1958Projectile] = []

@onready var result: C1958MissionResult = $Hud/Result
@onready var result_button: Button = result.get_node("%RetryButton")

func _ready() -> void:
	$Field.z_index = -2
	$Ground.position = Vector2(640, FLOOR_Y + 45)
	$Hud/Large.pressed.connect(select_module.bind(Module.LARGE))
	$Hud/Split.pressed.connect(select_module.bind(Module.SPLIT))
	$Hud/Restart.pressed.connect(retry)
	$Hud/Desk.pressed.connect(leave)
	result.retry_requested.connect(_result_action)
	result.desk_requested.connect(leave)
	# 编辑器单场预览允许直接比较两种布置，正式书桌按顺序完成两场。
	$Hud/Preview.visible = OS.has_feature("editor") and (
		Game.level_id == 0 or "--mission=flyto/twin-echo" in OS.get_cmdline_user_args()
	)
	$Hud/Preview.pressed.connect(_switch_preview)
	# 标题字体子集不全时整行改用同一种字体，避免中间混入不同字形。
	var brush := C1958Fonts.calligraphy()
	for ch in $Hud/Title.text:
		if not brush.has_char(ch.unicode_at(0)):
			$Hud/Title.add_theme_font_override("font", C1958Fonts.body())
			$Hud/Title.add_theme_constant_override("outline_size", 2)
			$Hud/Title.add_theme_color_override("font_outline_color", INK)
			break
	get_viewport().size_changed.connect(_center_board)
	_center_board()
	_start_stage(Stage.FRONT)

func _center_board() -> void:
	position = ((get_viewport_rect().size - Vector2(1280, 720)) * 0.5).round()
	$Hud.offset = position

func _start_stage(next: Stage) -> void:
	for node in pieces + rockets:
		remove_child(node)
		node.queue_free()
	pieces.clear()
	rockets.clear()
	stage = next
	shots_left = SHOTS
	targets_left = 0
	finished = false
	flying = false
	used.clear()
	armed = Module.PLAIN
	_cancel_aim()
	result.hide()
	$Hud/Restart.disabled = false
	$Hud/Preview.disabled = false
	$Hud/Desk.disabled = false
	$Hud/StageName.text = "前场" if stage == Stage.FRONT else "后场"
	$Hud/Preview.text = "试玩后场" if stage == Stage.FRONT else "试玩前场"
	_build_frames()
	targets_total = targets_left
	_refresh()

func _switch_preview() -> void:
	_start_stage(Stage.BACK if stage == Stage.FRONT else Stage.FRONT)

func _build_frames() -> void:
	# 同一套物理和附件规则，只更换塔的位置、各层高度和钢挡板。
	if stage == Stage.FRONT:
		_tower(535, 142, 14, [76, 68])
		_divider(660, 120)
		_tower(802, 154, 18, [100, 86])
		_divider(944, 147)
		_tower(1098, 162, 38, [85, 74])
	else:
		_tower(480, 124, 12, [78, 72])
		_divider(583, 110)
		_tower(690, 138, 23, [77])
		_tower(895, 136, 48, [84, 85])
		_divider(1008, 140)
		_tower(1133, 150, 18, [96, 82])

func _tower(x: float, width: float, footing: float, heights: Array) -> void:
	_beam(x, FLOOR_Y, width + 8, footing, "steel")
	var base := FLOOR_Y - footing
	for height in heights:
		var span := width * 0.5 - 16
		_beam(x - span, base, 14, height)
		_beam(x + span, base, 14, height)
		_add_piece(C1958Levels.circle_on(x, base, 19))
		targets_left += 1
		base -= height
		_beam(x, base, width, 13)
		base -= 13
		width -= 12

func _divider(x: float, height: float) -> void:
	_beam(x, FLOOR_Y, 18, height, "steel")

func _beam(x: float, base: float, w: float, h: float, material: String = "wood") -> void:
	_add_piece(C1958Levels.box_on(x, base, w, h, material))

func _add_piece(definition: Dictionary) -> void:
	var body := C1958Block.new()
	var collider := CollisionShape2D.new()
	collider.name = "CollisionShape2D"
	body.add_child(collider)
	add_child(body)
	body.configure(definition)
	if body.material_id == "steel":
		body.freeze = true
	else:
		body.max_hp = 245 if body.material_id == "wood" else 250
		body.hp = body.max_hp
	body.destroyed.connect(_piece_broken)
	pieces.append(body)

func _piece_broken(hit: Dictionary) -> void:
	if finished:
		return
	if hit.material == "target":
		targets_left -= 1
	Sfx.destroyed(hit.material)
	_refresh()

func select_module(choice: Module) -> void:
	if finished or flying or used.has(choice):
		return
	# 发射前可以改选或再点一次取消。只有松手成功发射才扣除次数。
	armed = Module.PLAIN if choice == armed else choice
	Sfx.click()
	_refresh()

func _refresh() -> void:
	$Hud/Turns.update_turn(SHOTS - shots_left, flying)
	$Hud/Status.text = "发射机会  %d / %d      ·      余靶  %d / %d" % [
		shots_left, SHOTS, targets_left, targets_total
	]
	$Hud/Large.set_state(used.has(Module.LARGE), armed == Module.LARGE, flying or finished)
	$Hud/Split.set_state(used.has(Module.SPLIT), armed == Module.SPLIT, flying or finished)
	if armed == Module.LARGE:
		$Hud/Hint.text = "放大弹丸，击破木架"
	elif armed == Module.SPLIT:
		$Hud/Hint.text = "弹丸一分为二，上下分开飞行"
	else:
		$Hud/Hint.text = "打碎木架，清除全部圆靶"
	if used.size() == 2:
		$Hud/Uses.text = "技能已用完"
	elif used.size() == 1:
		$Hud/Uses.text = "分裂还可用一次" if used.has(Module.LARGE) else "放大还可用一次"
	else:
		$Hud/Uses.text = "每招限用一次"
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: select_module(Module.LARGE)
			KEY_2: select_module(Module.SPLIT)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var point := make_input_local(event).position as Vector2
		if not flying and point.distance_to(ANCHOR) <= 62:
			aiming = true
			_set_pull(point)
			get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not aiming:
		return
	if event is InputEventMouseMotion:
		_set_pull(make_input_local(event).position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_set_pull(make_input_local(event).position)
		release()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_cancel_aim()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and aiming:
		_cancel_aim()

func _cancel_aim() -> void:
	aiming = false
	pull = Vector2.ZERO
	queue_redraw()

func _set_pull(point: Vector2) -> void:
	pull = (ANCHOR - point).limit_length(MAX_PULL)
	pull.x = maxf(0, pull.x)
	queue_redraw()

func release() -> void:
	if not aiming or finished or flying or shots_left < 1:
		return
	var velocity := pull * (LAUNCH_SPEED / MAX_PULL)
	var spawn := ANCHOR - pull
	_cancel_aim()
	if velocity.x < 55 or velocity.length() < 110:
		return
	if armed == Module.SPLIT:
		_spawn_rocket(spawn, velocity.rotated(-SPLIT_ANGLE), 0.74)
		_spawn_rocket(spawn, velocity.rotated(SPLIT_ANGLE), 0.74)
	else:
		_spawn_rocket(spawn, velocity, 1.75 if armed == Module.LARGE else 1.0)
	if armed != Module.PLAIN:
		used[armed] = true
	armed = Module.PLAIN
	shots_left -= 1
	flying = true
	flight_time = 0.0
	quiet_time = 0.0
	Sfx.play("launch")
	_refresh()

func _spawn_rocket(spawn: Vector2, velocity: Vector2, factor: float) -> void:
	var shot := Rocket.new()
	add_child(shot)
	shot.prepare(spawn, velocity, factor)
	rockets.append(shot)

func _physics_process(delta: float) -> void:
	if finished:
		return
	if targets_left == 0:
		_conclude(true)
		return
	if not flying:
		return
	flight_time += delta
	var moving := false
	for shot in rockets:
		var on_field := shot.position.x > -60 and shot.position.x < 1340 and shot.position.y < 700
		if on_field and shot.linear_velocity.length() > 32 and flight_time < 4.0:
			moving = true
	for body in pieces:
		if not body.is_alive():
			continue
		if body.position.y > 740 or body.position.x > 1380 or body.position.x < -100:
			body.destroy_block(false)
		elif body.linear_velocity.length() > 24:
			moving = true
	quiet_time = 0.0 if moving else quiet_time + delta
	if quiet_time > 0.42 or flight_time > 7.0:
		for shot in rockets:
			shot.queue_free()
		rockets.clear()
		flying = false
		if targets_left == 0 or shots_left == 0:
			_conclude(targets_left == 0)
		else:
			_refresh()

func _conclude(won: bool) -> void:
	finished = true
	flying = false
	aiming = false
	$Hud/Restart.disabled = true
	$Hud/Preview.disabled = true
	$Hud/Desk.disabled = true
	_refresh()
	Sfx.play("win" if won else "lose")
	var completed := won and stage == Stage.BACK
	var outcome := Game.finish_mission(self, true) if completed else {}
	outcome.merge({"won": won, "scored": false}, true)
	result.show_result(outcome)
	result_button.text = "再来一次"
	if not won:
		result.note.text = "还有 %d 枚靶牌，重试本场即可。" % targets_left
		result.note.show()
	elif stage == Stage.FRONT:
		result.title.text = "前场完成"
		result.note.text = "后场有七枚靶牌，五次机会与两枚附件已备齐。"
		result.note.show()
		result_button.text = "前往后场"

func _result_action() -> void:
	if targets_left > 0:
		retry()
	elif stage == Stage.FRONT:
		_start_stage(Stage.BACK)
	elif not Game.restart_mission(self):
		_start_stage(Stage.FRONT)

func retry() -> void:
	_start_stage(stage)

func leave() -> void:
	if finished and targets_left > 0:
		Game.finish_mission(self, false)
	Game.goto("menu")

func _draw() -> void:
	var pouch := ANCHOR - pull
	var fork := ANCHOR + Vector2(0,43)
	draw_line(Vector2(ANCHOR.x,FLOOR_Y),fork,INK,20,true)
	draw_line(Vector2(ANCHOR.x-3,FLOOR_Y),fork,Color("a26538"),9,true)
	for side in [-1,1]:
		var tip := ANCHOR+Vector2(side*25,-4)
		draw_line(fork,tip,INK,16,true)
		draw_line(fork,tip,Color("aa703c"),9,true)
		draw_circle(tip,9,INK,true,-1,true)
		draw_circle(tip,5,Color("eda94b"),true,-1,true)
		draw_line(tip,pouch,INK,5,true)
	for i in 5:
		draw_line(fork+Vector2(-12,6+i*4),fork+Vector2(12,3+i*4),Color("ecba72"),2.5,true)
	if finished or flying:
		return
	var v := pull * (LAUNCH_SPEED / MAX_PULL)
	var r := 28.0 if armed == Module.LARGE else 16.0
	if aiming and v.length() > 110:
		if armed == Module.SPLIT:
			_draw_guide(pouch,v.rotated(-SPLIT_ANGLE))
			_draw_guide(pouch,v.rotated(SPLIT_ANGLE))
		else:
			_draw_guide(pouch,v)
		var readout := "%d%%   %d°" % [roundi(100*pull.length()/MAX_PULL),roundi(-rad_to_deg(v.angle()))]
		draw_string(C1958Fonts.body(),ANCHOR+Vector2(40,69),readout,HORIZONTAL_ALIGNMENT_LEFT,-1,20,INK)
	var tint := Rocket.LARGE if armed == Module.LARGE else (Rocket.SPLIT if armed == Module.SPLIT else Rocket.PLAIN)
	Rocket.draw_model(self, pouch, v.angle() if aiming else -0.20, r, tint)

func _draw_guide(start: Vector2, velocity: Vector2) -> void:
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity")) * C1958Constants.GRAVITY_SCALE
	for i in range(1,17):
		var t := i * 0.026
		var p := start + velocity*t + Vector2.DOWN * gravity*t*t*0.5
		if p.y >= FLOOR_Y:
			break
		draw_circle(p, 3.7-i*0.10, Color(VERMILION,1.0-i*0.035),true,-1,true)
