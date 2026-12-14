# 《密信·1958》Godot 原型 —— 静态自检（字体 / 关卡数据 / 场景装配）
#
# 用法：
#   godot --headless --path cipher-1958-demo res://scenes/debug/test_runner.tscn
#   （或 tools/godot-arena.sh，它会把本脚本与 5 关可通关性一起跑完）
#
# 检查的都是「脚本跑不出来、但一错就会毁掉体验」的东西：
#   1）书法字体真的加载成功，且能排出汉字（G-4）；
#   2）五封密信的数据合法：叙事三段式齐全、旁白不越红线（E-7 / E-8 / E-11 / T-2）；
#   3）材质表与 H5 同名同义（六种材质齐全、公式可算）；
#   4）关键物理手感：钢板挨满力平射只能晃、不能倒（钢材配重的回归探针）；
#   5）每个界面场景都能实例化、进入场景树、跑一帧（没有脚本报错 / 路径写错）。
extends Node

var _failures: PackedStringArray = []
var _checks := 0


func _ready() -> void:
	Save.use_memory_only()
	_check_save()
	_check_release_catalog()
	_check_route_progress()
	C1958Missions.use_fixture(C1958Levels.list())
	print("======== 《密信·1958》Godot 原型 · 静态自检 ========")
	await _check_fonts()
	_check_levels()
	await _check_catalog()
	_check_materials()
	await _check_physics_behavior()
	await _check_scenes()
	await _check_immediate_win()
	await _check_last_shot_settle()
	await _check_walls()

	print("--------------------------------------------------")
	if _failures.is_empty():
		print("SELFCHECK_OK %d 项检查全部通过" % _checks)
		Game.quit(0)
		return
	print("SELFCHECK_FAIL %d/%d 项未通过：" % [_failures.size(), _checks])
	for failure in _failures:
		print("  ✗ %s" % failure)
	Game.quit(1)


func _expect(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(what)


# ============================================================ 字体（G-4）

func _check_fonts() -> void:
	var calligraphy := C1958Fonts.calligraphy()
	_expect(C1958Fonts.has_calligraphy(), "书法字体未能加载（G-4 标题必须用书法体）")
	# 「密」的码位必须有实际宽度，否则说明拿到的只是空壳字体
	var width := C1958Fonts.glyph_width(calligraphy, "密".unicode_at(0), 40)
	_expect(width > 20.0, "书法字体排不出汉字「密」（宽度 %.1f）" % width)
	var body := C1958Fonts.body()
	_expect(C1958Fonts.glyph_width(body, "信".unicode_at(0), 20) > 10.0, "正文字体排不出汉字「信」")
	var theme := ThemeDB.get_project_theme()
	_expect(theme != null, "项目主题 ui/theme.tres 未加载")
	if theme != null:
		_expect(theme.default_font == body, "项目主题的兜底字体不是正文字体")
		var variant: Font = theme.get_font("font", "Calligraphy")
		_expect(variant == calligraphy, "主题里的 Calligraphy 变体不是书法体")
	await get_tree().process_frame


# ============================================================ 关卡数据

func _check_save() -> void:
	_expect(Save.normalize({"version": 999}).is_empty(), "不可读取未知存档版本")
	var restored := Save.normalize({
		"version": 1, "settings": {"sfx_volume": 37.0, "music_volume": 52.0, "quality": 9.0, "language": 1},
		"levels": {"20042": {"cleared": true, "stars": 6.0, "attempts": 2.0},
			"42": {"cleared": "true", "best": "坏值"}, "001": {"cleared": true}},
		"stats": [],
	})
	_expect(restored.levels["20042"].cleared and restored.levels["20042"].stars == 3,
		"旧存档保留稳定 ID，星级限制在 0–3")
	_expect(not restored.levels["42"].cleared and restored.levels["42"].best == 0
		and not restored.levels.has("001"), "损坏字段回退，非标准 ID 不会串档")
	_expect(restored.settings == {"sfx_volume": 37, "music_volume": 52, "quality": 2, "language": 1},
		"保留 Demo 设置并限制画质档位")
	var path := "user://save-check-%d.json" % OS.get_process_id()
	_expect(Save._write_atomic(path, restored), "可以原子写入存档")
	_expect(Save._write_atomic(path, Save.defaults()), "可以原子替换已有存档")
	_expect(Save._read_save(path) == Save.defaults(), "替换后读回完整存档")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check_release_catalog() -> void:
	var ids := C1958Missions.ids()
	var main := C1958Missions.ids(C1958Missions.MAIN)
	_expect(1 not in ids and 5 not in ids, "正式目录不能自动收录弹弓样例")
	_expect(Save.queue_head() == (0 if main.is_empty() else main[0]), "主线发行顺序决定首次投递")
	for id in ids:
		_expect(C1958Missions.get_level(id).scene.begins_with("res://missions/"), "正式场景来自独立任务包")


func _check_route_progress() -> void:
	var main := C1958Missions.ids(C1958Missions.MAIN)
	var gobi := C1958Missions.ids("qp0901")
	var classmates := C1958Missions.ids("flyto")
	if main.size() < 6 or gobi.is_empty() or classmates.is_empty():
		return
	_expect(Save.queue_head("qp0901") == 0 and Save.queue_head("flyto") == 0, "新档没有支线来信")
	for i in main.size():
		var won := Save.record_result(main[i], {"won": true})
		var next := main[i + 1] if i + 1 < main.size() else 0
		_expect(won.unlocked_level == next, "主线只能递送本线下一封")
	_expect(Save.queue_head() == 0 and not Save.all_delivered(), "主线送完仍可领取支线")
	# 模拟上一版没有邀请信字段的磁盘存档。
	Save.data.erase("invitations")
	Save.data = Save.normalize(JSON.parse_string(JSON.stringify(Save.data)))
	for route in ["qp0901", "flyto"]:
		_expect(Save.pending_invitation() == route, "旧档按顺序补发两封邀请信")
		Save.accept_invitation(route)
		Save.data = Save.normalize(JSON.parse_string(JSON.stringify(Save.data)))
	_expect(Save.pending_invitation().is_empty(), "读档保留已收好的邀请")
	for route: String in C1958Missions.SIDE_ROUTES:
		var ids := C1958Missions.ids(route)
		for i in ids.size():
			var id := ids[i]
			Save.record_result(id, {"won": false})
			_expect(Save.queue_head(route) == id and not Save.record(id).cleared, "支线失败不挂章、不推进")
			var first := Save.record_result(id, {"won": true})
			var replay := Save.record_result(id, {"won": true})
			var next := ids[i + 1] if i + 1 < ids.size() else 0
			_expect(first.first_clear and first.unlocked_level == next and Save.queue_head(route) == next,
				"支线完成后只投递本线下一封")
			_expect(not replay.first_clear and replay.unlocked_level == 0 and Save.cleared_count(route) == i + 1,
				"任务回忆不重复挂章或推进")
			_expect(Save.pending_invitation().is_empty() and Save.queue_head() == 0, "回忆不会重发邀请或推进主线")
	_expect(Save.all_delivered(), "三线全部送达")
	Save.reset()
	_expect(Save.data.invitations.is_empty() and Save.cleared_count() == 0 and Save.queue_head() == main[0],
		"清档同时清除来信、档案及勋章")


func _check_levels() -> void:
	var levels := C1958Levels.list()
	_expect(not levels.is_empty(), "当前演示任务目录不应为空")
	_expect(C1958Levels.ids().size() == levels.size(), "目录每项任务必须可按稳定标识读取")
	for level in levels:
		var id := int(level.get("id", 0))
		_expect(typeof(level.id) == TYPE_INT, "目录标识必须归一为整数，不能写出带小数点的存档键")
		var problems := C1958Levels.validate(level)
		_expect(problems.is_empty(), "第 %d 封密信校验未通过：%s" % [id, "; ".join(problems)])
		# 叙事三段式（E-11）
		_expect((level.get("background", {}) as Dictionary).get("zh", []).size() >= 3, "第 %d 封缺少历史背景" % id)
		_expect(not str((level.get("mission", {}) as Dictionary).get("zh", "")).is_empty(), "第 %d 封缺少任务" % id)
		_expect((level.get("strategy", {}) as Dictionary).get("zh", []).size() >= 2, "第 %d 封缺少行动建议" % id)
		# 旁白红线（E-8）
		var narration: Array = (level.get("narration", {}) as Dictionary).get("zh", [])
		_expect(C1958Levels.narration_violations(narration).is_empty(), "第 %d 封旁白越线（E-8）" % id)
		# 星级阈值必须递增（§E-11 结算）
		if bool(level.get("scored", false)):
			var thresholds: Array = level.get("starScores", [])
			var ascending := thresholds.size() == 3 and int(thresholds[0]) < int(thresholds[1]) and int(thresholds[1]) < int(thresholds[2])
			_expect(ascending, "第 %d 封的 starScores 不是递增的三个阈值" % id)


# ============================================================ 材质表

## 非连续标识、增删重排与独立玩法均不应污染存档关联。
func _check_catalog() -> void:
	var original: Array[Dictionary] = C1958Levels.list().duplicate(true)
	var saved := Save.data.duplicate(true)
	var one: Dictionary = original[0].duplicate(true)
	one.id = 7
	one.scored = false
	one.replayable = false
	one.scene = "res://scenes/menu/settings.tscn"
	one.strategy = {"zh": ["先连接相邻线路，再依次点亮标记。", "移动左侧方块，为中央留出空位。"]}
	one.erase("bodies")
	one.erase("shots")
	one.erase("starScores")
	var two: Dictionary = one.duplicate(true)
	two.id = 42
	C1958Missions.use_fixture([one, two])
	Save.data["levels"] = {"7": {"cleared": true}, "1": {"cleared": true}}
	_expect(C1958Missions.get_level(7).id == 7 and C1958Missions.get_level(1).is_empty(),
		"稳定 ID 缺失时不能映射到其他任务")
	_expect(Save.queue_head() == 42 and Save.cleared_count() == 1, "旧的已移除任务不能占用新目录或错配归档")
	C1958Missions.use_fixture([two, one])
	_expect(Save.queue_head() == 42, "重排目录不能改变已有任务的完成标记")
	_expect(C1958Levels.validate(one).is_empty(), "独立玩法不应被要求具有弹弓构件、投掷次数或星级")
	var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(archive)
	await get_tree().process_frame
	archive._open_story(7)
	await archive.story_opened
	_expect(not archive.story_replay.visible, "不可重玩的任务不得展示任务回忆")
	_expect(not str(archive.story_record.text).contains("★") and not str(archive.story_record.text).contains("最好"),
		"无评分玩法的回函不得强制显示星级或分数")
	archive.queue_free()
	await get_tree().process_frame
	Save.record_result(42, {"won": true})
	_expect(Save.all_delivered() and bool(Save.record(42).cleared), "无分数的玩法也能完成并归档")
	C1958Missions.use_fixture([])
	_expect(Save.queue_head() == 0 and Save.cleared_count() == 0, "空目录应安全返回已送达且无归档")
	var merged := C1958Levels.compose(original, [{"id": 42, "scene": one.scene, "reply": one.reply}])
	_expect(merged.size() == 1 and merged[0].id == 42, "目录增减不应自动补回旧的五个演示")
	C1958Missions.use_fixture(original)
	Save.data = saved


func _check_materials() -> void:
	_expect(C1958Materials.ids().size() == 6, "材质数量应为 6，实际 %d" % C1958Materials.ids().size())
	for material_id in ["glass", "wood", "stone", "steel", "target", "projectile"]:
		_expect(C1958Materials.has_material(material_id), "缺少材质 %s" % material_id)
	# 质量公式：面积 × 密度（与 H5 同式）
	var box_area := C1958Materials.area_of({"shape": "box", "w": 40.0, "h": 100.0})
	_expect(is_equal_approx(box_area, 4000.0), "矩形面积公式不对：%.3f" % box_area)
	var circle_area := C1958Materials.area_of({"shape": "circle", "r": 20.0})
	_expect(is_equal_approx(circle_area, PI * 400.0), "圆形面积公式不对：%.3f" % circle_area)
	var wood_mass := C1958Materials.mass_of("wood", {"shape": "box", "w": 40.0, "h": 100.0})
	_expect(is_equal_approx(wood_mass, 4000.0 * 0.0006), "木材质量公式不对：%.4f" % wood_mass)
	# 伤害公式：低于阈值不掉血，超过阈值按 √ 质量比放大
	_expect(C1958Materials.damage_of(2.0, 1.0, "wood", 100.0) == 0.0, "伤害阈值失效")
	var damage := C1958Materials.damage_of(2.0, 1.0, "wood", 220.0)
	_expect(is_equal_approx(damage, 120.0 * 0.30 * 2.0), "伤害公式不对：%.3f" % damage)
	_expect(C1958Materials.damage_of(2.0, 1.0, "steel", 900.0) == 0.0, "钢材不应受伤")


# ============================================================ 物理行为（关键手感）

## 钢材是「地形与机关」：第 5 封同款的 34×220 钢板挨一记满力平射，只能晃、不能倒。
## 直接搭一个最小物理世界（不走关卡场景），免得触发胜负结算写存档。
func _check_physics_behavior() -> void:
	var ground_y := C1958Constants.DEFAULT_GROUND_Y

	var ground := StaticBody2D.new()
	ground.collision_layer = C1958Constants.LAYER_TERRAIN
	ground.collision_mask = 0
	var ground_collider := CollisionShape2D.new()
	var ground_rect := RectangleShape2D.new()
	ground_rect.size = Vector2(C1958Constants.WORLD.x * 3.0, 400.0)
	ground_collider.shape = ground_rect
	ground.add_child(ground_collider)
	ground.position = Vector2(C1958Constants.WORLD.x / 2.0, ground_y + 200.0)
	add_child(ground)

	var plate: C1958Block = load("res://scenes/game/block.tscn").instantiate()
	add_child(plate)
	plate.configure({
		"shape": "box", "material": "steel",
		"x": 640.0, "y": ground_y - 110.0, "w": 34.0, "h": 220.0,
	})
	var plate_home := plate.global_position

	var hit_seen := [false]
	plate.impacted.connect(func(_payload: Dictionary) -> void: hit_seen[0] = true)

	# 满力平射，命中钢板中上部（模拟玩家不越板、直接硬砸）
	var projectile := C1958Projectile.new()
	add_child(projectile)
	projectile.configure(Vector2(300.0, ground_y - 200.0), Vector2(C1958Constants.MAX_SPEED, 0.0))

	# 3 秒物理（无渲染不快进，按真实时间走 120 Hz）；同时记录钢板的速度峰值作碰撞目击
	var peak_speed := 0.0
	for i in 360:
		await get_tree().physics_frame
		peak_speed = maxf(peak_speed, plate.linear_velocity.length())

	_expect(peak_speed > 25.0, "物理行为探针失效：钢板没有被撞到（速度峰值 %.1f）" % peak_speed)
	_expect(hit_seen[0], "钢板被满力击中却没有播报撞击（重构件的撞击反馈不能丢）")
	_expect(absf(plate.rotation) < deg_to_rad(12.0),
		"钢板被满力平射后倾斜 %.1f°（钢材应难被推倒）" % rad_to_deg(plate.rotation))
	_expect(plate.global_position.distance_to(plate_home) < 40.0,
		"钢板被满力平射后移位 %.0f px（钢材应难被推动）" % plate.global_position.distance_to(plate_home))

	projectile.queue_free()
	plate.queue_free()
	ground.queue_free()
	await get_tree().process_frame


# ============================================================ 场景装配

func _check_scenes() -> void:
	# 四个界面场景 + 关卡场景：实例化、进树、跑一帧，确认没有脚本 / 路径错误
	for path in [
		"res://scenes/menu/archive.tscn",
		"res://scenes/menu/settings.tscn",
		"res://scenes/menu/main_menu.tscn",
		"res://scenes/game/level.tscn",
	]:
		_expect(ResourceLoader.exists(path), "场景文件不存在：%s" % path)
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path)
		var instance := scene.instantiate()
		add_child(instance)
		await get_tree().process_frame
		_expect(instance.get_child_count() > 0, "场景没有子节点：%s" % path)
		instance.queue_free()
		await get_tree().process_frame
	# 信封界面依赖存档队首，单独构造一条「有一封待读密信」的前置
	Save.data["levels"] = {}
	Game.letter_id = 1
	var envelope: PackedScene = load("res://scenes/menu/envelope.tscn")
	var envelope_instance := envelope.instantiate()
	add_child(envelope_instance)
	await get_tree().process_frame
	_expect(envelope_instance.get("level") is Dictionary and not (envelope_instance.get("level") as Dictionary).is_empty(),
		"信封界面没有装载密信（E-2 队首推导失败）")
	_expect(str(envelope_instance.get("state")) == "sealed", "信封界面初始状态应为信封特写（P2）")
	envelope_instance.queue_free()
	await get_tree().process_frame
	# 关卡场景必须真的把构件与地面建出来
	Game.level_id = 1
	var level_scene: PackedScene = load("res://scenes/game/level.tscn")
	var level_instance := level_scene.instantiate()
	add_child(level_instance)
	await get_tree().process_frame
	_expect(level_instance.blocks.alive().size() == 4, "第 1 封密信的构件数应为 4，实际 %d" % level_instance.blocks.alive().size())
	_expect(level_instance.blocks.targets_left() == 1, "第 1 封密信应有 1 处设施")
	_expect(level_instance.shots_left == 3, "第 1 封密信的投掷机会应为 3")
	_expect(level_instance.phase == "ready", "关卡初始状态应为 ready")
	level_instance.queue_free()
	await get_tree().process_frame


# ============================================================ 结算时序（E-16）

## 目标全碎必须立刻结算：上一发的余波可能在回到 ready 之后才压碎最后一处设施，
## 不能让玩家为此再投一发。直接销毁全部目标物，验证不出手也判胜。
## _win 会走 Save.record_result 落盘，探针前后快照 / 恢复存档，不污染真实进度。
func _check_immediate_win() -> void:
	Game.level_id = 1
	var scene: PackedScene = load("res://scenes/game/level.tscn")
	var instance := scene.instantiate()
	add_child(instance)
	await get_tree().process_frame
	_expect(instance.phase == "ready", "立即结算探针：开局应为 ready，实际 %s" % instance.phase)

	var saved := Save.data.duplicate(true)
	for block in instance.blocks.alive():
		if block.material_id == "target":
			block.destroy_block(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_expect(instance.phase == "won", "目标清空后应立即结算为 won，实际 %s" % instance.phase)
	Save.data = saved
	Save.save_data()

	instance.queue_free()
	await get_tree().process_frame


## 最后一发必须等全场静止才判负：投射物消失后余波仍可能把失稳结构慢慢压垮，
## 慢半拍倒下的目标不该被误判成失败。在空旷半空钉一颗「永远静不下来」的投射物
## （不用真构件：冻结刚体的速度会参与接触解算，会把碰到的邻居直接砸烂），
## 验证 1 秒内不判负；再把 flight_time 抬过 LAST_SHOT_TIMEOUT，验证超时强制判负。
## _lose 会走 _finish 落盘，探针前后同样快照 / 恢复存档。
func _check_last_shot_settle() -> void:
	Game.level_id = 1
	var scene: PackedScene = load("res://scenes/game/level.tscn")
	var instance := scene.instantiate()
	add_child(instance)
	await get_tree().process_frame
	_expect(instance.phase == "ready", "最后一发探针：开局应为 ready，实际 %s" % instance.phase)

	var saved := Save.data.duplicate(true)
	var restless := C1958Projectile.new()
	instance.add_child(restless)
	restless.configure(Vector2(100.0, 100.0), Vector2.ZERO)
	instance._projectiles.append(restless)
	instance.shots_left = 0
	instance.phase = "settling"
	for i in 120:
		if instance.phase != "settling":
			break
		restless.global_position = Vector2(100.0, 100.0)
		restless.linear_velocity = Vector2(500.0, 0.0)
		await get_tree().physics_frame
	_expect(instance.phase == "settling", "最后一发：场上还有运动物体时不应判负，实际 %s" % instance.phase)

	instance.flight_time = C1958Constants.LAST_SHOT_TIMEOUT + 1.0
	for i in 150:
		if instance.phase != "settling":
			break
		restless.global_position = Vector2(100.0, 100.0)
		restless.linear_velocity = Vector2(500.0, 0.0)
		await get_tree().physics_frame
	_expect(instance.phase == "lost", "最后一发：超时后应强制判负，实际 %s" % instance.phase)
	Save.data = saved
	Save.save_data()

	instance.queue_free()
	await get_tree().process_frame


# ============================================================ 世界边界

## 左右墙 + 天花板必须把投射物拦在摄像机范围（1280×720）内：
## 满力斜上方打一颗，逐帧记录位置，不得越过任何一条边（出界回收是兜底层，不该被用到）。
func _check_walls() -> void:
	Game.level_id = 1
	var scene: PackedScene = load("res://scenes/game/level.tscn")
	var instance := scene.instantiate()
	add_child(instance)
	await get_tree().process_frame

	var ball := C1958Projectile.new()
	instance.add_child(ball)
	ball.configure(Vector2(640.0, 300.0), Vector2(900.0, -1100.0))
	instance._projectiles.append(ball)
	var min_y := INF
	var min_x := INF
	var max_x := -INF
	for i in 240:
		if is_instance_valid(ball):
			min_y = minf(min_y, ball.global_position.y)
			min_x = minf(min_x, ball.global_position.x)
			max_x = maxf(max_x, ball.global_position.x)
		await get_tree().physics_frame
	_expect(min_y >= 0.0, "边界：投射物不应飞出上边界，最低 y=%.1f" % min_y)
	_expect(min_x >= 0.0 and max_x <= C1958Constants.WORLD.x,
		"边界：投射物不应飞出左右边界，x ∈ [%.1f, %.1f]" % [min_x, max_x])

	instance.queue_free()
	await get_tree().process_frame
