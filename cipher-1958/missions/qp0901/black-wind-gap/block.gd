# 《密信·1958》Godot 原型 —— 关卡构件（RigidBody2D）
#
# 一个构件 = 一个 RigidBody2D：重力、碰撞、堆叠、坍塌全部交给 **Godot 内建物理**，
# 本脚本只负责三件事：
#   1）把材质表里的密度 / 弹性 / 摩擦翻译成 Godot 的 Mass 与 PhysicsMaterial；
#   2）读碰撞信息算伤害（法向接近速度 × 材质阈值 × 质量比），耐久归零即摧毁；
#   3）按材质自绘外观（换位图即可替换，见 scripts/art/material_art.gd）。
#
# 伤害公式与 h5-demo/js/data/materials.js 完全一致：
#   damage = max(0, 接近速度 - threshold) × damageScale × min(2.5, 撞击方质量 / 自身质量)
#
# 「接近速度」怎么来：Godot 的接触冲量 J 除以**自身**质量，就是这次碰撞让自身速度
# 少了多少（Δv = J / m）。对静态体（地面、钢板）而言 J / m 恰好等于法向接近速度；
# 对动态体则取两体 Δv 的较大者近似 —— 与 H5 的绝对量纲一致，误差只影响「同质量级
# 构件互撞」这种少数情况（投射物造成的伤害是精确的，见 projectile.gd）。
extends RigidBody2D

const Constants := preload("constants.gd")
const Materials := preload("materials.gd")
const MaterialArt := preload("material_art.gd")

## 构件被摧毁（记分、粒子、音效由关卡层处理）
signal destroyed(payload: Dictionary)
## 本帧发生了一次有效撞击（速度够大才发，用于音效与尘土）
signal impacted(payload: Dictionary)

## 撞击播报阈值（像素 / 秒），与 H5 的 40 一致
const IMPACT_REPORT_SPEED := 40.0
## 低于此速度视为「只是贴着」，不算撞击
const TOUCH_SPEED := 2.0

var material_id := "wood"
var shape_kind := "box"
var display_size := Vector2(40, 40)
var radius := 0.0
var max_hp := 1.0
var hp := 1.0
var mass_value := 1.0
var destroyed_flag := false
var body_id := ""

var _was_touching := false
var _previous_velocity := Vector2.ZERO
var _draw_seed := 0


# ============================================================ 装载

func configure(definition: Dictionary) -> void:
	material_id = str(definition.get("material", "wood"))
	shape_kind = str(definition.get("shape", "box"))
	var material := Materials.get_material(material_id)

	if shape_kind == "circle":
		radius = float(definition.get("r", 0.0))
		display_size = Vector2(radius, radius) * 2.0
		var circle := CircleShape2D.new()
		circle.radius = radius
		($CollisionShape2D as CollisionShape2D).shape = circle
	else:
		display_size = Vector2(float(definition.get("w", 0.0)), float(definition.get("h", 0.0)))
		var rect := RectangleShape2D.new()
		rect.size = display_size
		($CollisionShape2D as CollisionShape2D).shape = rect

	position = Vector2(float(definition.get("x", 0.0)), float(definition.get("y", 0.0)))
	_draw_seed = int(absf(position.x) * 31.0 + absf(position.y) * 17.0)
	body_id = str(definition.get("id", "%s_%d_%d" % [material_id, position.x, position.y]))

	max_hp = float(material["hp"])
	hp = max_hp

	# 几何 → 质量，材质 → 弹性 / 摩擦；其余（重力、求解、休眠）交给 Godot
	mass_value = Materials.mass_of(material_id, definition)
	mass = mass_value
	gravity_scale = Constants.GRAVITY_SCALE
	var physics := PhysicsMaterial.new()
	physics.bounce = float(material["restitution"])
	physics.friction = float(material["friction"])
	physics.rough = true
	physics_material_override = physics

	collision_layer = Constants.LAYER_DYNAMIC
	collision_mask = Constants.MASK_DYNAMIC
	contact_monitor = true
	max_contacts_reported = 6
	can_sleep = true
	# 地形式构件（石台、挡风墙）：冻结成静态体，避免被一发撞倒后扫掉身后的目标
	if bool(definition.get("static", false)):
		freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
		freeze = true
	# REPLACE：避免项目默认阻尼（0.1 / 1.0）叠加到表值上
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = Constants.LINEAR_DAMP
	angular_damp = Constants.ANGULAR_DAMP
	name = body_id


func hp_ratio() -> float:
	if max_hp <= 0.0 or not is_finite(max_hp):
		return 1.0
	return clampf(hp / max_hp, 0.0, 1.0)


func is_indestructible() -> bool:
	return not is_finite(max_hp)


func is_alive() -> bool:
	return not destroyed_flag


# ============================================================ 撞击 → 伤害

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if destroyed_flag:
		return
	var contacts := state.get_contact_count()
	if contacts > 0:
		var approach := _approach_speed(state, contacts)
		# 刚开始接触，或者本帧接近得更快 → 算一次撞击
		if not _was_touching or approach > TOUCH_SPEED:
			_handle_impact(state, approach)
		_was_touching = true
	else:
		_was_touching = false
	_previous_velocity = state.linear_velocity


## 法向接近速度（像素 / 秒）。
func _approach_speed(state: PhysicsDirectBodyState2D, contacts: int) -> float:
	var best := 0.0
	for i in mini(contacts, 4):
		var impulse: Variant = state.call("get_contact_impulse", i)
		if impulse is Vector2:
			best = maxf(best, (impulse as Vector2).length() / maxf(mass, 0.001))
	if best > 0.0:
		return best
	# 兜底：用「除重力外的速度损失」当接近速度
	var loss := _previous_velocity + state.get_total_gravity() * state.get_step() - state.linear_velocity
	return loss.length()


func _handle_impact(state: PhysicsDirectBodyState2D, speed: float) -> void:
	if speed <= TOUCH_SPEED:
		return
	# 投射物造成的伤害由投射物自己结算（它知道自己的质量），这里跳过，免得记两遍
	if not is_indestructible() and not _touches_projectile(state):
		# 撞击方质量：优先读真实碰撞对象；静态体（地面 / 钢板）按自身质量代入
		# —— 对静态体这恰好是精确值（J/m 与质量比无关）。
		var attacker_mass := _attacker_mass(state)
		var damage := Materials.damage_of(attacker_mass, mass_value, material_id, speed)
		if damage > 0.0:
			damage_block(damage, false)
	# 撞击事件（音效 / 尘土 / 震屏）只在速度够大时发，避免堆叠时刷屏。
	# 播报用「相对接近速度」而不是自身的 J/m：重构件被轻物撞时自身 Δv 很小
	#（钢板挨满力一击也只挪几十 px/s），用自己的 J/m 会把这类撞击全部吞掉。
	var report_speed := speed
	for i in mini(state.get_contact_count(), 4):
		var normal: Vector2 = state.call("get_contact_local_normal", i)
		var other_velocity: Vector2 = state.call("get_contact_collider_velocity_at_position", i)
		report_speed = maxf(report_speed, (other_velocity - state.linear_velocity).dot(normal))
	if report_speed >= IMPACT_REPORT_SPEED:
		impacted.emit({"speed": report_speed, "position": global_position, "material": material_id})


func _touches_projectile(state: PhysicsDirectBodyState2D) -> bool:
	for i in mini(state.get_contact_count(), 4):
		var collider := state.get_contact_collider_object(i) as CollisionObject2D
		if collider != null and collider.collision_layer & Constants.LAYER_PROJECTILE:
			return true
	return false


func _attacker_mass(state: PhysicsDirectBodyState2D) -> float:
	for i in mini(state.get_contact_count(), 4):
		var other: Object = state.call("get_contact_collider_object", i)
		if other is RigidBody2D:
			return (other as RigidBody2D).mass
	return mass_value


## 扣血；耐久归零即摧毁。
func damage_block(damage: float, by_projectile: bool) -> void:
	if destroyed_flag or damage <= 0.0 or is_indestructible():
		return
	hp -= damage
	if hp <= 0.0:
		destroy_block(by_projectile)
	else:
		queue_redraw()


func destroy_block(by_projectile: bool) -> void:
	if destroyed_flag:
		return
	destroyed_flag = true
	hp = 0.0
	visible = false
	# 立刻退出物理世界：这些属性都在物理回调（_integrate_forces）里改，
	# 必须走 set_deferred，否则 Godot 会报 "Can't change this state while flushing queries"。
	set_deferred("freeze", true)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	destroyed.emit({
		"material": material_id,
		"position": global_position,
		"shape": shape_kind,
		"r": radius,
		"w": display_size.x,
		"h": display_size.y,
		"mass": mass_value,
		"by_projectile": by_projectile,
		"score": Materials.score_of(material_id),
	})


# ============================================================ 绘制

func _draw() -> void:
	var ratio := hp_ratio()
	if shape_kind == "circle":
		if material_id == "target":
			MaterialArt.draw_target(self, Vector2.ZERO, radius, ratio, _draw_seed)
		elif material_id == "projectile":
			MaterialArt.draw_emblem(self, Vector2.ZERO, radius)
		else:
			MaterialArt.draw_glass_ball(self, Vector2.ZERO, radius)
	else:
		MaterialArt.draw_box(self, material_id, Vector2.ZERO, display_size, ratio, _draw_seed, 0.0)
