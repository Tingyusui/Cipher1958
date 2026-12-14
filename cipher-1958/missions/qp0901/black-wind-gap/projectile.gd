# 《密信·1958》Godot 原型 —— 投射物（校徽）
#
# 一个 RigidBody2D：发射后完全由 Godot 物理接管（重力、抛物线、反弹、连续碰撞检测）。
# 本脚本只处理「我撞到了什么、撞多快」：
#   · 接触冲量 J 已知，J / 自身质量 = 两体法向接近速度，与 H5 同一量纲；
#   · 撞击方是**自己**（质量已知），因此这里算出的伤害是精确的；
#   · 对象可能是另一个 RigidBody2D（构件）或静态体（地形 / 弹弓底座，不受伤）。
#
# 飞行轨迹用 Line2D 记录，对应 H5 renderer 的彗尾。
extends RigidBody2D

const Constants := preload("constants.gd")
const Materials := preload("materials.gd")
const MaterialArt := preload("material_art.gd")
const Block := preload("block.gd")

## 撞到构件且速度够大时发出（关卡层据此播声音、扬尘、震屏）
signal hit(payload: Dictionary)

const TOUCH_SPEED := 2.0

var mass_value := 1.0
var radius := Constants.PROJECTILE_R

var _was_touching := false
var _previous_velocity := Vector2.ZERO
var _trail: Line2D = null
var _trail_points := PackedVector2Array()


func _ready() -> void:
	# 碰撞形状：投射物是纯代码创建的，必须自己挂 CollisionShape2D
	var circle := CircleShape2D.new()
	circle.radius = radius
	var collider := CollisionShape2D.new()
	collider.name = "CollisionShape2D"
	collider.shape = circle
	add_child(collider)

	# 彗尾：短、淡、不参与物理；后期换成材质更讲究的拖尾时只改这里
	_trail = Line2D.new()
	_trail.width = radius * 1.4
	_trail.default_color = Color(0.98, 0.94, 0.87, 0.35)
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.z_index = -1
	_trail.top_level = true
	add_child(_trail)


func configure(spawn: Vector2, velocity: Vector2) -> void:
	radius = Constants.PROJECTILE_R
	var shape := {"shape": "circle", "r": radius}
	var material := Materials.get_material("projectile")
	mass_value = Materials.mass_of("projectile", shape)
	mass = mass_value

	# 碰撞形状在 _ready() 里挂好（radius 是常量），这里只调物理参数
	position = spawn
	linear_velocity = velocity
	gravity_scale = Constants.GRAVITY_SCALE
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY

	var physics := PhysicsMaterial.new()
	physics.bounce = float(material["restitution"])
	physics.friction = float(material["friction"])
	physics.rough = true
	physics_material_override = physics

	collision_layer = Constants.LAYER_PROJECTILE
	collision_mask = Constants.MASK_PROJECTILE
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false          # 投射物一律不许睡着，否则会「挂」在空中
	# REPLACE：项目默认 linear_damp=0.1 会叠加进来，让实际弹道比预测线短一截
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 1.2         # 轻微自转，视觉上更像飞出去的校徽
	name = "projectile"


func _physics_process(_delta: float) -> void:
	if _trail == null:
		return
	_trail_points.append(global_position)
	while _trail_points.size() > 24:
		_trail_points.remove_at(0)
	_trail.points = _trail_points


# ============================================================ 绘制

## 本体：金底红环五角星校徽（与 H5 renderer 同一造型；换位图只改 material_art）。
## 此前只有拖尾没有本体，飞行中几乎看不见。
func _draw() -> void:
	MaterialArt.draw_emblem(self, Vector2.ZERO, radius)


# ============================================================ 撞击结算

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var contacts := state.get_contact_count()
	if contacts > 0:
		var approach := _approach_speed(state, contacts)
		if not _was_touching or approach > TOUCH_SPEED:
			_handle_impact(state, approach)
		_was_touching = true
	else:
		_was_touching = false
	_previous_velocity = state.linear_velocity


func _approach_speed(state: PhysicsDirectBodyState2D, contacts: int) -> float:
	var best := 0.0
	for i in mini(contacts, 4):
		var impulse: Variant = state.call("get_contact_impulse", i)
		if impulse is Vector2:
			best = maxf(best, (impulse as Vector2).length() / maxf(mass, 0.001))
	if best > 0.0:
		return best
	var loss := _previous_velocity + state.get_total_gravity() * state.get_step() - state.linear_velocity
	return loss.length()


func _handle_impact(state: PhysicsDirectBodyState2D, speed: float) -> void:
	if speed <= TOUCH_SPEED:
		return
	for i in mini(state.get_contact_count(), 4):
		var other: Object = state.call("get_contact_collider_object", i)
		if other is Block:
			var block := other as Block
			if not block.is_alive() or block.is_indestructible():
				continue
			var damage := Materials.damage_of(mass_value, block.mass_value, block.material_id, speed)
			if damage > 0.0:
				block.damage_block(damage, true)
	hit.emit({
		"speed": speed,
		"position": global_position,
		"has_block": _touches_block(state),
	})
	if _trail != null:
		_trail_points.clear()


func _touches_block(state: PhysicsDirectBodyState2D) -> bool:
	for i in mini(state.get_contact_count(), 4):
		if state.call("get_contact_collider_object", i) is Block:
			return true
	return false
