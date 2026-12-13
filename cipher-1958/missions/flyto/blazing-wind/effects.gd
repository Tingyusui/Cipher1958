extends Node2D

const Icon := preload("skill_button.gd")
var blast_age := 1.0
var blast_center := Vector2.ZERO
var blast_radius := 0.0
var breeze_left := 0.0
var direction := 0.0
var shot := 0
var flecks: Array[Dictionary] = []
var last_sound := -1.0
var clock := 0.0

func clear_gust() -> void:
	breeze_left = 0.0
	queue_redraw()

func gust(force: float, number: int) -> void:
	direction = signf(force)
	shot = number
	breeze_left = 2.75
	Sfx.play("paper")

func detonate(center: Vector2, r: float) -> void:
	blast_center = center
	blast_radius = r
	blast_age = 0
	queue_redraw()

func chips(at: Vector2, bullseye: bool) -> void:
	if clock-last_sound > 0.085 or bullseye:
		Sfx.destroyed("target" if bullseye else "wood")
		last_sound = clock
	if DisplayServer.get_name() == "headless":
		return
	for i in 7:
		var v := Vector2.RIGHT.rotated(randf_range(-PI,0)) * randf_range(44,196)
		flecks.append({"at":at,"v":v,"age":0.0,"gold":bullseye})

func _process(delta: float) -> void:
	clock += delta
	var painting := breeze_left > 0 or blast_age < 0.65 or not flecks.is_empty()
	breeze_left = maxf(0.0,breeze_left-delta)
	blast_age += delta
	for i in range(flecks.size()-1,-1,-1):
		flecks[i].age += delta
		if flecks[i].age > 0.48:
			flecks.remove_at(i)
	if painting or get_parent().flying:
		queue_redraw()

func _draw() -> void:
	if breeze_left > 0.0:
		_wind()
	for ember in get_parent().fire_front:
		if ember.age >= 0 and ember.body.is_alive():
			_flames(ember.body,ember.age)
	if blast_age < 0.65:
		_burst()
	for flake in flecks:
		var t: float = flake.age
		var p: Vector2 = flake.at + flake.v*t + Vector2.DOWN*340*t*t
		var c := Color("ffc547") if flake.gold else Color("98502b")
		draw_line(p,p+flake.v*0.035,Color(c,1.0-t/0.48),3,true)

func _flames(body: C1958Block, age: float) -> void:
	var count := maxi(1,ceili(body.display_size[body.display_size.max_axis_index()]/30.0))
	var axis := Vector2.RIGHT if body.display_size.x > body.display_size.y else Vector2.DOWN
	if body.shape_kind == "circle":
		count = 1
	for i in count:
		var t := age*16+i*2+body.position.x
		var p := body.transform * (axis*body.display_size*((i+0.5)/count-0.5))
		var h := (0.6+0.1*sin(t))*clampf(age*6,0,1)
		if body.material_id == "target":
			p.y += 9
			h *= 1.2
		p += Vector2(cos(t)*2.4,-14*h)
		draw_circle(p,24*h,Color("ff770034"),true,-1,true)
		Icon.flame(self,p,Vector2(h*0.79,h))
		var drift := fposmod(t/10,1.0)
		draw_circle(p+Vector2(7*sin(t*0.6),-48*drift),1.8,Color("ffb32d"),true,-1,true)

func _burst() -> void:
	var t := blast_age/0.65
	var r := blast_radius*(1-pow(1-t,4))
	var fade := 1.0-t
	draw_circle(blast_center,r,Color(1.0,0.62,0.16,fade*0.25),true,-1,true)
	draw_arc(blast_center,r,0,TAU,96,Color(1,0.94,0.68,fade),5*fade+1,true)
	draw_arc(blast_center,r*0.92,0,TAU,96,Color(0.97,0.34,0.08,fade),3,true)
	for i in 20:
		var d := Vector2.RIGHT.rotated(i*TAU/20)
		var outer := r*(0.67+sin(i*43)*0.28)
		draw_line(blast_center+d*outer*t,blast_center+d*outer,Color(1,0.85,0.43,fade),6*fade+1,true)
	for i in 9:
		var p := blast_center+Vector2.UP.rotated(i*TAU/9)*r*0.33
		draw_circle(p,44*fade,Color(0.96,0.29,0.02,fade*0.74),true,-1,true)
		draw_circle(p,31*fade,Color(1,0.84,0.37,fade),true,-1,true)
	draw_circle(blast_center,66*fade,Color(1,0.98,0.76,fade),true,-1,true)

func _wind() -> void:
	var alpha := minf(breeze_left * 2.8,1.0)
	for i in 17:
		var x := fposmod(clock*direction*(315+i*12)+i*417,1480)-100
		var y := 140.0+fposmod(i*113.0,411.0)
		var points := PackedVector2Array()
		for j in 14:
			points.append(Vector2(x+j*direction*8,y+sin(j*0.30+i)*5))
		draw_polyline(points,Color(1,0.98,0.84,alpha*0.66),1.9,true)
		draw_line(points[12],points[13]+Vector2(7*direction,-1),Color(0.77,0.38,0.12,alpha),3.2,true)
	var dark := Color(0.14,0.22,0.24,0.95*alpha)
	var cream := Color(1,0.92,0.72,alpha)
	var p := Vector2(343,25)
	draw_rect(Rect2(p,Vector2(342,84)),dark)
	draw_rect(Rect2(p+Vector2(4,4),Vector2(334,76)),Color(cream,alpha*0.62),false,1)
	var center := p+Vector2(49,42)
	var d := Vector2(direction,0)
	draw_line(center-22*d,center+22*d,cream,3.5,true)
	draw_polyline(PackedVector2Array([center+9*d+Vector2(0,12),center+22*d,center+9*d-Vector2(0,12)]),cream,3.5,true)
	draw_string(C1958Fonts.body(),p+Vector2(88,34),"往事随风  ·  第%d发" % shot,HORIZONTAL_ALIGNMENT_LEFT,-1,23,cream)
	var note := "顺风向右，弹丸会飞得更远" if direction>0 else "逆风向左，弹丸会提前落下"
	draw_string(C1958Fonts.body(),p+Vector2(88,63),note,HORIZONTAL_ALIGNMENT_LEFT,-1,18,cream)
