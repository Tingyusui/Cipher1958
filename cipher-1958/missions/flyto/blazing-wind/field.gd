extends Node2D

# 戈壁晚照。只在布景初次显示时画纸纹，不随每一帧的火焰闪动。
const Icon := preload("skill_button.gd")
const DARK := Color("482b26")
const GOLD := Color("e5ad63")

func _draw() -> void:
	var rand := RandomNumberGenerator.new()
	rand.seed = 1958
	draw_rect(Rect2(-1800,-1200,4900,3200),Color("f0d8aa"))
	var sky := PackedVector2Array([Vector2(0,0),Vector2(1280,0),Vector2(1280,620),Vector2(0,620)])
	draw_polygon(sky,PackedColorArray([Color("fff2cd"),Color("f8e6b9"),Color("e1a05f"),Color("edbb73")]))
	var sun := Vector2(330,277)
	for i in 3:
		draw_circle(sun,120-i*17,Color("fff1b325"),true,-1,true)
	draw_circle(sun,74,Color("e57241"),true,-1,true)
	for i in 5:
		draw_line(sun+Vector2(-77,21+i*9),sun+Vector2(77,21+i*9),Color("f5d49c"),1+i*0.65,true)
	for p in [Vector2(48,227),Vector2(477,187),Vector2(851,252),Vector2(1091,208)]:
		_cloud(p,rand.randf_range(0.7,1.2))
	_ridge([338,286,348,369,349,384,358,310,273,304,267,312,341,302,326,291,327,269,227,255,222], Color("d9a069"),rand)
	_ridge([341,376,391,426,418,397,413,401,360,349,332,366,315,339,375,381,330,367,316,346,322], Color("c58a58"),rand)
	_ridge([419,426,463,448,437,454,432,416,433,402,416,400,375,399,415,409,398,408,407,389,367], Color("af774d"),rand)
	draw_rect(Rect2(0,468,1280,152),Color("ddb57b"))
	for i in 75:
		var p := Vector2(rand.randf_range(0,1280),rand.randf_range(466,616))
		draw_line(p,p+Vector2(rand.randf_range(5,88),rand.randf_range(-1,1)),Color("754a2e3d"),rand.randf_range(0.8,2))
	for i in 6:
		var p := Vector2(205+i*28,203-11*sin(i*0.87)+rand.randf_range(-5,5))
		var s := rand.randf_range(0.6,1.1)
		draw_polyline(PackedVector2Array([p+Vector2(-7,-3)*s,p,p+Vector2(7,-4)*s]),Color("815039"),1.65,true)
	# 电线杆越远越矮。
	var last := Vector2(-45,248)
	for p in [Vector2(52,326),Vector2(253,405),Vector2(351,443),Vector2(405,460)]:
		var h: float = 495-p.y
		var s: float = h/160.0
		_pole(p,h,s)
		var wire := PackedVector2Array()
		for j in 31:
			var t := j/30.0
			wire.append(last.lerp(p,t)+Vector2(0,31*s*sin(PI*t)))
		draw_polyline(wire,Color("805435c1"),maxf(1.0,s*1.35),true)
		last = p
	for i in 45:
		var p := Vector2(rand.randf_range(0,1280),rand.randf_range(565,618))
		var col := Color("9c613c9b")
		for j in 5:
			draw_line(p,p+Vector2(rand.randf_range(-9,9),rand.randf_range(-15,-3)),col,1.6,true)
	# 不规则网点使远山和天空有旧画报的纸张质感。
	for i in 9200:
		var p := Vector2(rand.randf_range(0,1280),rand.randf_range(0,620))
		draw_line(p,p+Vector2(rand.randf_range(0.3,1.8),0.1),Color("6b382116"),1)
	for p in [Vector2(170,620),Vector2(470,620),Vector2(731,620),Vector2(962,620),Vector2(1150,620)]:
		draw_set_transform(p,0,Vector2(1,0.067))
		draw_circle(Vector2.ZERO,125 if p.x==731 else 88,Color("5c351f45"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,620,1280,27),Color("b27b4d"))
	draw_line(Vector2(0,620),Vector2(1280,620),DARK,3)
	for i in 65:
		draw_line(Vector2(i*20,623),Vector2(i*20,637 if i%5==0 else 630),Color("744127"),1.3)
	draw_rect(Rect2(0,645,1280,75),DARK)
	draw_line(Vector2(0,650),Vector2(1280,650),GOLD,1)
	draw_line(Vector2(0,714),Vector2(1280,714),Color(GOLD,0.46),1)
	draw_line(Vector2(21,669),Vector2(21,695),GOLD,3)
	# 朱砂火印与标题
	var seal := Vector2(54,48)
	draw_set_transform(seal,-0.06)
	draw_rect(Rect2(-21,-25,42,50),Color("a73722"))
	draw_rect(Rect2(-18,-22,36,44),Color("ffda91"),false,1)
	Icon.flame(self,seal,Vector2(0.66,0.72),Color("ff9f3a"))
	draw_line(Vector2(34,78),Vector2(276,78),Color("a7372288"),1.4,true)

func _ridge(heights: Array, tint: Color, rand: RandomNumberGenerator) -> void:
	var points := PackedVector2Array()
	for i in heights.size()-1:
		var a := Vector2(i*64,heights[i])
		var b := Vector2(i*64+64,heights[i+1])
		for j in 12:
			points.append(a.lerp(b,j/12.0)+Vector2(0,rand.randf_range(-3.5,3.5)))
	points.append(Vector2(1280,heights[-1]))
	points.append(Vector2(1280,620))
	points.append(Vector2(0,620))
	draw_colored_polygon(points,tint)
	for i in range(1,points.size()-4,3):
		var p := points[i]
		draw_colored_polygon(PackedVector2Array([p,points[i+1],p+Vector2(-20,rand.randf_range(6,35))]),Color("ffecaa24"))

func _cloud(p: Vector2, s: float) -> void:
	var tint := Color("fff0c8")
	draw_set_transform(p,0,Vector2.ONE*s)
	draw_line(Vector2(-60,0),Vector2(108,0),tint,3,true)
	draw_line(Vector2(-29,8),Vector2(67,8),tint,1.8,true)
	for point in [Vector2(-16,4),Vector2(15,16),Vector2(48,8)]:
		draw_arc(Vector2(point.x,0),point.y+10,PI,TAU,32,tint,2.2,true)
	draw_set_transform(Vector2.ZERO)

func _pole(p: Vector2, height: float, s: float) -> void:
	var tint := Color("855638")
	draw_line(p-Vector2(0,13*s),p+Vector2(0,height),tint,6*s,true)
	for k in 2:
		var v := p+Vector2(0,k*14*s)
		draw_line(v-Vector2(24*s,0),v+Vector2(24*s,0),tint,4*s,true)
		for j in [-1,1]:
			draw_line(v+Vector2(j*18*s,0),v+Vector2(j*18*s,-8*s),tint,4*s,true)
