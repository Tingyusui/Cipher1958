extends Node2D

const Piece := preload("piece.gd")
const Rocket := preload("rocket.gd")
const ANCHOR := Vector2(171,477)
const FLOOR_Y := 620.0
const MAX_PULL := 124.0
const LAUNCH_SPEED := 1560.0
const SHOTS := 5
const FREEZE_SECONDS := 10.0
const FLIGHT_SPEED := 1.20
const FASTER := 1.18
const INK := Color("4b3029")
const ORBITS := [
	[Vector2(572,226), Vector2(139,59), 2.7, 0.95],
	[Vector2(999,233), Vector2(155,54), 0.45, -0.84]
]

var devils: Array[Piece] = []
var rounds: Array[Piece] = []
var nests: Array[Vector2] = []
var armed := Rocket.Power.NORMAL
var charges := {Rocket.Power.SHOCK: 2, Rocket.Power.FROST: 1}
var shot_number := 0
var freeze_left := 0.0
var multiplied := false
var flying := false
var finished := false
var aiming := false
var pull := Vector2.ZERO
var previous_pull := Vector2.ZERO
var rocket: Rocket
var cooldown := 0.0
var feedback := ""
var feedback_time := 0.0
var guide := PackedVector2Array()
var guide_dirty := false
var probe := PhysicsShapeQueryParameters2D.new()

@onready var result: C1958MissionResult = $Hud/Result

func _ready() -> void:
	$Hud/Shock.pressed.connect(select_module.bind(Rocket.Power.SHOCK))
	$Hud/Frost.pressed.connect(select_module.bind(Rocket.Power.FROST))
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
	var tip := CircleShape2D.new()
	tip.radius = Rocket.RADIUS
	probe.shape = tip
	# 只预判静止的结构和靶牌，飞靶的位置需要玩家自己判断。
	probe.collision_mask = C1958Constants.LAYER_TERRAIN
	_center_board()
	_build()
	_refresh()

func _center_board() -> void:
	position = ((get_viewport_rect().size - Vector2(1280,720))*0.5).round()
	$Hud.offset = position
	guide_dirty = true

func _build() -> void:
	# 钢框独立承重。近楼左侧留窄窗，后排两楼之间留天井。
	_beam(391,605,254,15)
	_beam(390,542,255,15)
	_beam(390,437,255,15)
	_beam(388,359,95,15)
	_beam(483,359,71,15,true)
	_beam(554,359,94,15)
	_beam(398,452,18,12)
	_beam(398,516,18,26)
	_beam(616,452,20,90)
	_gallery(396,636,374,437,3)
	_gallery(396,636,557,605,3)
	_devil(Vector2(553,504))

	_beam(650,605,260,15)
	_beam(648,526,264,15)
	_beam(651,444,263,15)
	_beam(646,370,96,16)
	_beam(742,370,76,16,true)
	_beam(818,370,102,16)
	_gallery(656,905,386,444,3)
	_gallery(656,905,459,526,3)
	_gallery(656,905,541,605,3)

	_beam(902,489,216,17)
	_beam(902,605,207,15)
	_gallery(906,1108,506,605,2)
	_beam(904,386,16,103)
	_beam(920,393,25,14)
	_devil(Vector2(1034,451))
	_beam(1090,340,147,15)
	_beam(1094,430,142,15)
	_beam(1094,519,142,15)
	_beam(1090,605,147,15)
	_gallery(1100,1229,355,430,1)
	_gallery(1100,1229,445,519,1)
	_gallery(1100,1229,534,605,1)

	# 20 个隔间中先放 8 枚；后续只在没有被占过的隔间添靶。
	for index in [18,16,14,9,7,4,2,0]:
		_round(nests.pop_at(index),false)
	for orbit in ORBITS:
		var flyer := _piece(orbit[0], Piece.Kind.WINGED, Vector2(48,48))
		flyer.start_orbit(orbit[1], orbit[2], orbit[3] * FLIGHT_SPEED)
		devils.append(flyer)

func _gallery(left: float, right: float, top: float, bottom: float, count: int) -> void:
	var gap := (right-left-14)/count
	for index in count+1:
		var x := left+index*gap
		_beam(x,top,14,bottom-top,index>0 and index<count)
		if index<count:
			var center := x+7+gap/2
			nests.append(Vector2(center,bottom-18))
			if bottom-top>65:
				_beam(x+14,top,gap-14,11,true)

func _piece(at: Vector2, kind: Piece.Kind, size: Vector2) -> Piece:
	var piece := Piece.new()
	add_child(piece)
	piece.place(at,kind,size)
	return piece

func _beam(x: float,y: float,w: float,h: float,wood := false) -> void:
	_piece(Vector2(x+w/2,y+h/2), Piece.Kind.WOOD if wood else Piece.Kind.STEEL, Vector2(w,h))

func _devil(at: Vector2) -> void:
	devils.append(_piece(at,Piece.Kind.DEVIL,Vector2(44,44)))

func _round(at: Vector2, fresh: bool) -> void:
	var target := _piece(at,Piece.Kind.ROUND,Vector2(34,34))
	if fresh:
		target.growth = 0.68
	rounds.append(target)

func _live(group: Array[Piece]) -> int:
	var count := 0
	for target in group:
		if target.hp > 0:
			count += 1
	return count

func _has_flyers() -> bool:
	for target in devils:
		if target.kind == Piece.Kind.WINGED and target.hp > 0:
			return true
	return false

func select_module(choice: Rocket.Power) -> void:
	if finished or flying or charges.get(choice,0) == 0:
		return
	armed = Rocket.Power.NORMAL if choice == armed else choice
	guide_dirty = true
	feedback_time = 0
	Sfx.click()
	_refresh()

func _refresh() -> void:
	$Hud/Turns.update_turn(shot_number,flying)
	$Hud/Shock.set_state(charges[Rocket.Power.SHOCK],armed == Rocket.Power.SHOCK,flying or finished)
	$Hud/Frost.set_state(charges[Rocket.Power.FROST],armed == Rocket.Power.FROST,flying or finished)
	$Hud/Status.text = "发射  %d / %d    ·    恶魔靶  %d    圆靶  %d" % [
		SHOTS-shot_number,SHOTS,_live(devils),_live(rounds)]
	if armed == Rocket.Power.SHOCK:
		$Hud/Hint.text = "命中飞靶，所有恶魔扣一格并清空圆靶"
	elif armed == Rocket.Power.FROST:
		$Hud/Hint.text = "命中飞靶，双双扣一格并冻结十秒"
	elif freeze_left > 0:
		$Hud/Hint.text = "空心圆标记了上次松手的位置"
	elif _live(devils)==0:
		$Hud/Hint.text = "击中剩下的圆靶"
	elif _live(rounds)==0 and charges[Rocket.Power.SHOCK]==0:
		$Hud/Hint.text = "留意近楼的侧窗和远楼的天井"
	else:
		$Hud/Hint.text = "电击和冻结都要命中飞靶才能触发"
	_feedback()
	queue_redraw()

func _feedback() -> void:
	if freeze_left > 0:
		$Hud/Feedback.text = "飞靶冻结中   %.1f 秒" % maxf(freeze_left,0.1)
	elif feedback_time > 0:
		$Hud/Feedback.text = feedback
	elif armed != Rocket.Power.NORMAL:
		$Hud/Feedback.text = "再次点击取消"
	else:
		$Hud/Feedback.text = "电击剩 %d 次    冻结剩 %d 次" % [charges[Rocket.Power.SHOCK],charges[Rocket.Power.FROST]]

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: select_module(Rocket.Power.SHOCK)
			KEY_2: select_module(Rocket.Power.FROST)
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
	guide.clear()
	queue_redraw()

func _set_pull(point: Vector2) -> void:
	pull = (ANCHOR - point).limit_length(MAX_PULL)
	pull.x = maxf(0, pull.x)
	guide_dirty = true
	queue_redraw()

func release() -> void:
	if not aiming or finished or flying or shot_number >= SHOTS:
		return
	var velocity := pull * (LAUNCH_SPEED / MAX_PULL)
	var spawn := ANCHOR - pull
	_cancel_aim()
	if velocity.x < 55 or velocity.length() < 110:
		return
	previous_pull = ANCHOR-spawn
	shot_number += 1
	rocket = Rocket.new()
	add_child(rocket)
	rocket.prepare(spawn,velocity,armed)
	if armed != Rocket.Power.NORMAL:
		charges[armed] -= 1
	armed = Rocket.Power.NORMAL
	flying = true
	feedback_time = 0
	Sfx.play("launch")
	_refresh()

func _physics_process(delta: float) -> void:
	if finished:
		return
	if aiming and guide_dirty:
		_trace()
	var thawing := freeze_left > 0 and freeze_left <= delta
	var updating := freeze_left > 0 or feedback_time > 0
	freeze_left = maxf(0,freeze_left-delta)
	feedback_time = maxf(0,feedback_time-delta)
	if thawing:
		_refresh()
	elif updating:
		_feedback()
	for target in devils:
		target.tick(delta,freeze_left>0,FASTER if multiplied else 1.0)
	for target in rounds:
		if target.growth > 0:
			target.tick(delta,false,1.0)
	if not flying:
		return
	if rocket:
		var contact := rocket.advance(delta)
		if contact:
			_impact(contact.get_collider() as Piece, to_local(contact.get_position()))
		elif rocket.position.x > 1305 or rocket.position.y > 650 or rocket.elapsed > 3.0:
			_impact(null,rocket.position)
		return
	cooldown -= delta
	if cooldown <= 0:
		_end_turn()

func _impact(hit: Piece, point: Vector2) -> void:
	var mode := rocket.skill
	if shot_number > 2:
		$Effects.banner = minf($Effects.banner,0.35)
	rocket.queue_free()
	rocket = null
	cooldown = 0.42
	feedback = ""
	# 三种结算互斥。被电链或冻结直接击中的恶魔也只扣一格。
	var hit_flyer := hit != null and hit.kind == Piece.Kind.WINGED
	if mode == Rocket.Power.SHOCK and hit_flyer:
		$Effects.discharge(hit,devils,rounds)
		for target in devils:
			target.strike()
		for target in rounds:
			target.strike()
		feedback = "电链贯通，圆靶清空"
		Sfx.play("break_glass")
		cooldown = 0.62
	elif mode == Rocket.Power.FROST and hit_flyer:
		freeze_left = FREEZE_SECONDS
		$Effects.frost(devils)
		for target in devils:
			if target.kind == Piece.Kind.WINGED:
				target.strike()
				target.tick(0,true,1.0)
		Sfx.play("open")
	elif mode == Rocket.Power.NORMAL and hit and hit.kind != Piece.Kind.STEEL:
		hit.strike()
		$Effects.impact(point,true)
		Sfx.play("break_wood" if hit.kind==Piece.Kind.WOOD else "target")
		if hit.is_devil():
			feedback = "命中恶魔靶，扣除一格"
	else:
		$Effects.impact(point,false)
		Sfx.play("impact")
		if mode == Rocket.Power.SHOCK:
			feedback = "电击需直接命中飞靶"
		elif mode == Rocket.Power.FROST:
			feedback = "冻结需直接命中飞靶"
	if hit_flyer and not _has_flyers():
		freeze_left = 0.0
	feedback_time = 1.7 if not feedback.is_empty() else 0.0
	_refresh()

func _end_turn() -> void:
	# 仅在第二发的碰撞和技能效果全部结算之后触发，不能让电链清掉新靶。
	if shot_number == 2 and not multiplied:
		multiplied = true
		var thawed := freeze_left > 0
		freeze_left = 0
		for target in devils:
			target.tick(0,false,FASTER)
		for at in nests:
			_round(at,true)
		$Effects.multiply(nests.size(),thawed,_has_flyers())
		feedback_time = 0
		Sfx.play("paper")
	flying = false
	if _live(devils)+_live(rounds)==0 or shot_number == SHOTS:
		_conclude(_live(devils)+_live(rounds)==0)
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
		result.note.text = "还剩 %d 只恶魔靶和 %d 枚圆靶。试试让电链贯通全场。" % [_live(devils),_live(rounds)]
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
	if previous_pull != Vector2.ZERO:
		draw_arc(ANCHOR-previous_pull,8,0,TAU,28,Color("fff3cdd0"),3.4,true)
		draw_arc(ANCHOR-previous_pull,8,0,TAU,28,Color("79401ee5"),1.65,true)
	var v := pull * (LAUNCH_SPEED / MAX_PULL)
	if aiming and v.length() > 110:
		_draw_guide()
		var readout := "%d%%   %d°" % [roundi(100*pull.length()/MAX_PULL),roundi(-rad_to_deg(v.angle()))]
		draw_string(C1958Fonts.body(),ANCHOR+Vector2(45,69),readout,HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)
	Rocket.draw_model(self,pouch,v.angle() if aiming else -0.20,armed)

func _trace() -> void:
	guide_dirty = false
	guide.clear()
	var velocity := pull * (LAUNCH_SPEED / MAX_PULL)
	if velocity.x < 55 or velocity.length() < 110:
		return
	var space := get_world_2d().direct_space_state
	var start := ANCHOR - pull
	var last := start
	# 普通弹多显示一段下落弧线，便于判断钢梁是否挡路。技能弹只显示初段。
	var steps := 46 if armed == Rocket.Power.NORMAL else 23
	for i in range(1,steps+1):
		var t := i * 0.026
		var point := start + velocity*t + Vector2.DOWN * Rocket.GRAVITY*t*t*0.5
		probe.transform = Transform2D(0.0,to_global(last))
		probe.motion = point-last
		var safe := space.cast_motion(probe)[0]
		if safe < 1.0:
			guide.append(last.lerp(point,safe))
			break
		if point.x > 1275 or point.y >= FLOOR_Y:
			break
		guide.append(point)
		last = point
	queue_redraw()

func _draw_guide() -> void:
	var tint := [Color("983620"),Color("a96309"),Color("126981")][armed] as Color
	for i in guide.size():
		var p := guide[i]
		var r := 3.7-i*0.043
		draw_circle(p,r+0.9,Color(1,0.96,0.82,0.64-i*0.009),true,-1,true)
		draw_circle(p,r,Color(tint,1.0-i*0.013),true,-1,true)
