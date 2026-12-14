extends Node2D

const Icon := preload("skill_button.gd")
const GOLD := Color("ffbf32")
const ICE := Color("66e2ff")
var links: Array[Vector2] = []
var branches: Array[Vector2] = []
var crystals: Array[Vector2] = []
var sparks: Array[Vector2] = []
var sparks_color := GOLD
var age := 1.0
var banner := 0.0
var notice := ""
var headline := ""

func _reset() -> void:
	age = 0
	links.clear()
	branches.clear()
	crystals.clear()
	sparks.clear()
	queue_redraw()

func discharge(hit: Node2D, devils: Array, rounds: Array) -> void:
	_reset()
	sparks_color = GOLD
	links.append(hit.position)
	var pending: Array[Vector2] = []
	for enemy in devils:
		if enemy.hp > 0 and enemy != hit:
			pending.append(enemy.position)
	# 从被击中的靶开始依次串联，最后分出细电弧通往普通圆靶。
	while not pending.is_empty():
		var last: Vector2 = links.back()
		var nearest := 0
		for i in pending.size():
			if last.distance_squared_to(pending[i]) < last.distance_squared_to(pending[nearest]):
				nearest = i
		links.append(pending.pop_at(nearest))
	sparks.append_array(links)
	for target in rounds:
		if target.hp <= 0:
			continue
		var nearest := links[0]
		for p in links:
			if p.distance_squared_to(target.position)<nearest.distance_squared_to(target.position):
				nearest = p
		branches.append(nearest)
		branches.append(target.position)
		sparks.append(target.position)

func frost(devils: Array) -> void:
	_reset()
	sparks_color = ICE
	for target in devils:
		if target.hp > 0 and target.kind == target.Kind.WINGED:
			crystals.append(target.position)
			sparks.append(target.position)

func impact(at: Vector2, damaged: bool) -> void:
	_reset()
	sparks_color = GOLD if damaged else Color("fff2c8")
	sparks.append(at)

func multiply(count: int, thawed: bool, flying: bool) -> void:
	banner = 3.3
	headline = "繁殖    ·    圆靶 +%d" % count
	notice = "冰封解除，飞靶开始加速！" if thawed else "飞靶加速，楼内冒出新圆靶！"
	if not flying:
		notice = "楼内又冒出一批新圆靶！"
	queue_redraw()

func _process(delta: float) -> void:
	if age < 0.64 or banner > 0:
		age += delta
		banner = maxf(0,banner-delta)
		queue_redraw()

func _bolt(a: Vector2, b: Vector2, main: bool, seed_value: int) -> void:
	var d := a.direction_to(b).orthogonal()
	var steps := maxi(3,ceili(a.distance_to(b)/19))
	var points := PackedVector2Array([a])
	for i in range(1,steps):
		var shift := sin(i*2.66+floori(age*25)*11.5+seed_value)
		points.append(a.lerp(b,float(i)/steps)+d*shift*(11.0 if main else 5.0))
	points.append(b)
	var fade := clampf((0.54-age)*4.5,0,1)
	draw_polyline(points,Color(0.85,0.40,0.02,0.41*fade),12 if main else 5,true)
	draw_polyline(points,Color(GOLD,fade),6 if main else 3,true)
	draw_polyline(points,Color(1,1,0.85,fade),2.8 if main else 1.45,true)

func _draw() -> void:
	if age < 0.60:
		for i in range(1,links.size()):
			_bolt(links[i-1],links[i],true,i)
		for i in range(0,branches.size(),2):
			_bolt(branches[i],branches[i+1],false,i)
		var t := age/0.60
		for center in crystals:
			draw_circle(center,40+t*26,Color(0.32,0.89,1,0.22*(1-t)),true,-1,true)
			draw_arc(center,30+56*t,0,TAU,48,Color(ICE,1-t),4,true)
			for i in 6:
				Icon.crystal(self,center+Vector2.RIGHT.rotated(i*TAU/6)*(37+38*t),7*(1-t)+1)
		for center in sparks:
			draw_arc(center,17+t*19,0,TAU,42,Color(sparks_color,1-t),2.2,true)
			for i in 10:
				var d := Vector2.RIGHT.rotated(TAU*i/10+center.x)
				var pos := center + d*(16+t*(20+sin(i*18)*11))
				draw_line(pos,pos+d*(1-t)*11,Color(sparks_color,1-t),2.1,true)
	if banner > 0:
		var opacity := minf(1.0,banner*2.6)
		var cream := Color(1,0.94,0.79,opacity)
		var p := Vector2(343,22-11*maxf(0,banner-3.0))
		draw_rect(Rect2(p,Vector2(338,86)),Color(0.38,0.12,0.10,0.96*opacity))
		draw_rect(Rect2(p+Vector2(4,4),Vector2(330,78)),Color(GOLD,opacity*0.8),false,1)
		for tip in [Vector2(30,46),Vector2(48,26),Vector2(52,57)]:
			draw_circle(p+tip,10,cream,true,-1,true)
			draw_circle(p+tip,7,Color(0.72,0.18,0.10,opacity),true,-1,true)
			draw_circle(p+tip,3,Color(GOLD,opacity),true,-1,true)
		draw_string(C1958Fonts.body(),p+Vector2(81,36),headline,HORIZONTAL_ALIGNMENT_LEFT,-1,23,cream)
		draw_string(C1958Fonts.body(),p+Vector2(81,64),notice,HORIZONTAL_ALIGNMENT_LEFT,-1,17,cream)
