extends C1958Projectile

var burning := true
var flame_time := 0.0

func prepare(spawn: Vector2, velocity: Vector2, size_factor: float) -> void:
	configure(spawn, velocity)
	radius = C1958Constants.PROJECTILE_R * size_factor
	($CollisionShape2D.shape as CircleShape2D).radius = radius
	mass_value *= size_factor * size_factor
	mass = mass_value
	lock_rotation = true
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
	var direction := linear_velocity.angle()
	if burning and linear_velocity.length_squared() > 10000.0:
		var reach := 1.98 + 0.16 * sin(flame_time * 79.0)
		draw_set_transform(Vector2.ZERO, direction, Vector2.ONE * radius)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-0.69, -0.27), Vector2(-reach, 0), Vector2(-0.69, 0.27)
		]), Color("ed7926ca"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-0.74, -0.15), Vector2(-reach * 0.79, 0), Vector2(-0.74, 0.15)
		]), Color("fff1b5"))
	draw_model(self, Vector2.ZERO, direction, radius)

static func draw_model(canvas: CanvasItem, center: Vector2, direction: float, r: float) -> void:
	canvas.draw_set_transform(center, direction, Vector2.ONE * r)
	var outline := PackedVector2Array([
		Vector2(1.32, 0), Vector2(0.55, -0.43), Vector2(-0.55, -0.43), Vector2(-1.05, -0.78),
		Vector2(-0.84, 0), Vector2(-1.05, 0.78), Vector2(-0.55, 0.43), Vector2(0.55, 0.43)
	])
	canvas.draw_colored_polygon(outline, Color("554639"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(1.13, 0), Vector2(0.48, -0.33), Vector2(-0.58, -0.33),
		Vector2(-0.58, 0.33), Vector2(0.48, 0.33)
	]), Color("f6dfab"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(1.16, 0), Vector2(0.49, -0.34), Vector2(0.49, 0.34)
	]), Color("a8402e"))
	canvas.draw_line(Vector2(-0.26, -0.3), Vector2(-0.26, 0.3), Color("ac4836"), 0.16)
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
