# 《密信·1958》—— 黑风口任务控制器
extends Node2D

const Constants := preload("constants.gd")
const Blocks := preload("blocks.gd")
const Projectile := preload("projectile.gd")

@onready var backdrop: Node2D = $Backdrop
@onready var blocks: Blocks = $Blocks
@onready var aim_guide: Node2D = $AimGuide
@onready var particles: Node2D = $Particles
@onready var slingshot_base: StaticBody2D = $SlingshotBase
@onready var hud: CanvasLayer = $Hud
@onready var camera: Node2D = $Camera

var level: Dictionary = {}
var ground_y := Constants.DEFAULT_GROUND_Y
var anchor := Constants.DEFAULT_ANCHOR

var phase := "intro"
var shots_total := 3
var shots_left := 3
var shots_used := 0
var score := 0
var blocks_destroyed := 0
var targets_destroyed := 0
var targets_total := 0

var aim := Constants.DEFAULT_ANCHOR
var dragging := false
var rest_time := 0.0
var flight_time := 0.0
var result: Dictionary = {}

var _projectiles: Array[Projectile] = []
var _winds: Array = []
var _sound_budget := 0
var _sound_timer := 0.0
var _rng := RandomNumberGenerator.new()
var _ended := false


func _ready() -> void:
	_rng.seed = 19581016
	level = JSON.parse_string(FileAccess.get_file_as_string(
		"res://missions/qp0901/black-wind-gap/mission.json"))
	_winds = level["wind"]["shots"]
	ground_y = float(level.get("groundY", Constants.DEFAULT_GROUND_Y))
	backdrop.ground_y = ground_y
	_setup_ground()
	blocks.block_destroyed.connect(_on_block_destroyed)
	blocks.block_impacted.connect(_on_block_impacted)
	aim_guide.anchor = anchor
	aim_guide.ground_y = ground_y

	blocks.spawn(level["bodies"])
	targets_total = blocks.targets_left()
	shots_total = int(level["shots"])
	shots_left = shots_total
	_sync_hud()
	_sync_guide()
	_begin_intro()


func _begin_intro() -> void:
	phase = "intro"
	_sync_hud()
	_sync_guide()
	await camera.play_intro()
	if not is_inside_tree():
		return
	phase = "ready"
	_sync_hud()
	_sync_guide()


func _setup_ground() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(Constants.WORLD_WIDTH * 3.0, 400.0)
	($Ground/CollisionShape2D as CollisionShape2D).shape = shape
	$Ground.position = Vector2(Constants.WORLD_WIDTH / 2.0, ground_y + 200.0)
	# 弹弓底座：只在**地面以下**留一小截静态木桩，视觉上接住木架。
	# 高度必须压在皮兜下方：H5 的「木架」只是画出来的，Godot 这边一旦给它碰撞体，
	# 仰角较小的发射会立刻撞在自己脚上（实测 9° 出弹时被弹回）。
	var base_shape := RectangleShape2D.new()
	base_shape.size = Vector2(26.0, 40.0)
	($SlingshotBase/CollisionShape2D as CollisionShape2D).shape = base_shape
	slingshot_base.position = Vector2(anchor.x, ground_y + 18.0)
	_setup_walls()


## 世界边界：左右墙 + 天花板，把构件 / 投射物 / 目标都拦在摄像机范围（1280×720）内。
## 出界回收（_recycle_out_of_bounds）仍然保留，作为墙没拦住的兜底。
func _setup_walls() -> void:
	# 左右墙：厚 100，从天花板以上一路插到地面以下，贴在世界外沿
	for x in [-50.0, Constants.WORLD_WIDTH + 50.0]:
		_make_wall(Vector2(100.0, 4000.0), Vector2(x, Constants.WORLD.y / 2.0 - 1000.0))
	# 天花板：与地面同宽，贴在世界顶沿
	_make_wall(Vector2(Constants.WORLD_WIDTH * 3.0, 100.0), Vector2(Constants.WORLD_WIDTH / 2.0, -50.0))


func _make_wall(size: Vector2, center: Vector2) -> void:
	var wall := StaticBody2D.new()
	var box := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	box.shape = rect
	wall.add_child(box)
	wall.position = center
	add_child(wall)


func _sync_hud() -> void:
	hud.set_state({
		"score": score,
		"shots_left": shots_left,
		"shots_total": shots_total,
		"targets_left": blocks.targets_left(),
		"letter": level["title"]["zh"],
	})


func _sync_guide() -> void:
	aim_guide.phase_name = phase
	aim_guide.pouch = aim
	aim_guide.power = power()
	aim_guide.angle_deg = launch_angle_deg()
	aim_guide.visible_aids = (phase == "ready" or phase == "aiming") and not is_storm(current_wind())
	aim_guide.trajectory = predict_trajectory() if (dragging and aim_guide.visible_aids) else PackedVector2Array()
	aim_guide.hit_point = _last_hit_point if not aim_guide.trajectory.is_empty() else Vector2.INF
	aim_guide.queue_redraw()


# ============================================================ 瞄准与发射

func drag_vector() -> Vector2:
	return aim - anchor


func power() -> float:
	return clampf(drag_vector().length() / Constants.MAX_DRAG, 0.0, 1.0)


func launch_velocity() -> Vector2:
	var pull := anchor - aim
	var length := pull.length()
	if length < 0.000001:
		return Vector2.ZERO
	return pull / length * (clampf(length / Constants.MAX_DRAG, 0.0, 1.0) * Constants.MAX_SPEED)


func launch_angle_deg() -> float:
	var velocity := launch_velocity()
	if velocity == Vector2.ZERO:
		return 0.0
	return rad_to_deg(atan2(-velocity.y, velocity.x))


func aim_at(point: Vector2) -> void:
	if phase != "ready" and phase != "aiming":
		return
	aim = anchor + (point - anchor).limit_length(Constants.MAX_DRAG)
	phase = "aiming"
	_sync_guide()


func cancel_aim() -> void:
	aim = anchor
	phase = "ready"
	dragging = false
	_sync_guide()


## 发射！返回是否成功。
func launch() -> bool:
	if phase != "ready" and phase != "aiming":
		return false
	var velocity := launch_velocity()
	if velocity.length() < 0.000001 or drag_vector().length() < Constants.MIN_DRAG:
		cancel_aim()
		return false

	var projectile := Projectile.new()
	add_child(projectile)
	projectile.configure(aim, velocity)
	projectile.hit.connect(_on_projectile_hit)
	projectile.constant_force = wind_vector(current_wind()) * projectile.mass
	var stop_wind := func(_body: Node) -> void:
		projectile.constant_force = Vector2.ZERO
	projectile.body_entered.connect(stop_wind, CONNECT_ONE_SHOT)
	_projectiles.append(projectile)

	shots_used += 1
	shots_left -= 1
	phase = "flying"
	flight_time = 0.0
	rest_time = 0.0
	dragging = false
	camera.follow_projectile(projectile)
	Sfx.play("launch")
	particles.call("dust", aim, 0.5)
	_sync_hud()
	_sync_guide()
	return true


# ============================================================ 每帧推进

func _physics_process(delta: float) -> void:
	# 音效预算：每 1/8 秒最多 3 声撞击（与 H5 的 controller 一致）
	_sound_timer += delta
	if _sound_timer > Constants.IMPACT_SOUND_WINDOW:
		_sound_timer = 0.0
		_sound_budget = Constants.IMPACT_SOUND_BUDGET

	# 胜利不等下一发：上一发的余波可能在回到 ready 后才压碎最后一处设施
	# （结构失稳是持续过程），目标清空即结算，不要求玩家再投一发。
	if not _ended and targets_total > 0 and blocks.targets_left() == 0:
		dragging = false
		_win()
		return

	if phase == "flying" or phase == "settling":
		flight_time += delta
		_recycle_out_of_bounds()
		_check_settled(delta)


func _check_settled(delta: float) -> void:
	phase = "settling"
	var last_shot := shots_left <= 0
	# 最后一发的「构件静止」按字面来（阈值 0）：缓慢倾塌的构件线速度可能长期低于
	# REST_SPEED，按 26px/s 判定会把还在倒的结构误当静止、提前判负；
	# 阈值 0 下只有引擎确认睡着（sleeping）或速度精确归零才算静止。
	# 投射物不在此列：它 can_sleep=false 永远不会睡着，停在地上也会微抖，
	# 仍按 REST_SPEED 判定，否则每次失败都要干等 60 秒兜底。
	var block_speed: float = 0.0 if last_shot else Constants.REST_SPEED
	var quiet := blocks.is_quiet(block_speed) and _projectiles_quiet(Constants.REST_SPEED)
	var timeout := flight_time > (Constants.LAST_SHOT_TIMEOUT if last_shot else Constants.SHOT_TIMEOUT)
	var no_projectile := _alive_projectiles().is_empty()

	# 最后一发不走「投射物消失即静息」的捷径：余波可能还在把失稳的结构慢慢压垮，
	# 必须等全场真正静止（或超时兜底）才结算，否则慢半拍倒下的目标会被误判成失败。
	if (no_projectile and not last_shot) or quiet or timeout:
		rest_time += delta
	else:
		rest_time = 0.0

	var needed := Constants.REST_TIME_NO_PROJECTILE if (no_projectile and not last_shot) else Constants.REST_TIME
	if rest_time >= needed:
		_end_shot()


func _projectiles_quiet(rest_speed: float) -> bool:
	for projectile in _alive_projectiles():
		if projectile.sleeping:
			continue
		if projectile.linear_velocity.length() > rest_speed:
			return false
	return true


func _alive_projectiles() -> Array[Projectile]:
	var out: Array[Projectile] = []
	for projectile in _projectiles:
		if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
			out.append(projectile)
	return out


func _recycle_out_of_bounds() -> void:
	var margin := Constants.OUT_OF_BOUNDS_MARGIN
	for projectile in _alive_projectiles():
		var p := projectile.global_position
		if p.x < -margin or p.x > Constants.WORLD_WIDTH + margin \
				or p.y > Constants.WORLD.y + margin or p.y < -2000.0:
			projectile.queue_free()
	# 构件掉出世界也回收（H5 只回收投射物，但掉出去的构件留着会白白占物理步）
	for block in blocks.alive():
		if block.global_position.y > Constants.WORLD.y + 400.0:
			block.destroy_block(false)


func _end_shot() -> void:
	for projectile in _alive_projectiles():
		projectile.queue_free()
	_projectiles.clear()
	flight_time = 0.0
	rest_time = 0.0

	if blocks.targets_left() == 0:
		_win()
	elif shots_left <= 0:
		_lose()
	else:
		_return_to_sling()
	_sync_hud()


func _return_to_sling() -> void:
	phase = "returning"
	dragging = false
	aim = anchor
	_sync_hud()
	_sync_guide()
	await camera.return_to_sling()
	if _ended or not is_inside_tree():
		return
	phase = "ready"
	_sync_hud()
	_sync_guide()
	if shots_left == 1 and is_storm(current_wind()):
		hud.show_storm_warning()


# ============================================================ 记分与胜负

func _on_block_destroyed(payload: Dictionary) -> void:
	var gained := int(payload.get("score", 0))
	score += gained
	if str(payload.get("material", "")) == "target":
		targets_destroyed += 1
	else:
		blocks_destroyed += 1
	var position: Vector2 = payload.get("position", Vector2.ZERO)
	particles.call("debris", str(payload.get("material", "wood")), position, _rng)
	particles.call("score_text", position, gained, str(payload.get("material", "")))
	Sfx.destroyed(str(payload.get("material", "wood")))
	if str(payload.get("material", "")) == "target":
		hud.call("shake", 9.0)
	else:
		hud.call("shake", 5.0)
	_sync_hud()


func _on_block_impacted(payload: Dictionary) -> void:
	var speed := float(payload.get("speed", 0.0))
	if speed < 90.0:
		return
	var strength := minf(1.0, speed / 900.0)
	if _sound_budget > 0:
		Sfx.hit(speed)
		_sound_budget -= 1
	particles.call("dust", payload.get("position", Vector2.ZERO), strength * 0.8)
	if strength > 0.55:
		hud.call("shake", strength * 7.0)


func _on_projectile_hit(payload: Dictionary) -> void:
	var speed := float(payload.get("speed", 0.0))
	particles.call("dust", payload.get("position", Vector2.ZERO), clampf(speed / 700.0, 0.2, 1.0))


func _win() -> void:
	if _ended:
		return
	_ended = true
	score += Constants.LEFT_SHOT_BONUS * maxi(0, shots_left)
	phase = "won"
	result = {
		"won": true,
		"score": score,
		"stars": stars(),
		"shots_used": shots_used,
		"shots_left": shots_left,
		"targets_destroyed": targets_destroyed,
		"blocks_destroyed": blocks_destroyed,
	}
	Sfx.play("win")
	_finish()


func _lose() -> void:
	if _ended:
		return
	_ended = true
	phase = "lost"
	result = {
		"won": false,
		"score": score,
		"stars": 0,
		"shots_used": shots_used,
		"shots_left": 0,
		"targets_destroyed": targets_destroyed,
		"targets_left": blocks.targets_left(),
		"blocks_destroyed": blocks_destroyed,
	}
	Sfx.play("lose")
	_finish()


func stars() -> int:
	var thresholds: Array = level.get("starScores", [0, 0, 0])
	var value := 1
	if thresholds.size() > 1 and score >= int(thresholds[1]):
		value = 2
	if thresholds.size() > 2 and score >= int(thresholds[2]):
		value = 3
	return value


func _finish() -> void:
	_sync_guide()
	var outcome := Game.finish_mission(self, bool(result["won"]), result)
	result.merge(outcome, true)
	await get_tree().create_timer(0.7).timeout
	# 等待期间玩家可能已从暂停菜单退回书桌（本场景随切场景被释放），别再碰 HUD
	if not is_inside_tree():
		return
	hud.call("show_result", result)


# ============================================================ 轨迹预测

var _last_hit_point := Vector2.INF


func _current_shot_index() -> int:
	return shots_used - 1 if phase == "flying" or phase == "settling" else shots_used


func current_wind() -> Dictionary:
	return _wind_at(_current_shot_index())


func _wind_at(index: int) -> Dictionary:
	if index < 0 or index >= _winds.size():
		return {}
	return _winds[index]


func wind_vector(wind: Dictionary) -> Vector2:
	return Vector2(float(wind.get("ax", 0.0)), float(wind.get("ay", 0.0)))


func is_storm(wind: Dictionary) -> bool:
	return bool(wind.get("storm", false))


func predict_trajectory() -> PackedVector2Array:
	var points := PackedVector2Array()
	_last_hit_point = Vector2.INF
	if is_storm(current_wind()):
		return points
	var velocity := launch_velocity()
	if velocity == Vector2.ZERO:
		return points
	var acceleration := wind_vector(current_wind())
	acceleration.y += float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)) * Constants.GRAVITY_SCALE
	var position := aim
	var step := 0
	var limit := Constants.PREDICT_POINTS * Constants.PREDICT_STRIDE * 3
	var pad := Constants.PROJECTILE_R * 0.9
	while step < limit and points.size() < Constants.PREDICT_POINTS:
		velocity += acceleration * Constants.FIXED_DT
		position += velocity * Constants.FIXED_DT
		if step % Constants.PREDICT_STRIDE == 0:
			points.append(position)
			if position.x < -40.0 or position.x > Constants.WORLD_WIDTH + 200.0 \
					or position.y > Constants.WORLD.y + 100.0:
				break
			if blocks.hit_at(position, pad) != null:
				_last_hit_point = position
				break
		step += 1
	return points


# ============================================================ 输入

func _unhandled_input(event: InputEvent) -> void:
	if phase == "won" or phase == "lost":
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			_try_grab(_screen_to_world((event as InputEventMouseButton).position))
		elif dragging:
			dragging = false
			launch()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging:
		aim_at(_screen_to_world((event as InputEventMouseMotion).position))
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_try_grab(_screen_to_world(touch.position))
		elif dragging:
			dragging = false
			launch()
	elif event is InputEventScreenDrag and dragging:
		aim_at(_screen_to_world((event as InputEventScreenDrag).position))


func _screen_to_world(point: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * point


func _try_grab(point: Vector2) -> void:
	if phase != "ready" and phase != "aiming":
		return
	if point.distance_to(anchor) > Constants.GRAB_RADIUS:
		return
	dragging = true
	aim_at(point)
	Sfx.play("stretch")
