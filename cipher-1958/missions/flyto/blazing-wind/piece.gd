extends C1958Block

# 两块魔鬼木牌钉在钢座上。仅有技能能划掉朱砂格，坍塌和出界不能跳过它们。
var devil := false
var flash := 0.0
var burn := 0.0

func setup(data: Dictionary, is_devil: bool) -> void:
	devil = is_devil
	configure(data)
	freeze = devil or material_id == "steel"
	if devil:
		max_hp = 3
		z_index = 0
	elif not freeze:
		max_hp = 207 if material_id == "wood" else 184
	hp = max_hp

func damage_block(amount: float, projectile: bool) -> void:
	if not devil and get_parent().flying:
		super.damage_block(amount, projectile)

func scorch(amount: float) -> void:
	if not is_alive() or is_indestructible():
		return
	if devil:
		flash = 0.22
	super.damage_block(amount, true)

# 按触碰关系点火。给检测形状留出物理求解产生的几像素间隙，不改变碰撞体。
func touches(other: C1958Block) -> bool:
	var scale_margin := Vector2.ONE + Vector2(7, 7) / display_size
	var probe := transform.scaled_local(scale_margin)
	return $CollisionShape2D.shape.collide(probe, other.get_node("CollisionShape2D").shape, other.transform)

func edge_distance(point: Vector2) -> float:
	if shape_kind == "circle":
		return maxf(position.distance_to(point) - radius, 0.0)
	var offset := (transform.affine_inverse() * point).abs() - display_size/2
	return offset.max(Vector2.ZERO).length()

func _timber() -> void:
	var horizontal := display_size.x > display_size.y
	var half := display_size/2 if horizontal else Vector2(display_size.y,display_size.x)/2
	if not horizontal:
		draw_set_transform(Vector2.ZERO,PI/2)
	var a := half.x-3
	var top := -half.y+2
	draw_line(Vector2(-a,top),Vector2(a,top),Color("e3a55f"),1.5,true)
	draw_line(Vector2(-a,half.y-1),Vector2(a,half.y-1),Color("653514"),1.5,true)
	draw_line(Vector2(-a*0.68,2),Vector2(a*0.57,3),Color("784424"),1,true)
	for side in [-1,1]:
		var x: float = side*(a-6)
		if horizontal:
			draw_rect(Rect2(x-3.0,-half.y+0.5,6,half.y*2-1),Color("6c4027"))
			draw_circle(Vector2(x,-0.3),1.6,Color("e5bb79"),true,-1,true)
		else:
			draw_line(Vector2(x,top),Vector2(x,half.y-1),Color("633819"),1.5,true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not devil:
		super._draw()
		if material_id == "wood":
			_timber()
		if burn > 0.0 and material_id == "wood":
			draw_rect(Rect2(-display_size/2, display_size), Color(0.90, 0.22, 0.02, 0.25 + burn*0.45))
		return
	var ink := Color("481f26")
	var red := Color("b62929") if flash <= 0 else Color("ff9e51")
	var cream := Color("fff3b4")
	# 火烧掉木板后露出底下的铆接短支座。
	draw_rect(Rect2(-5,18,10,20),Color("455360"))
	draw_rect(Rect2(-11,33,22,5),Color("374452"))
	draw_circle(Vector2(0, 2), radius, ink, true, -1, true)
	draw_circle(Vector2.ZERO, radius - 1.0, red, true, -1, true)
	draw_arc(Vector2.ZERO, radius - 2, -2.8, -0.4, 28, Color("f26035"), 3, true)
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
	draw_rect(Rect2(-21,-40,42,10),ink)
	for i in 3:
		draw_rect(Rect2(-19+i*13,-38,12,6),Color("ffcf50") if i < int(hp) else Color("7a5350"))
