extends C1958Projectile

const PLAIN := Color("bf3928")
const LARGE := Color("f56d1e")
const SPLIT := Color("266278")

var tint := PLAIN
var burning := true
var flame_time := 0.0

func prepare(spawn: Vector2, velocity: Vector2, size_factor: float) -> void:
	configure(spawn, velocity)
	radius = C1958Constants.PROJECTILE_R * size_factor
	($CollisionShape2D.shape as CircleShape2D).radius = radius
	mass_value *= size_factor * size_factor
	mass = mass_value
	lock_rotation = true
	z_index = 5
	tint = LARGE if size_factor > 1.0 else (SPLIT if size_factor < 1.0 else PLAIN)
	# 共用投射物提供轨迹采样。尾端渐隐，喷口附近保留淡暖色。
	_trail.width = radius * 0.43
	_trail.gradient = Gradient.new()
	_trail.gradient.colors = PackedColorArray([Color("fff2d000"), Color("fff4ceaa")])
	_trail.antialiased = true
	hit.connect(_extinguish)

func _extinguish(_contact: Dictionary) -> void:
	burning = false
	_trail.hide()

func _physics_process(delta: float) -> void:
	if burning:
		super._physics_process(delta)
		flame_time += delta
	queue_redraw()

func _draw() -> void:
	var angle := linear_velocity.angle()
	if burning and linear_velocity.length_squared() > 10000.0:
		draw_set_transform(Vector2.ZERO, angle, Vector2.ONE * (radius / C1958Constants.PROJECTILE_R))
		var heat := 32 + sin(flame_time * 62) * 4
		draw_colored_polygon(PackedVector2Array([
			Vector2(-12,-6), Vector2(-heat-10,0), Vector2(-12,6)
		]), Color("f76b21cb"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-12,-4), Vector2(-heat,0), Vector2(-12,4)
		]), Color("fff7bf"))
	draw_model(self, Vector2.ZERO, angle, radius, tint)

# 预瞄、技能图标和飞行共用一套造型，按原来的碰撞半径等比缩放。
static func draw_model(canvas: CanvasItem, at: Vector2, angle: float, r: float, accent := PLAIN) -> void:
	var ink := Color("482b2a")
	canvas.draw_set_transform(at, angle, Vector2.ONE * (r / C1958Constants.PROJECTILE_R))
	for side in [-1,1]:
		var tip := Vector2(-15, 10*side)
		canvas.draw_line(Vector2(-6,3*side),tip,ink,9,true)
		canvas.draw_circle(tip,4.5,ink,true,-1,true)
		canvas.draw_line(Vector2(-6,3*side),tip,accent,5,true)
		canvas.draw_circle(tip,2.5,accent,true,-1,true)
	canvas.draw_rect(Rect2(-19,-6,9,12),ink)
	canvas.draw_rect(Rect2(-18,-4,5,8),Color("c19562"))
	canvas.draw_circle(Vector2(-6,0),11,ink,true,-1,true)
	canvas.draw_circle(Vector2(10,0),11,ink,true,-1,true)
	canvas.draw_rect(Rect2(-6,-11,16,22),ink)
	canvas.draw_circle(Vector2(-6,0),9,Color("ffe7ac"),true,-1,true)
	canvas.draw_rect(Rect2(-6,-9,16,18),Color("ffe7ac"))
	canvas.draw_circle(Vector2(10,0),9,accent,true,-1,true)
	canvas.draw_rect(Rect2(1,-9,8,18),Color("ffe7ac"))
	canvas.draw_rect(Rect2(-12,-7,3,14),accent)
	canvas.draw_circle(Vector2(1,0),6,ink,true,-1,true)
	canvas.draw_circle(Vector2(1,0),4,Color("4c9195"),true,-1,true)
	canvas.draw_circle(Vector2(2,-1),1.8,Color("ebffde"),true,-1,true)
	canvas.draw_arc(Vector2(10,0),6,-1.44,-0.35,10,Color("ffffffa5"),1.8,true)
	canvas.draw_set_transform(Vector2.ZERO)
