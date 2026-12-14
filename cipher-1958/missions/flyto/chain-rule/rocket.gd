extends CharacterBody2D

enum Power { NORMAL, SHOCK, FROST }
const RADIUS := 16.0
const GRAVITY := 1560.0
var skill := Power.NORMAL
var elapsed := 0.0
var trail := Line2D.new()

func prepare(spawn: Vector2, speed: Vector2, choice: Power) -> void:
	position = spawn
	velocity = speed
	skill = choice
	collision_layer = C1958Constants.LAYER_PROJECTILE
	collision_mask = C1958Constants.MASK_PROJECTILE
	var collider := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	collider.shape = circle
	add_child(collider)
	z_index = 6
	trail.top_level = true
	trail.z_index = -1
	trail.antialiased = true
	trail.width = 6
	trail.gradient = Gradient.new()
	var tint := [Color("fff3cd"),Color("ffd54a"),Color("b4fcff")][skill] as Color
	trail.gradient.colors = PackedColorArray([Color(tint,0),tint])
	add_child(trail)

# 由关卡按物理帧推进一次，取第一次接触即停，避免同一发多次结算。
func advance(delta: float) -> KinematicCollision2D:
	elapsed += delta
	trail.add_point(global_position)
	if trail.get_point_count() > 22:
		trail.remove_point(0)
	var motion := velocity * delta + Vector2.DOWN * (0.5 * GRAVITY * delta * delta)
	velocity.y += GRAVITY * delta
	queue_redraw()
	return move_and_collide(motion)

func _draw() -> void:
	var angle := velocity.angle()
	draw_set_transform(Vector2.ZERO, angle)
	var heat := 32 + sin(elapsed * 62) * 4
	var tint := [Color("f76b21cb"), Color("ffac12"), Color("28bce9")][skill] as Color
	draw_colored_polygon(PackedVector2Array([Vector2(-12,-6),Vector2(-heat-10,0),Vector2(-12,6)]),tint)
	draw_colored_polygon(PackedVector2Array([Vector2(-12,-4),Vector2(-heat,0),Vector2(-12,4)]),Color("fff7dc"))
	draw_model(self, Vector2.ZERO, angle, skill)

# 圆头搪瓷外壳、舷窗和弧形尾翼，预瞄与飞行共用绘制。
static func draw_model(canvas: CanvasItem, at: Vector2, angle: float, mode: int) -> void:
	var ink := Color("482b2a")
	var accent := [Color("bf3928"),Color("ed9715"),Color("2686b2")][mode] as Color
	canvas.draw_set_transform(at, angle)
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
