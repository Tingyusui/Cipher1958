extends AnimatableBody2D

enum Kind { STEEL, WOOD, ROUND, DEVIL, WINGED }

var kind := Kind.STEEL
var hp := 1
var display_size := Vector2.ZERO
var radius := 0.0
var origin := Vector2.ZERO
var axes := Vector2.ZERO
var phase := 0.0
var angular_speed := 0.0
var iced := false
var flash := 0.0
var wing_time := 0.0
var growth := 0.0

func place(at: Vector2, type: Kind, dimensions: Vector2) -> void:
	sync_to_physics = false
	kind = type
	origin = at
	position = at
	display_size = dimensions
	collision_layer = C1958Constants.LAYER_DYNAMIC if kind == Kind.WINGED else C1958Constants.LAYER_TERRAIN
	collision_mask = 0
	var collider := CollisionShape2D.new()
	if kind in [Kind.STEEL,Kind.WOOD]:
		var box := RectangleShape2D.new()
		box.size = display_size
		collider.shape = box
	else:
		radius = dimensions.x / 2
		var shape := CircleShape2D.new()
		shape.radius = radius
		collider.shape = shape
		hp = 3 if is_devil() else 1
		z_index = 3
	add_child(collider)

func is_devil() -> bool:
	return kind == Kind.DEVIL or kind == Kind.WINGED

func start_orbit(size: Vector2, initial: float, rate: float) -> void:
	axes = size
	phase = initial
	angular_speed = rate
	_track_position()

func _track_position() -> void:
	position = origin + Vector2(cos(phase),sin(phase)) * axes

func tick(dt: float, frozen: bool, multiplier: float) -> void:
	if hp == 0:
		return
	if flash > 0 or growth > 0:
		flash = maxf(0, flash-dt)
		growth = maxf(0, growth-dt)
		queue_redraw()
	if kind == Kind.WINGED:
		iced = frozen
		if not iced:
			phase = fposmod(phase + dt*angular_speed*multiplier, TAU)
			wing_time += dt*multiplier
			_track_position()
		queue_redraw()

func strike() -> void:
	if hp == 0 or kind == Kind.STEEL:
		return
	hp -= 1
	if hp == 0:
		hide()
		collision_layer = 0
	else:
		flash = 0.22
		queue_redraw()

func _draw() -> void:
	match kind:
		Kind.DEVIL, Kind.WINGED:
			_devil()
		Kind.ROUND:
			if growth > 0:
				draw_arc(Vector2.ZERO, radius+22*(1.0-growth/0.68),0,TAU,48,Color(1,0.92,0.48,growth/0.68),3,true)
			MaterialArt.draw_target(self, Vector2.ZERO, radius, 1.0, 0)
		Kind.STEEL, Kind.WOOD:
			var material := "steel" if kind == Kind.STEEL else "wood"
			MaterialArt.draw_box(self,material,Vector2.ZERO,display_size)
			_detail()

func _detail() -> void:
	var horizontal := display_size.x > display_size.y
	var half := display_size / 2 if horizontal else Vector2(display_size.y,display_size.x)/2
	if not horizontal:
		draw_set_transform(Vector2.ZERO,PI/2)
	var a := half.x-2
	var color := Color("b3cbd1") if kind==Kind.STEEL else Color("e3a55f")
	draw_line(Vector2(-a,2-half.y),Vector2(a,2-half.y),color,1.4,true)
	if kind == Kind.STEEL:
		draw_line(Vector2(-a+12,0),Vector2(a-12,0),Color("394958a0"),3,true)
		for side in [-1,1]:
			var x: float = side*(a-5)
			draw_circle(Vector2(x,0),3.2,Color("394958"),true,-1,true)
			draw_circle(Vector2(x,-0.4),2.0,Color("d0dee0"),true,-1,true)
	else:
		for side in [-1,1]:
			draw_rect(Rect2(side*(a-7)-3,-half.y+0.5,6,2*half.y-1),Color("6c4027"))
			draw_circle(Vector2(side*(a-7),0),1.6,Color("e5bb79"),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _wings() -> void:
	var flap := -0.24 + sin(wing_time*12)*0.29
	for side in [-1,1]:
		draw_set_transform(Vector2(14*side,1),flap*side,Vector2(side,1))
		var outline := PackedVector2Array([Vector2(0,-5),Vector2(12,-17),Vector2(26,-21),
			Vector2(38,-15),Vector2(33,-7),Vector2(32,7),Vector2(23,4),Vector2(18,12),
			Vector2(10,8),Vector2(4,17),Vector2(0,9),Vector2(0,-5)])
		draw_colored_polygon(outline,Color("357795") if iced else Color("5b3948"))
		draw_polyline(outline, Color("20384c") if iced else Color("412433"), 2.5,true)
		for tip in [Vector2(10,7),Vector2(23,3),Vector2(35,-14)]:
			draw_line(Vector2(13,-13),tip,Color("96f6ff") if iced else Color("ed8761"),1.7,true)
	draw_set_transform(Vector2.ZERO)

func _devil() -> void:
	var ink := Color("481f26")
	var red := Color("b62929") if flash <= 0 else Color("ff9e51")
	var cream := Color("fff3b4")
	if kind == Kind.WINGED:
		if iced:
			draw_circle(Vector2.ZERO,32,Color("65dbff55"),true,-1,true)
			draw_arc(Vector2.ZERO,33,0,TAU,8,Color("d8ffff"),3,true)
			red = Color("248cad")
		_wings()
	else:
		draw_rect(Rect2(-5,18,10,20),Color("455360"))
		draw_rect(Rect2(-11,33,22,5),Color("374452"))
	draw_circle(Vector2(0, 2), radius, ink, true, -1, true)
	draw_circle(Vector2.ZERO, radius - 1.0, red, true, -1, true)
	draw_arc(Vector2.ZERO, radius - 2, -2.8, -0.4, 28, Color("88eeff") if iced else Color("f26035"), 3, true)
	for side in [-1, 1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1))
		var horn := PackedVector2Array([Vector2(6,-15), Vector2(14,-20), Vector2(19,-28),
				Vector2(21,-17), Vector2(18,-9), Vector2(12,-11)])
		draw_colored_polygon(horn, ink)
		draw_colored_polygon(PackedVector2Array([Vector2(10,-15),Vector2(18,-22),Vector2(17,-14)]), Color("ffbd4c"))
		draw_colored_polygon(PackedVector2Array([Vector2(3,0),Vector2(15,-6),Vector2(12,2),Vector2(6,3)]), cream)
		draw_line(Vector2(3,-1),Vector2(15,-7),ink,3,true)
	draw_set_transform(Vector2.ZERO)
	draw_arc(Vector2(0,1), 12, 0.62, PI-0.62, 18, ink, 4, true)
	for side in [-1,1]:
		draw_colored_polygon(PackedVector2Array([Vector2(5*side,11),Vector2(10*side,8),Vector2(8*side,15)]),cream)
	if iced:
		for i in 6:
			var p := Vector2.RIGHT.rotated(TAU*i/6)
			draw_line(26*p,36*p,Color("cfffff"),2.5,true)
	draw_rect(Rect2(-21,-42,42,10),ink)
	for i in 3:
		draw_rect(Rect2(-19+i*13,-40,12,6),Color("ffcf50") if i < int(hp) else Color("7a5350"))
