# 《密信·1958》Godot 原型 —— 关卡模拟（全部游戏规则所在）
#
# 由 h5-demo/js/engine/simulation.js 迁移而来：弹弓蓄力、发射、伤害结算、得分、胜负判定。
# 本文件不继承 Node、不使用渲染、不引用 autoload —— 与 H5 一样是纯逻辑层，
# 既可以在无渲染环境下做自动验证，也可以被 tools/godot-check.sh 单独静态检查。
#
# 瞄准点与位置同样用 64 位 float 标量（anchor_x / aim_x / ...），不用 Vector2：
# Vector2 分量是 32 位浮点，会让弹道在第 5 位有效数字上偏离 H5。
class_name C1958Simulation
extends RefCounted

## 物理固定步长（秒）
const FIXED_DT := 1.0 / 120.0
## 最大拉伸距离（像素）
const MAX_DRAG := 132.0
## 满蓄力初速度（像素 / 秒）
const MAX_SPEED := 1280.0
## 小于此拉伸距离视为取消发射
const MIN_DRAG := 10.0
## 投射物半径
const PROJECTILE_R := 16.0
## 每剩余一发的奖励分
const LEFT_SHOT_BONUS := 250
## 单发最长结算时间（秒）
const SHOT_TIMEOUT := 8.0
## 判定静止的速度阈值
const REST_SPEED := 26.0
## 连续静止多久算结算完成
const REST_TIME := 0.5
## 单帧最多推进的固定步数（防止切后台回来时补帧爆炸）
const MAX_STEPS_PER_UPDATE := 16
## 单帧最多接受的时间（秒）
const MAX_FRAME_DT := 0.25

## 缺省弹弓锚点
const DEFAULT_ANCHOR_X := 215.0
const DEFAULT_ANCHOR_Y := 470.0

## 结算结果里标记「未在本次结算中产生得分」用的哨兵值。
const NO_DELTA := -1

enum Phase { READY, AIMING, FLYING, SETTLING, WON, LOST }

const PHASE_NAMES := {
	Phase.READY: "ready",
	Phase.AIMING: "aiming",
	Phase.FLYING: "flying",
	Phase.SETTLING: "settling",
	Phase.WON: "won",
	Phase.LOST: "lost",
}


## 一次结算 / 快照的可序列化结果。
class Result:
	extends RefCounted

	var won: bool = false
	var score: int = 0
	var stars: int = 0
	var shots_used: int = 0
	var shots_left: int = 0
	var targets_destroyed: int = 0
	var targets_left: int = 0
	var blocks_destroyed: int = 0
	var unlocked_level: int = 0
	var is_new_best: bool = false  # 由存档层回填
	var delta: int = NO_DELTA       # 本次结算新增的分数（-1 表示无）

	func to_dictionary() -> Dictionary:
		return {
			"won": won,
			"score": score,
			"stars": stars,
			"shotsUsed": shots_used,
			"shotsLeft": shots_left,
			"targetsDestroyed": targets_destroyed,
			"targetsLeft": targets_left,
			"blocksDestroyed": blocks_destroyed,
		}


# ============================================================ 状态

## 事件总线（信号在 C1958Util.EventBus 上集中声明）
var events: C1958Util.EventBus
var rng: C1958Util.Mulberry32
var level: Dictionary
var world: C1958Physics

var ground_y: float = 0.0
var anchor_x: float = DEFAULT_ANCHOR_X
var anchor_y: float = DEFAULT_ANCHOR_Y
var shots_left: int = 0
var shots_used: int = 0
var score: int = 0
var blocks_destroyed: int = 0
var targets_destroyed: int = 0
var total_targets: int = 0
var phase: Phase = Phase.READY
var aim_x: float = DEFAULT_ANCHOR_X
var aim_y: float = DEFAULT_ANCHOR_Y
var aim_active: bool = false
var projectiles: Array[C1958Body] = []
var acc: float = 0.0
var flight_time: float = 0.0
var rest_time: float = 0.0
var result: Result = null
## 刚体登记表：即使被摧毁也从不清空，保证状态可序列化（供搜索 / 回放使用）
var registry: Array[C1958Body] = []
## 地面刚体
var ground: C1958Body = null
## 投射物原型质量
var projectile_mass: float = 0.0


func _init(level_definition: Dictionary, options: Dictionary = {}) -> void:
	events = C1958Util.EventBus.new()
	rng = C1958Util.Mulberry32.new(int(options.get("seed", 19581016)))
	level = level_definition
	world = C1958Physics.new({"gravity": float(options.get("gravity", 1560.0))})
	projectile_mass = C1958Materials.mass_of("projectile", {"shape": "circle", "r": PROJECTILE_R})
	reset()


# ============================================================ 装载与重置

func reset() -> void:
	world.clear()

	ground_y = C1958Levels.ground_y_of(level)
	var level_anchor: Variant = level.get("slingshot", null)
	if level_anchor is Dictionary:
		anchor_x = float((level_anchor as Dictionary)["x"])
		anchor_y = float((level_anchor as Dictionary)["y"])
	else:
		anchor_x = DEFAULT_ANCHOR_X
		anchor_y = DEFAULT_ANCHOR_Y

	shots_left = int(level.get("shots", 3))
	shots_used = 0
	score = 0
	blocks_destroyed = 0
	targets_destroyed = 0
	total_targets = _count_material(level.get("bodies", []), "target")
	phase = Phase.READY
	aim_x = anchor_x
	aim_y = anchor_y
	aim_active = false
	projectiles = []
	acc = 0.0
	flight_time = 0.0
	rest_time = 0.0
	result = null
	registry = []

	# 地面
	ground = C1958Body.new({
		"id": "ground",
		"shape": "box",
		"x": float(C1958Levels.WORLD["w"]) / 2.0,
		"y": ground_y + 200.0,
		"w": float(C1958Levels.WORLD["w"]) * 3.0,
		"h": 400.0,
		"isStatic": true,
		"material": "steel",
		"restitution": 0.05,
		"friction": 0.85,
	})
	world.add(ground)
	registry.append(ground)

	# 关卡构件
	var bodies: Array = level.get("bodies", [])
	for i in bodies.size():
		var definition: Dictionary = bodies[i]
		var material_id := str(definition.get("material", "wood"))
		var material := C1958Materials.get_material(material_id)
		var shape := _shape_of(definition)
		var body := C1958Body.new({
			"id": str(definition.get("id", "%s_%d" % [material_id, i])),
			"shape": str(definition.get("shape", "box")),
			"x": float(definition.get("x", 0.0)),
			"y": float(definition.get("y", 0.0)),
			"r": float(definition.get("r", 0.0)),
			"w": float(definition.get("w", 0.0)),
			"h": float(definition.get("h", 0.0)),
			"mass": C1958Materials.mass_of(material_id, shape),
			"restitution": float(material["restitution"]),
			"friction": float(material["friction"]),
			"material": material_id,
			"data": {"hp": float(material["hp"]), "maxHp": float(material["hp"])},
		})
		world.add(body)
		registry.append(body)

	events.reset.emit(self)


static func _shape_of(definition: Dictionary) -> Dictionary:
	if str(definition.get("shape", "box")) == "circle":
		return {"shape": "circle", "r": float(definition.get("r", 0.0))}
	return {"shape": "box", "w": float(definition.get("w", 0.0)), "h": float(definition.get("h", 0.0))}


static func _count_material(bodies: Array, material_id: String) -> int:
	var n := 0
	for item in bodies:
		if item is Dictionary and str((item as Dictionary).get("material", "")) == material_id:
			n += 1
	return n


# ============================================================ 瞄准与发射

## 拖动方向向量（由锚点指向瞄准点）
func drag_delta() -> Vector2:
	return Vector2(aim_x - anchor_x, aim_y - anchor_y)


## 拖动距离（像素）
func drag_length() -> float:
	var dx := aim_x - anchor_x
	var dy := aim_y - anchor_y
	return sqrt(dx * dx + dy * dy)


func power() -> float:
	return clampf(drag_length() / MAX_DRAG, 0.0, 1.0)


## 当前预测的发射速度（Vector2 版本只作展示用）
func launch_velocity() -> Vector2:
	var velocity := launch_velocity_raw()
	return Vector2(float(velocity["x"]), float(velocity["y"]))


## 当前预测的发射速度（64 位标量，参与物理积分）
func launch_velocity_raw() -> Dictionary:
	var dx := anchor_x - aim_x
	var dy := anchor_y - aim_y
	var length := sqrt(dx * dx + dy * dy)
	if length < C1958Util.EPS:
		return {"x": 0.0, "y": 0.0}
	var speed := clampf(length / MAX_DRAG, 0.0, 1.0) * MAX_SPEED
	return {"x": dx / length * speed, "y": dy / length * speed}


func aim_at(px: float, py: float) -> void:
	if phase != Phase.READY and phase != Phase.AIMING:
		return
	var clamped := C1958Util.clamp_length(px - anchor_x, py - anchor_y, MAX_DRAG)
	aim_x = anchor_x + clamped.x
	aim_y = anchor_y + clamped.y
	aim_active = true
	phase = Phase.AIMING


## 以角度（度，向上为 0，逆时针为负）与力度（0~1）瞄准 —— 供自动化验证使用。
func aim_with_angle(angle_deg: float, power_ratio: float) -> void:
	var rad := C1958Util.to_rad(angle_deg)
	var length := clampf(power_ratio, 0.0, 1.0) * MAX_DRAG
	# 发射方向为 (cos, -sin)，拖动方向与之相反
	aim_x = anchor_x - cos(rad) * length
	aim_y = anchor_y + sin(rad) * length
	aim_active = true
	phase = Phase.AIMING


func cancel_aim() -> void:
	aim_x = anchor_x
	aim_y = anchor_y
	aim_active = false
	phase = Phase.READY


## 发射！返回是否成功。
func launch() -> bool:
	if phase != Phase.READY and phase != Phase.AIMING:
		return false
	if drag_length() < MIN_DRAG:
		cancel_aim()
		return false

	var velocity := launch_velocity_raw()
	var material := C1958Materials.get_material("projectile")
	var body := C1958Body.new({
		"id": "projectile_%d" % shots_used,
		"shape": "circle",
		"x": aim_x,
		"y": aim_y,
		"r": PROJECTILE_R,
		"mass": projectile_mass,
		"restitution": float(material["restitution"]),
		"friction": float(material["friction"]),
		"material": "projectile",
		"data": {"projectile": true, "hp": INF, "maxHp": INF},
	})
	body.vx = float(velocity["x"])
	body.vy = float(velocity["y"])
	world.add(body)
	registry.append(body)
	projectiles.append(body)

	shots_used += 1
	shots_left -= 1
	phase = Phase.FLYING
	flight_time = 0.0
	rest_time = 0.0
	var launch_vx := float(velocity["x"])
	var launch_vy := float(velocity["y"])
	events.launched.emit({
		"vx": launch_vx,
		"vy": launch_vy,
		"power": power(),
		"angle": atan2(-launch_vy, launch_vx),
	})
	return true


# ============================================================ 轨迹预测

## 预测轨迹点（含落地 / 碰撞停止），返回 [{x, y}...]
func predict_trajectory(max_points: int = 42) -> Array[Vector2]:
	var velocity := launch_velocity_raw()
	var vx := float(velocity["x"])
	var vy := float(velocity["y"])
	if vx == 0.0 and vy == 0.0:
		return []
	var points: Array[Vector2] = []
	var px := aim_x
	var py := aim_y
	var g := world.gravity
	var h := 1.0 / 60.0
	var index := 0
	while index < max_points * 3 and points.size() < max_points:
		vy += g * h
		px += vx * h
		py += vy * h
		if index % 3 == 0:
			points.append(Vector2(px, py))
			if px < -40.0 or px > float(C1958Levels.WORLD["w"]) + 200.0 or py > float(C1958Levels.WORLD["h"]) + 100.0:
				break
			if world.overlaps_point(px, py, PROJECTILE_R * 0.9, null) != null:
				break
		index += 1
	return points


# ============================================================ 主循环

func update(dt: float) -> void:
	if phase == Phase.WON or phase == Phase.LOST:
		return
	var frame_dt := minf(dt, MAX_FRAME_DT)
	acc += frame_dt
	var steps := 0
	while acc >= FIXED_DT and steps < MAX_STEPS_PER_UPDATE:
		fixed_step(FIXED_DT)
		acc -= FIXED_DT
		steps += 1
		if phase == Phase.WON or phase == Phase.LOST:
			break
	if steps >= MAX_STEPS_PER_UPDATE:
		acc = 0.0


func fixed_step(dt: float) -> void:
	world.step(dt)
	process_impacts()
	sweep_projectiles(dt)
	check_settled(dt)


# ============================================================ 伤害结算

func process_impacts() -> void:
	for impact in world.impacts:
		# 双向结算：a 受 b 的撞击、b 受 a 的撞击，各按「对方是不是投射物」记账
		apply_impact(impact.a, impact.b, impact.speed, impact.b.is_projectile())
		apply_impact(impact.b, impact.a, impact.speed, impact.a.is_projectile())
		if impact.speed > 40.0:
			events.impacted.emit({
				"speed": impact.speed,
				"x": impact.x,
				"y": impact.y,
				"a": impact.a.material,
				"b": impact.b.material,
				"hasProjectile": impact.a.is_projectile() or impact.b.is_projectile(),
			})


## defender 受到 attacker 的撞击。
## by_projectile 由调用方传入（H5 是从 attacker.data.projectile 现读的，
## 但 World.solve 之后 impact 载荷里两者等价，这里显式传参以免读已销毁刚体的 data）。
func apply_impact(defender: C1958Body, attacker: C1958Body, speed: float, by_projectile: bool = false) -> void:
	if defender.is_indestructible():
		return
	if attacker.is_static:
		return  # 静态地形不造成伤害
	if defender.removed:
		return

	var damage := C1958Materials.damage_of(attacker.mass, defender.mass, defender.material, speed)
	if damage <= 0.0:
		return
	defender.set_hp(defender.hp() - damage)
	if defender.hp() <= 0.0:
		destroy_body(defender, by_projectile)


func destroy_body(body: C1958Body, by_projectile: bool) -> void:
	if body.removed:
		return
	var material := C1958Materials.get_material(body.material)
	var gained := int(material["score"])
	body.set_hp(0.0)
	world.remove(body)

	score += gained
	if body.material == "target":
		targets_destroyed += 1
	else:
		blocks_destroyed += 1

	events.destroyed.emit({
		"material": body.material,
		"x": body.x,
		"y": body.y,
		"shape": body.shape_name(),
		"r": body.r,
		"w": body.w,
		"h": body.h,
		"vx": body.vx,
		"vy": body.vy,
		"byProjectile": by_projectile,
		"score": gained,
	})
	events.score_changed.emit({"score": score, "delta": gained})


# ============================================================ 投射物与结算

func sweep_projectiles(dt: float) -> void:
	if phase != Phase.FLYING and phase != Phase.SETTLING:
		return
	flight_time += dt
	for projectile in projectiles:
		if projectile.removed:
			continue
		if (
			projectile.x < -300.0
			or projectile.x > float(C1958Levels.WORLD["w"]) + 500.0
			or projectile.y > float(C1958Levels.WORLD["h"]) + 500.0
			or projectile.y < -2000.0
		):
			world.remove(projectile)
			events.projectile_gone.emit({"reason": "out-of-bounds"})


func alive_projectiles() -> Array[C1958Body]:
	var alive: Array[C1958Body] = []
	for projectile in projectiles:
		if not projectile.removed:
			alive.append(projectile)
	return alive


func is_world_quiet() -> bool:
	for body in world.bodies:
		if body.is_static:
			continue
		if body.speed() > REST_SPEED:
			return false
	return true


func check_settled(dt: float) -> void:
	if phase != Phase.FLYING and phase != Phase.SETTLING:
		return
	phase = Phase.SETTLING

	var alive := alive_projectiles()
	var quiet := is_world_quiet()
	var timeout := flight_time > SHOT_TIMEOUT
	var no_projectile := alive.is_empty()

	if no_projectile or quiet or timeout:
		rest_time += dt
	else:
		rest_time = 0.0

	var rest_needed := 0.25 if no_projectile else REST_TIME
	if rest_time >= rest_needed:
		end_shot()


func end_shot() -> void:
	for projectile in projectiles:
		world.remove(projectile)
	projectiles = []
	flight_time = 0.0
	rest_time = 0.0

	events.shot_ended.emit({
		"shotsUsed": shots_used,
		"shotsLeft": shots_left,
		"score": score,
		"targetsLeft": targets_remaining(),
	})

	var remaining := 0
	for body in world.bodies:
		if body.material == "target" and not body.removed:
			remaining += 1

	if remaining == 0:
		win()
	elif shots_left <= 0:
		lose()
	else:
		phase = Phase.READY
		cancel_aim()


func targets_remaining() -> int:
	var n := 0
	for body in world.bodies:
		if body.material == "target":
			n += 1
	return n


# ============================================================ 胜负

func win() -> void:
	score += LEFT_SHOT_BONUS * maxi(0, shots_left)
	phase = Phase.WON
	result = Result.new()
	result.won = true
	result.score = score
	result.stars = stars()
	result.shots_used = shots_used
	result.shots_left = shots_left
	result.targets_destroyed = targets_destroyed
	result.blocks_destroyed = blocks_destroyed
	events.won.emit(result.to_dictionary())


func lose() -> void:
	phase = Phase.LOST
	result = Result.new()
	result.won = false
	result.score = score
	result.stars = 0
	result.shots_used = shots_used
	result.shots_left = 0
	result.targets_destroyed = targets_destroyed
	result.targets_left = targets_remaining()
	result.blocks_destroyed = blocks_destroyed
	events.lost.emit(result.to_dictionary())


## 达到的星级（1~3）。H5 若 thresholds[1] 为 0，从 1 星起步后先升到 2 星；
## 这里逐档比较结果相同：只有一个阈值时只会升到 2 星。
func stars() -> int:
	var thresholds: Array = level.get("starScores", [0, 0, 0])
	var stars_value := 1
	if thresholds.size() > 1 and score >= int(thresholds[1]):
		stars_value = 2
	if thresholds.size() > 2 and score >= int(thresholds[2]):
		stars_value = 3
	return stars_value


# ============================================================ 自动化辅助

## 无渲染地打一发，并推进到该发结算完成。返回结算后的快照。
func auto_shot(angle_deg: float, power_ratio: float, max_seconds: float = 0.0) -> Dictionary:
	aim_with_angle(angle_deg, power_ratio)
	launch()
	var elapsed := 0.0
	var limit := max_seconds if max_seconds > 0.0 else (SHOT_TIMEOUT + 2.0)
	while elapsed < limit:
		update(1.0 / 60.0)
		elapsed += 1.0 / 60.0
		if phase == Phase.READY or phase == Phase.WON or phase == Phase.LOST:
			break
	return snapshot()


func snapshot() -> Dictionary:
	return {
		"phase": phase_name(),
		"score": score,
		"shotsLeft": shots_left,
		"shotsUsed": shots_used,
		"targetsRemaining": targets_remaining(),
		"targetsDestroyed": targets_destroyed,
		"blocksDestroyed": blocks_destroyed,
		"won": phase == Phase.WON,
		"lost": phase == Phase.LOST,
		"stars": stars() if phase == Phase.WON else 0,
	}


func phase_name() -> String:
	return PHASE_NAMES[phase]


# ============================================================ 状态存取（供搜索 / 回放 / 存档校验）

## 序列化可变量。刚体登记表长度固定，故可按索引还原。
## 注意：发射的投射物会追加到登记表，因此状态里也记录了登记表长度。
func save_state() -> Dictionary:
	var bodies: Array = []
	for body in registry:
		bodies.append({
			"x": body.x,
			"y": body.y,
			"vx": body.vx,
			"vy": body.vy,
			"hp": null if body.data.get("hp", null) == null else body.hp(),
			"removed": body.removed,
		})
	return {
		"phase": phase,
		"score": score,
		"shotsLeft": shots_left,
		"shotsUsed": shots_used,
		"targetsDestroyed": targets_destroyed,
		"blocksDestroyed": blocks_destroyed,
		"acc": acc,
		"flightTime": flight_time,
		"restTime": rest_time,
		"bodies": bodies,
	}


func load_state(state: Dictionary) -> void:
	if state.is_empty():
		push_error("C1958Simulation.load_state: 状态为空")
		return

	var states: Array = state["bodies"]
	var base_count := 1 + (level.get("bodies", []) as Array).size()

	# 状态中多出的条目必然是发射过的投射物，按顺序补齐
	while registry.size() < states.size():
		var index := registry.size() - base_count
		var material := C1958Materials.get_material("projectile")
		var projectile := C1958Body.new({
			"id": "projectile_%d" % index,
			"shape": "circle",
			"x": anchor_x,
			"y": anchor_y,
			"r": PROJECTILE_R,
			"mass": projectile_mass,
			"restitution": float(material["restitution"]),
			"friction": float(material["friction"]),
			"material": "projectile",
			"data": {"projectile": true, "hp": INF, "maxHp": INF},
		})
		world.add(projectile)
		registry.append(projectile)

	if states.size() < base_count:
		push_error("C1958Simulation.load_state: 状态与关卡不匹配")
		return

	for i in registry.size():
		var body := registry[i]
		var body_state: Dictionary = states[i]
		body.x = float(body_state["x"])
		body.y = float(body_state["y"])
		body.vx = float(body_state["vx"])
		body.vy = float(body_state["vy"])
		body.removed = bool(body_state["removed"])
		if body.data.get("hp", null) != null and body_state["hp"] != null:
			body.set_hp(float(body_state["hp"]))
		body.contacts = 0
		body.impact_speed = 0.0

	var kept: Array[C1958Body] = []
	for body in registry:
		if not body.removed:
			kept.append(body)
	world.bodies = kept
	world.contacts = []
	world.impacts = []

	phase = state["phase"]
	score = int(state["score"])
	shots_left = int(state["shotsLeft"])
	shots_used = int(state["shotsUsed"])
	targets_destroyed = int(state["targetsDestroyed"])
	blocks_destroyed = int(state["blocksDestroyed"])
	acc = float(state["acc"])
	flight_time = float(state["flightTime"])
	rest_time = float(state["restTime"])

	projectiles = []
	for body in registry:
		if body.is_projectile() and not body.removed:
			projectiles.append(body)

	aim_x = anchor_x
	aim_y = anchor_y
	aim_active = false


## 复制出一个等价模拟器（用于搜索分支）。
func clone() -> C1958Simulation:
	var copy := C1958Simulation.new(level, {"seed": 1, "gravity": world.gravity})
	copy.load_state(save_state())
	return copy
