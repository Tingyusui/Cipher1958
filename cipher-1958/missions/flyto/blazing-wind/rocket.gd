extends C1958Projectile

enum Power { NORMAL, FIRE, BLAST }
var skill := Power.NORMAL
var wind := 0.0
var airborne := true
var elapsed := 0.0

func prepare(start: Vector2, velocity: Vector2, choice: Power, gust: float) -> void:
	configure(start, velocity)
	skill = choice
	wind = gust
	lock_rotation = true
	z_index = 5
	# 特效弹在第一处接触就消散，避免点火前先把承重点撞飞。
	if skill != Power.NORMAL:
		mass = 0.06
	_trail.width = 6
	_trail.antialiased = true
	_trail.gradient = Gradient.new()
	_trail.gradient.colors = PackedColorArray([Color("fff3bc00"), Color("fff2c7dc")])

func _physics_process(delta: float) -> void:
	if airborne:
		elapsed += delta
		super._physics_process(delta)
		queue_redraw()

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if airborne:
		state.linear_velocity.x += wind * state.step
		if skill != Power.NORMAL and state.get_contact_count() > 0:
			# 用真实接触点标记爆心；同帧碰到多个物体也只触发一次。
			var slot := 0
			for i in state.get_contact_count():
				var item := state.get_contact_collider_object(i) as C1958Block
				if item and item.is_alive() and not item.is_indestructible():
					slot = i
					break
			_stop_trail()
			hide()
			set_deferred("freeze", true)
			set_deferred("collision_layer", 0)
			set_deferred("collision_mask", 0)
			hit.emit({"body": state.get_contact_collider_object(slot),
				"point": state.get_contact_collider_position(slot)})
			return
	if skill == Power.NORMAL:
		super._integrate_forces(state)

func _handle_impact(state: PhysicsDirectBodyState2D, speed: float) -> void:
	if airborne:
		_stop_trail()
	super._handle_impact(state, speed)
	queue_redraw()

func _stop_trail() -> void:
	airborne = false
	_trail.hide()

func _draw() -> void:
	var angle := linear_velocity.angle()
	if airborne:
		draw_set_transform(Vector2.ZERO, angle)
		var heat := 32 + sin(elapsed * 62) * 4
		draw_colored_polygon(PackedVector2Array([Vector2(-12,-6),Vector2(-heat-10,0),Vector2(-12,6)]),Color("f76b21cb"))
		draw_colored_polygon(PackedVector2Array([Vector2(-12,-4),Vector2(-heat,0),Vector2(-12,4)]),Color("fff7bf"))
	draw_model(self, Vector2.ZERO, angle, skill)

# 圆头搪瓷外壳、舷窗和弧形尾翼，预瞄与飞行共用绘制。
static func draw_model(canvas: CanvasItem, at: Vector2, angle: float, mode: int) -> void:
	var ink := Color("482b2a")
	var accent := [Color("bf3928"),Color("f56d1e"),Color("266278")][mode] as Color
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
