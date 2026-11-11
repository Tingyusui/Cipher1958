# 《密信·1958》Godot 原型 —— 黑风口（第六封密信，风力关卡）
#
# README §4.4（W-1 ~ W-3）：
#   · 独立场景，不碰弹弓演示场景与既有五关；本脚本只扩展 C1958Level，不修改它；
#   · 每一发的风向风力由关卡数据 wind.shots 逐发给定（ax 单位 px/s²，正 = 向右），无随机风；
#   · 风只作用于飞行中的弹丸：腾空时给 constant_force，接触构件/地面即撤掉，
#     因此弹道预测只需在重力积分上加一个水平加速度，与实际物理同一步长；
#   · 沙尘暴发次：预览截短到前段、不显示落点标记，由 WindLayer 叠加沙尘视觉。
class_name C1958SandstormLevel
extends C1958Level

## 沙尘暴发次保留的预览点数（常规为 C1958Constants.PREDICT_POINTS = 30）
const STORM_PREDICT_POINTS := 8

var _winds: Array = []
var _shot_ax := 0.0
var _wind_layer: Node2D


func _ready() -> void:
	super._ready()
	_winds = (level.get("wind", {}) as Dictionary).get("shots", [])
	_wind_layer = preload("res://scripts/game/wind_layer.gd").new()
	_wind_layer.name = "WindLayer"
	_wind_layer.host = self
	add_child(_wind_layer)


# ============================================================ 风序列（W-1：全部来自数据）

## 第 index 发的风（0 基）；超出序列时沿用最后一发，数据缺失时无风。
func wind_at(index: int) -> Dictionary:
	if _winds.is_empty():
		return {}
	return _winds[clampi(index, 0, _winds.size() - 1)]


## 正在瞄准的这一发（shots_used 尚未自增）
func current_wind() -> Dictionary:
	return wind_at(shots_used)


## 预告：下一发；没有下一发时返回空，由界面只画当前发
func next_wind() -> Dictionary:
	if shots_used + 1 >= _winds.size():
		return {}
	return wind_at(shots_used + 1)


func wind_ax(wind: Dictionary) -> float:
	return float(wind.get("ax", 0.0))


func is_storm(wind: Dictionary) -> bool:
	return bool(wind.get("storm", false))


# ============================================================ 发射与风力施加（W-2）

func launch() -> bool:
	var ax := wind_ax(current_wind())
	if not super.launch():
		return false
	_shot_ax = ax
	for projectile in _alive_projectiles():
		projectile.constant_force = Vector2(_shot_ax * projectile.mass, 0.0)
	return true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if phase != "flying" and phase != "settling":
		return
	# 接触即撤风：弹丸落地/贴上构件后按普通刚体结算，不被风推着走而拖慢静息判定
	for projectile in _alive_projectiles():
		var airborne: bool = projectile.get_colliding_bodies().is_empty()
		projectile.constant_force = Vector2(_shot_ax * projectile.mass, 0.0) if airborne else Vector2.ZERO


# ============================================================ 轨迹预测（W-2 计入风力 / W-3 沙尘截短）

func predict_trajectory() -> PackedVector2Array:
	var points := PackedVector2Array()
	_last_hit_point = Vector2.INF
	var velocity := launch_velocity()
	if velocity == Vector2.ZERO:
		return points
	var wind := current_wind()
	var ax := wind_ax(wind)
	var storm := is_storm(wind)
	var max_points := STORM_PREDICT_POINTS if storm else C1958Constants.PREDICT_POINTS
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)) * C1958Constants.GRAVITY_SCALE
	var position := aim
	var step := 0
	var limit := C1958Constants.PREDICT_POINTS * C1958Constants.PREDICT_STRIDE * 3
	var pad := C1958Constants.PROJECTILE_R * 0.9
	while step < limit and points.size() < max_points:
		velocity.x += ax * C1958Constants.FIXED_DT
		velocity.y += gravity * C1958Constants.FIXED_DT
		position += velocity * C1958Constants.FIXED_DT
		if step % C1958Constants.PREDICT_STRIDE == 0:
			points.append(position)
			if position.x < -40.0 or position.x > C1958Constants.WORLD.x + 200.0 \
					or position.y > C1958Constants.WORLD.y + 100.0:
				break
			if blocks.hit_at(position, pad) != null:
				if not storm:
					_last_hit_point = position
				break
		step += 1
	return points
