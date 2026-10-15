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
#   4）每个界面场景都能实例化、进入场景树、跑一帧（没有脚本报错 / 路径写错）。
extends Node

var _failures: PackedStringArray = []
var _checks := 0


func _ready() -> void:
	print("======== 《密信·1958》Godot 原型 · 静态自检 ========")
	await _check_fonts()
	_check_levels()
	_check_materials()
	await _check_scenes()

	print("--------------------------------------------------")
	if _failures.is_empty():
		print("SELFCHECK_OK %d 项检查全部通过" % _checks)
		get_tree().quit(0)
		return
	print("SELFCHECK_FAIL %d/%d 项未通过：" % [_failures.size(), _checks])
	for failure in _failures:
		print("  ✗ %s" % failure)
	get_tree().quit(1)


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

func _check_levels() -> void:
	var levels := C1958Levels.list()
	_expect(levels.size() == 5, "密信数量应为 5，实际 %d" % levels.size())
	for level in levels:
		var id := int(level.get("id", 0))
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
		var thresholds: Array = level.get("starScores", [])
		var ascending := thresholds.size() == 3 and int(thresholds[0]) < int(thresholds[1]) and int(thresholds[1]) < int(thresholds[2])
		_expect(ascending, "第 %d 封的 starScores 不是递增的三个阈值" % id)


# ============================================================ 材质表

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
	_expect(is_equal_approx(damage, 100.0 * 0.24 * 2.0), "伤害公式不对：%.3f" % damage)
	_expect(C1958Materials.damage_of(2.0, 1.0, "steel", 900.0) == 0.0, "钢材不应受伤")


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
	_expect(str(envelope_instance.get("state")) == "pickup", "信封界面初始状态应为拾起（E-3）")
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
