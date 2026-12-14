extends Node2D

const Piece := preload("piece.gd")
const Rocket := preload("rocket.gd")
const ANCHOR := Vector2(171, 477)
const FLOOR_Y := 620.0
const MAX_PULL := 124.0
const LAUNCH_SPEED := 1390.0
const INK := Color("4b3029")
const VERMILION := Color("a2321d")
const SHOTS := 5
const BLAST_RADIUS := 184.0
const BURN_TIME := 1.45
const SPREAD_DELAY := 0.16

var pieces: Array[Piece] = []
var targets_total := 0
var targets_left := 0
var shots_left := SHOTS
var armed := Rocket.Power.NORMAL
var used := {}
var aiming := false
var pull := Vector2.ZERO
var finished := false
var flying := false
var rocket: Rocket
var flight_time := 0.0
var quiet_time := 0.0
var fire_front: Array[Dictionary] = []
var gusts := RandomNumberGenerator.new()
var wind := 0.0
var shot_number := 0
var skill_missed := false

@onready var result: C1958MissionResult = $Hud/Result

func _ready() -> void:
	$Hud/Fire.pressed.connect(select_module.bind(Rocket.Power.FIRE))
	$Hud/Blast.pressed.connect(select_module.bind(Rocket.Power.BLAST))
	$Hud/Restart.pressed.connect(retry)
	$Hud/Desk.pressed.connect(leave)
	result.retry_requested.connect(retry)
	result.desk_requested.connect(leave)
	get_viewport().size_changed.connect(_center_board)
	# 标题字体子集不全时整行改用同一种字体，避免中间混入不同字形。
	var brush := C1958Fonts.calligraphy()
	for ch in $Hud/Title.text:
		if not brush.has_char(ch.unicode_at(0)):
			$Hud/Title.add_theme_font_override("font", C1958Fonts.body())
			$Hud/Title.add_theme_constant_override("outline_size", 2)
			$Hud/Title.add_theme_color_override("font_outline_color", INK)
			break
	_center_board()
	_build()
	targets_total = targets_left
	_refresh()

func _center_board() -> void:
	position = ((get_viewport_rect().size - Vector2(1280,720))*0.5).round()
	$Hud.offset = position

func _build() -> void:
	# 前哨、主楼、高台和末楼。铆接钢座留出隔火带，木楼由真实的梁柱支撑。
	_tower(472, 146, 17, [76, 72])
	_beam(572, FLOOR_Y, 17, 103, "steel")
	_plinth(731, 246, 96)
	var base := 508.0
	for x in [632,830]:
		_beam(x,base,17,86)
	# 两块牌边缘相接，即使先爆破拆了木架，也可以直接点燃其中一块。
	for x in [709,753]:
		_add(C1958Levels.circle_on(x,base,22), true)
	_beam(731,524,236,16)
	_beam(731,422,245,15)
	for x in [639,731,823]:
		_beam(x,407,15,84)
	for x in [685,777]:
		_add(C1958Levels.circle_on(x,407,18))
	_beam(731,323,224,15)
	_storey(731,308,148,73)
	_beam(878,FLOOR_Y,18,133,"steel")
	_tower(968,150,58,[78,78,73])
	_beam(1060,FLOOR_Y,16,92,"steel")
	_tower(1149,137,16,[81,67])

func _tower(x: float, width: float, height: float, levels: Array) -> void:
	_plinth(x,width+6,height)
	var base := FLOOR_Y-height
	_beam(x,base,width,12)
	base -= 12
	for i in levels.size():
		# 侧楼夹一层可随木柱倒下的钢梁，受力不碎，火也过不去。
		var firebreak := (levels.size()==2 and i==0) or (levels.size()==3 and i==1)
		_storey(x,base,width,levels[i],firebreak)
		base -= levels[i]+(23 if firebreak else 14)
		width -= 13

func _plinth(x: float, width: float, height: float) -> void:
	if height > 36:
		for side in [-1,1]:
			_beam(x+side*(width/2-24),FLOOR_Y,22,height-17,"steel")
		_beam(x,FLOOR_Y-height+17,width,17,"steel")
	else:
		_beam(x,FLOOR_Y,width,height,"steel")

func _storey(x: float, base: float, width: float, h: float, firebreak := false) -> void:
	for side in [-1,1]:
		_beam(x+side*(width/2-16),base,15,h)
	if firebreak:
		_beam(x,base-h,width,12,"steel")
		var crossbar := pieces.back() as Piece
		crossbar.freeze = false
		crossbar.mass_value = width * 0.008
		crossbar.mass = crossbar.mass_value
		_beam(x,base-h-12,width-10,11)
	else:
		_beam(x,base-h,width,14)
	_add(C1958Levels.circle_on(x,base,18))

func _beam(x: float, base: float, width: float, h: float, kind := "wood") -> void:
	_add(C1958Levels.box_on(x,base,width,h,kind))

func _add(data: Dictionary, devil := false) -> void:
	var body := Piece.new()
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	body.add_child(shape)
	add_child(body)
	body.setup(data, devil)
	if body.material_id == "target":
		targets_left += 1
	body.destroyed.connect(_broken)
	pieces.append(body)

func _broken(hit: Dictionary) -> void:
	if hit.material == "target":
		targets_left -= 1
		_refresh()
	if not finished:
		$Effects.chips(to_local(hit.position),hit.material=="target")

func select_module(choice: Rocket.Power) -> void:
	if finished or flying or used.has(choice):
		return
	armed = Rocket.Power.NORMAL if choice == armed else choice
	Sfx.click()
	_refresh()

func _refresh() -> void:
	$Hud/Turns.update_turn(shot_number, flying)
	$Hud/Fire.set_state(used.has(Rocket.Power.FIRE), armed == Rocket.Power.FIRE, flying or finished)
	$Hud/Blast.set_state(used.has(Rocket.Power.BLAST), armed == Rocket.Power.BLAST, flying or finished)
	$Hud/Status.text = "发射机会  %d / %d      ·      余靶  %d / %d" % [shots_left,SHOTS,targets_left,targets_total]
	if skill_missed:
		$Hud/Hint.text = "技能未覆盖双靶，点「重新布置」再试"
	elif armed == Rocket.Power.FIRE:
		$Hud/Hint.text = "点燃相连的木架和靶牌，钢梁隔火"
	elif armed == Rocket.Power.BLAST:
		$Hud/Hint.text = "击中后爆破，摧毁范围内的木架和靶牌"
	elif _devils_left():
		$Hud/Hint.text = "魔鬼靶只受技能伤害，每招减两格"
	else:
		$Hud/Hint.text = "魔鬼靶已清除，击倒剩下的圆靶"
	$Hud/Forecast.text = "技能已用完" if used.size()==2 else "每招限用一次"
	if not flying and shot_number+1 in [2,4]:
		$Hud/Forecast.text = "下一发有风"
	if shot_number > 0 and shot_number%2 == 0 and flying:
		$Hud/Forecast.text = "顺风" if wind > 0 else "逆风"
	if shot_number >= 4 and not flying:
		$Hud/Forecast.text = "风已停"
	queue_redraw()

func _devils_left() -> bool:
	for piece in pieces:
		if piece.devil and piece.is_alive():
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: select_module(Rocket.Power.FIRE)
			KEY_2: select_module(Rocket.Power.BLAST)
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
	shot_number += 1
	wind = 0.0
	$Effects.clear_gust()
	if shot_number in [2,4]:
		wind = gusts.randf_range(205.0,325.0) * (-1 if gusts.randi_range(0,1) == 0 else 1)
		$Effects.gust(wind, shot_number)
	rocket = Rocket.new()
	add_child(rocket)
	rocket.prepare(spawn,velocity,armed,wind)
	rocket.hit.connect(_contact)
	if armed != Rocket.Power.NORMAL:
		used[armed] = true
	armed = Rocket.Power.NORMAL
	shots_left -= 1
	flying = true
	flight_time = 0.0
	quiet_time = 0.0
	Sfx.play("launch")
	_refresh()

func _contact(info: Dictionary) -> void:
	if finished or not flying:
		return
	if rocket.skill == Rocket.Power.NORMAL:
		if info.speed > 110:
			Sfx.hit(info.speed)
		return
	var point := to_local(info.point)
	if rocket.skill == Rocket.Power.BLAST:
		$Effects.detonate(point,BLAST_RADIUS)
		Sfx.play("break_stone")
		for body in pieces:
			if body.is_alive() and not body.is_indestructible() and body.edge_distance(point) <= BLAST_RADIUS:
				body.scorch(2 if body.devil else body.max_hp)
	else:
		var seed_piece := info.body as Piece
		if seed_piece and seed_piece.is_alive() and not seed_piece.is_indestructible():
			_ignite(seed_piece)
			Sfx.play("paper")
		else:
			$Effects.chips(point,false)
			Sfx.play("impact")

# 从接触瞬间的相邻关系逐层传播。倒下的梁不会临时把隔火带两边接通。
func _ignite(start: Piece) -> void:
	var queue: Array[Piece] = [start]
	var depths := {start: 0}
	while not queue.is_empty():
		var current: Piece = queue.pop_front()
		var depth: int = depths[current]
		fire_front.append({"body":current,"age":-depth*SPREAD_DELAY,"ticks":0})
		for other in pieces:
			if depths.has(other) or not other.is_alive() or other.is_indestructible():
				continue
			if current.touches(other):
				depths[other] = depth+1
				queue.append(other)

func _burn(delta: float) -> void:
	for i in range(fire_front.size()-1,-1,-1):
		var ember := fire_front[i]
		var body: Piece = ember.body
		ember.age += delta
		if ember.age < 0:
			continue
		body.burn = minf(1.0,ember.age/BURN_TIME)
		var ticks := floori(body.burn * 2) if body.devil else floori(body.burn * 6)
		if ticks > ember.ticks:
			body.scorch(1.0 if body.devil else body.max_hp/6.0+0.1)
			ember.ticks = ticks
		if body.burn >= 1.0 or not body.is_alive():
			fire_front.remove_at(i)

func _physics_process(delta: float) -> void:
	if finished or not flying:
		return
	flight_time += delta
	_burn(delta)
	var moving := false
	var on_field := rocket.position.x > -60 and rocket.position.x < 1340 and rocket.position.y < 700
	if on_field and rocket.visible and flight_time < 3.6:
		moving = rocket.airborne or rocket.linear_velocity.length() > 34
	for body in pieces:
		if not body.is_alive():
			continue
		if body.flash > 0:
			body.flash -= delta
			body.queue_redraw()
		if body.position.y > 720 or body.position.x > 1285 or body.position.x < -15:
			body.destroy_block(false)
		elif body.linear_velocity.length() > 26:
			moving = true
	if not fire_front.is_empty():
		quiet_time = 0.0
		return
	quiet_time = 0.0 if moving else quiet_time+delta
	if quiet_time < 0.42 and flight_time < 6.5 and (targets_left > 0 or flight_time < 1.3):
		return
	if rocket.skill != Rocket.Power.NORMAL:
		for body in pieces:
			if body.devil and body.is_alive() and (body.hp == body.max_hp or used.size() == 2):
				skill_missed = true
	rocket.queue_free()
	rocket = null
	flying = false
	if shots_left == 0 or targets_left == 0:
		_conclude(targets_left == 0)
	else:
		_refresh()

func _conclude(won: bool) -> void:
	finished = true
	$Hud/Restart.disabled = true
	$Hud/Desk.disabled = true
	_refresh()
	Sfx.play("win" if won else "lose")
	var outcome := Game.finish_mission(self,won)
	outcome.merge({"won":won,"scored":false},true)
	result.show_result(outcome)
	if not won:
		result.note.text = "魔鬼靶需要燃烧和爆破各命中一次。" if _devils_left() else "还有 %d 枚圆靶，试试先拆掉底层木柱。" % targets_left
		result.note.show()

func retry() -> void:
	if not Game.restart_mission(self):
		get_tree().reload_current_scene()

func leave() -> void:
	if Game.level_id > 0:
		Game.leave_mission(self)
	else:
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
	if aiming and v.length() > 110:
		_draw_guide(pouch,v)
		var readout := "%d%%   %d°" % [roundi(100*pull.length()/MAX_PULL),roundi(-rad_to_deg(v.angle()))]
		draw_string(C1958Fonts.body(),ANCHOR+Vector2(45,69),readout,HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)
	Rocket.draw_model(self,pouch,v.angle() if aiming else -0.20,armed)

func _draw_guide(start: Vector2, velocity: Vector2) -> void:
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity")) * C1958Constants.GRAVITY_SCALE
	for i in range(1,17):
		var t := i * 0.026
		var p := start + velocity*t + Vector2.DOWN * gravity*t*t*0.5
		if p.y >= FLOOR_Y:
			break
		draw_circle(p, 3.7-i*0.10, Color(VERMILION,1.0-i*0.035),true,-1,true)
