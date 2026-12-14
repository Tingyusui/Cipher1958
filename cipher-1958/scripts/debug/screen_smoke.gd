# 《密信·1958》Godot 原型 —— 界面冒烟（逐屏走一遍交互，无渲染）
#
# 与 test_runner.gd 的分工：
#   · test_runner.gd 查「数据与装配」——字体、关卡数据、材质公式、场景能否实例化；
#   · 本脚本查「交互链路」——真的点一下道具 / 切三态 / 翻档案 / 拉滑块 / 暂停 / 结算，
#     再看有没有引擎报错、状态有没有按契约走。
#
# 两个坑（都踩过，写在代码里免得下次再踩）：
#   1）`get_tree()` 在 change_scene_to_file() 之后会变成 null —— 凡是会切场景的动作
#      （点「开始行动」、点「回书桌」），后面就不要再 await 了；
#   2）`get_tree().paused = true` 之后 process_frame / physics_frame 都不再推进 ——
#      暂停状态下 await 帧会永远挂住。
extends Node

var _failures: PackedStringArray = []
var _checks := 0


func _ready() -> void:
	Save.use_memory_only()
	C1958Missions.use_fixture(C1958Levels.list())
	print("======== 《密信·1958》Godot 原型 · 界面冒烟 ========")
	Save.data["levels"] = {}
	Game.letter_id = 2
	await _smoke_menu()
	await _smoke_envelope()
	await _smoke_archive()
	await _smoke_settings()
	await _smoke_level()

	print("--------------------------------------------------")
	if _failures.is_empty():
		print("SMOKE_OK %d 项交互检查全部通过" % _checks)
		Game.quit(0)
		return
	print("SMOKE_FAIL %d/%d 项未通过：" % [_failures.size(), _checks])
	for failure in _failures:
		print("  ✗ %s" % failure)
	Game.quit(1)


func _expect(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(what)


func _frames(count: int = 3) -> void:
	for i in count:
		await get_tree().process_frame


# ============================================================ 主界面

func _smoke_menu() -> void:
	var menu: Node = load("res://scenes/menu/main_menu.tscn").instantiate()
	add_child(menu)
	await _frames(4)
	_expect((menu.backdrop as Node2D).get("texture") != null, "主界面没有加载定稿美术")
	_expect(menu.envelope is C1958MenuHotspot, "信封热区缺失")
	_expect(menu.briefcase is C1958MenuHotspot, "公文包热区缺失")
	_expect(menu.gear is C1958MenuHotspot, "设置齿轮热区缺失")
	_expect((menu.envelope as C1958MenuHotspot).hit_polygon.size() >= 3, "信封热区没有轮廓")
	_expect(not str(menu.envelope.hint).is_empty(), "信封悬停提示为空（M-9）")
	_expect(not str(menu.briefcase.hint).is_empty(), "公文包悬停提示为空（M-9）")
	_expect(str(menu.gear.hint) == "设置", "齿轮悬停提示应为「设置」（M-9）")
	# 齿轮悬停：暖光淡入 + 微转；无渲染帧间隔极小，直接推进 _process 免得等几百帧
	_expect(menu.gear.overlay.texture != null, "齿轮叠层贴图缺失")
	menu.gear.mouse_entered.emit()
	menu.gear._process(0.2)
	_expect(float(menu.gear.get("_hover")) > 0.5, "齿轮悬停没有暖光淡入")
	_expect(absf(menu.gear.overlay.rotation) > 0.0001, "齿轮悬停没有微转")
	menu.gear.mouse_exited.emit()
	menu.gear._process(0.5)
	_expect(is_zero_approx(menu.gear.overlay.rotation), "齿轮移出后没有归位")
	# 点击链路：暂时摘掉真实跳转，确认热区会发出 activated，之后原样接回
	_expect(menu.gear.activated.is_connected(menu._on_gear), "齿轮跳转没有挂上 activated")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var clicked := [false]
	var probe := func() -> void: clicked[0] = true
	menu.gear.activated.connect(probe)
	menu.gear.activated.disconnect(menu._on_gear)
	menu.gear._on_input_event(null, click, 0)
	_expect(clicked[0], "齿轮左键没有发出 activated")
	menu.gear.activated.disconnect(probe)
	menu.gear.activated.connect(menu._on_gear)
	# 信封悬停：轮廓暖光淡入、移出熄灭；点击链路要挂到真实跳转
	_expect(menu.envelope.activated.is_connected(menu._on_envelope), "信封跳转没有挂上 activated")
	menu.envelope.mouse_entered.emit()
	menu.envelope._process(0.2)
	_expect(float(menu.envelope.get("_hover")) > 0.5, "信封悬停没有暖光淡入")
	menu.envelope.mouse_exited.emit()
	menu.envelope._process(0.5)
	_expect(float(menu.envelope.get("_hover")) <= 0.0, "信封移出后暖光没有熄灭")
	# 公文包：与信封共用道具热区脚本；无归档时提示说明，但仍允许进入（M-6）
	_expect(menu.briefcase.activated.is_connected(menu._on_briefcase), "公文包跳转没有挂上 activated")
	_expect(str(menu.briefcase.hint) == "档案尚未归档", "无归档时公文包提示应为「档案尚未归档」（M-6）")
	menu.briefcase.mouse_entered.emit()
	menu.briefcase._process(0.2)
	_expect(float(menu.briefcase.get("_hover")) > 0.5, "公文包悬停没有暖光淡入")
	menu.briefcase.mouse_exited.emit()
	menu.briefcase._process(0.5)
	_expect(float(menu.briefcase.get("_hover")) <= 0.0, "公文包移出后暖光没有熄灭")
	# 指针视差：整张美术应随指针平移（无渲染下帧率很高，多等几帧让 lerp 走出来）
	menu._pointer = Vector2(0.2, 0.25)
	await _frames(60)
	var first: Vector2 = menu.world.position
	menu._pointer = Vector2(0.85, 0.8)
	await _frames(60)
	_expect(menu.world.position.distance_to(first) > 1.0, "主界面没有指针视差（M-1）")
	# 全通关：信封只给提示，不跳转
	for id in range(1, C1958Levels.count() + 1):
		Save.record_result(id, {"won": true, "score": 500, "stars": 1})
	_expect(Save.all_delivered(), "全部通关后 all_delivered 应为真")
	menu.envelope.activated.emit()
	await _frames(1)
	_expect(str(menu.get_node("%Toast").text) == "密信已全部送达", "全通关点信封没有给出提示（M-5）")
	_expect(not menu._transitioning, "全通关点信封不应触发推近过渡（M-5）")
	# 信封浮起：直接调用，不接 _on_envelope，免得无渲染下真的切场景
	Save.data["levels"] = {}
	# 背景已拆为干净底板 + 独立信封层：静止态信封可见，点击后交给抬升架
	_expect(menu.envelope_art.visible and menu.envelope_art.texture != null, "首页缺少独立信封层")
	menu._lift_envelope()
	await get_tree().create_timer(0.15).timeout
	_expect(menu._transitioning, "点信封没有进入浮起过渡")
	var lift := menu.get_node_or_null("EnvelopeLift")
	_expect(lift != null, "信封浮起过渡没有建立覆盖层")
	if lift != null:
		var rig := lift.get_node_or_null("EnvelopeRig") as Node2D
		_expect(rig != null, "浮起过渡缺少信封抬升架")
		if rig != null:
			_expect(rig.scale.x > 0.40602, "浮起过渡没有放大信封")
			var p1crop := rig.get_node_or_null("EnvelopeP1") as Sprite2D
			var p2crop := rig.get_node_or_null("EnvelopeP2") as Sprite2D
			_expect(p1crop != null and p1crop.texture != null, "浮起过渡缺少 P1 信封裁片")
			_expect(p2crop != null and p2crop.texture != null, "浮起过渡缺少 P2 信封裁片")
			_expect(p1crop != null and p1crop.modulate.a > 0.0, "P1 信封裁片不应中途消失")
			_expect(p2crop != null and p2crop.modulate.a > 0.0, "抬起过程中没有淡入 P2 信封")
		var backdrop := lift.get_node_or_null("BackdropP2") as Sprite2D
		_expect(backdrop != null and backdrop.texture != null, "浮起过渡缺少 P2 背景层")
		_expect(backdrop != null and backdrop.modulate.a < 0.01, "P2 背景不应过早盖住桌面")
		var shadow := lift.get_node_or_null("Shadow")
		_expect(shadow == null and not menu.envelope_art.visible, "浮起开始后不应残留补片或独立信封层")
	_expect(not menu.gear.enabled and not menu.briefcase.enabled, "浮起过渡中没有锁住其他热区")
	menu.queue_free()


# ============================================================ 信封特写 P2

func _smoke_envelope() -> void:
	var envelope: Node = load("res://scenes/menu/envelope.tscn").instantiate()
	add_child(envelope)
	await _frames(4)
	_expect(bool(envelope.get("visible")), "信封界面根节点应可见")
	_expect(str(envelope.get("state")) == "sealed", "信封界面初始态应为 sealed（P2）")
	_expect(envelope.backdrop.visible and envelope.envelope.visible, "P2 应显示信封特写")
	_expect(not envelope.letter_stage.visible and not envelope.open_backdrop.visible, "P2 不应提前显示信纸或开封画面")
	_expect(not envelope.back_button.visible, "P2 不应出现常驻返回文字（E-8）")

	# 常亮呼吸：即使未悬停也持续刷新，悬停再加强
	_expect(float(envelope.envelope.idle_strength) > 0.0, "P2 信封缺少常亮呼吸微光")
	_expect(envelope.envelope.is_processing(), "P2 呼吸微光没有持续刷新")
	envelope.envelope.mouse_entered.emit()
	envelope.envelope._process(0.2)
	_expect(float(envelope.envelope.get("_hover")) > 0.5, "P2 信封悬停没有加强暖光")
	envelope.envelope.mouse_exited.emit()

	envelope._play_open()
	_expect(str(envelope.get("state")) == "opening", "点击信封后应进入开封态（P2）")
	_expect(envelope.open_backdrop.visible, "开封态应显示封口上掀的画面")
	envelope._show_letter()
	_expect(str(envelope.get("state")) == "letter", "白屏后应进入密信态")
	_expect(envelope.letter_stage.visible and envelope.letter_bg.visible, "密信态应显示皮革底与信纸")
	_expect(not envelope.backdrop.visible and not envelope.open_backdrop.visible, "密信态不应残留信封")
	_expect(envelope.letter_paper.texture != null, "P3 信纸缺少竖版撕裂信纸位图（E-13）")
	_expect(envelope.back_button.visible, "P3 应出现返回书桌入口")
	_expect(envelope.letter_text.modulate.a < 0.01, "白屏退去前正文不应提前露出（E-7 / E-14）")
	_expect(envelope.start_wax.visible and envelope.start_wax.disabled, "P3 火漆按钮应存在且等正文渐显后才可点")
	_expect(str(envelope.start_wax.label_text) == "开始行动", "P3 火漆按钮应写「开始行动」（E-14）")
	envelope._reveal_all()
	_expect(is_equal_approx(envelope.letter_text.modulate.a, 1.0), "点击信纸应立即显示全文（E-14）")
	_expect(not envelope.start_wax.disabled, "显示全文后火漆按钮应可用")
	var body := str(envelope.letter_body.text)
	for keyword in ["历史背景", "任务", "行动建议"]:
		_expect(body.contains(keyword), "密信三段式缺少「%s」（E-11）" % keyword)

	# E-18：离开时要撤净
	envelope._leave()
	_expect(str(envelope.get("state")) == "sealed", "离开信封界面后应回到 sealed（E-18）")
	envelope.queue_free()


# ============================================================ 档案

func _smoke_archive() -> void:
	# 只留第 1 封已通关，其余未通关
	Save.data["levels"] = {}
	Save.record_result(1, {"won": true, "score": 1120, "stars": 3, "shots_used": 1})
	var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(archive)
	await _frames(4)
	_expect(archive.files_box.get_child_count() == 1, "档案只应出现已归档的那一封（B-3）")
	_expect(not archive.blank_page.visible, "有归档时不应显示空白档案页（M-6）")
	_expect(str(archive.state) == "case", "档案初始应停在包内夹页态（P4）")

	var model_supported := true
	for count in [1, 3, 5, 8, 12]:
		for index in count:
			var origin := C1958ArchiveSpace.paper_origin(index, count)
			model_supported = model_supported and origin.x >= 0.0 \
				and origin.x + C1958ArchiveSpace.PAPER_SIZE.x <= C1958ArchiveSpace.FLOOR_WIDTH \
				and origin.z + C1958ArchiveSpace.PAPER_SIZE.y <= C1958ArchiveSpace.FLOOR_DEPTH
			var support := origin - Vector3(0, C1958ArchiveSpace.PAPER_THICKNESS, 0)
			model_supported = model_supported and C1958ArchiveSpace.project(origin).distance_to(C1958ArchiveSpace.project(support)) < 2.0
	_expect(model_supported, "1～12 份纸夹都必须落在包底范围内且紧贴相邻支撑层")
	_expect(C1958ArchiveSpace.project(Vector3.ZERO).is_equal_approx(C1958ArchiveSpace.FLOOR_CORNERS[0]) \
		and C1958ArchiveSpace.project(Vector3(420, 0, 250)).is_equal_approx(C1958ArchiveSpace.FLOOR_CORNERS[2]),
		"包底四角必须由同一投影校准")
	var rim := PackedVector2Array(C1958ArchiveSpace.FRONT_OCCLUSION)
	_expect(Geometry2D.is_point_in_polygon(Vector2(1090, 550), rim)
		and Geometry2D.is_point_in_polygon(Vector2(1025, 588), rim),
		"右侧壁及右前转角必须遮住纸角，不能沿旧外侧点漏挡")
	_expect(not Geometry2D.is_point_in_polygon(Vector2(900, 545), rim),
		"前沿上方的包内纸面不得被粗略遮挡轮廓吃掉")
	var card := archive.files_box.get_child(0) as C1958ArchiveFolder
	_expect(card != null, "档案夹应使用 C1958ArchiveFolder（P4）")
	if card != null:
		_expect(card.project_uv(Vector2(1, 0)).y > 20.0, "档案夹应由包底投影模型确定斜向（P4）")
		var case_front := archive.get_node_or_null("Ui/Case/Assembly/CaseFront") as Polygon2D
		_expect(case_front != null and case_front.z_index > card.z_index,
				"包口前沿应压在夹子下缘之上（P4）")
		_expect(card._has_point(card.project_uv(Vector2(0.4, 0.5))),
				"透视后纸面内部必须可点击")
		_expect(not card._has_point(card.project_uv(Vector2(0.002, 0.002))),
				"透明边角不得抢占相邻档案的点击")
		card.mouse_entered.emit()
		_expect(not str(archive.get_node("%FolderCaption").text).is_empty(), "悬停档案应提供完整标题与成绩")
		card._process(0.2)
		_expect(float(card.get("_hover")) > 0.5, "档案夹悬停没有亮起轮廓暖光（P4）")
		_expect(card.position.is_equal_approx(card.rest_position) and card.z_index == card._base_z,
				"悬停档案夹应保持原位不抬起（B-5）")
		card.mouse_exited.emit()
		card._process(0.5)
		_expect(float(card.get("_hover")) <= 0.0, "档案夹移出后暖光没有熄灭")

	archive._open_story(1)
	await archive.story_opened
	_expect(str(archive.state) == "story", "抽信动画结束后应进入重读页")
	_expect(archive.story_overlay.visible, "点击档案应展开剧情（B-2）")
	_expect(archive.letter_bg.visible and archive.sheet.visible, "回函应显示皮革底与档案内页（P4）")
	_expect(archive.sheet.get_global_rect().get_center().is_equal_approx(get_viewport().get_visible_rect().get_center()),
		"信纸应停在当前视口中央")
	_expect(archive.text_layer.modulate.a > 0.99, "白屏退去后正文应已渐显完（E-14）")
	_expect((archive.get_node("%Stamp") as Control).visible, "重读页应盖「已完成」印章（P4）")
	_expect(not archive.story_replay.disabled, "重读页的「任务回忆」应可点（B-6）")
	_expect(archive.get_node_or_null("%StoryNext") == null and archive.get_node_or_null("%StoryProgress") == null,
		"单页回函不应有下一页或页码")
	_expect(str(archive.story_body.text).contains("来信收悉") and str(archive.story_body.text).contains("办理回报")
		and str(archive.story_body.text).contains("归档附记"), "档案回函必须与密信三段阅读结构对齐")
	_expect(str(archive.story_body.text).contains(str(C1958Levels.get_level(1).reply.completed)),
		"档案内容必须来自独立完成回函")
	_expect((archive.get_node("%Paper") as TextureRect).texture == C1958ArchiveFolder.FOLDER_ART,
		"档案内页必须使用牛皮档案夹，不能复用撕裂信纸")
	archive.story_close.pressed.emit()
	await archive.story_closed
	_expect(not archive.story_overlay.visible, "点击合上应收起单页回函（B-5）")
	_expect(str(archive.state) == "case", "合上后应回到包内夹页态")

	# 无归档时：空白页 + 说明（M-6）
	Save.data["levels"] = {}
	archive._build_files()
	await _frames(2)
	_expect(archive.blank_page.visible, "无归档时应显示空白档案页（M-6）")
	_expect(archive.files_box.get_child_count() == 0, "无归档时不应残留档案夹（B-3）")
	archive.queue_free()


# ============================================================ 设置

func _smoke_settings() -> void:
	var settings: Node = load("res://scenes/menu/settings.tscn").instantiate()
	add_child(settings)
	await _frames(4)
	settings.sfx_slider.value = 35
	settings.music_slider.value = 45
	settings.quality_option.item_selected.emit(2)
	settings.language_option.item_selected.emit(1)
	await _frames(2)
	_expect(int(Save.settings()["sfx_volume"]) == 35, "音效音量应写进存档")
	_expect(int(Save.settings()["music_volume"]) == 45, "背景音量偏好应写进存档")
	_expect(int(Save.settings()["language"]) == 1, "文字语言偏好应写进存档")
	_expect(get_tree().root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "画质档位应即时应用")
	_expect(settings.stats_label.visible, "保留 Demo 投掷统计")
	settings._reset_progress()
	await _frames(2)
	_expect(int(Save.cleared_count()) == 0, "清空读信记录后不应还有归档")
	_expect(Save.settings() == {"sfx_volume": 35, "music_volume": 45, "quality": 2, "language": 1},
		"清空进度保留全部设置")
	_expect(settings.get_node("%Toast").text == "读信记录已清空", "清档后给出可见反馈")
	settings.queue_free()


# ============================================================ 关卡内

func _smoke_level() -> void:
	Game.level_id = 3
	Save.data["levels"] = {}
	var level: Node = load("res://scenes/game/level.tscn").instantiate()
	add_child(level)
	await _frames(4)
	_expect(level.phase == "ready", "关卡初始应为 ready")
	_expect(level.blocks.targets_left() == 2, "第 3 封密信应有 2 处设施")

	# 瞄准 → 力度环 → 轨迹预测
	level.aim_with_angle(27.0, 0.8)
	await _frames(2)
	_expect(level.power() > 0.7 and level.power() < 0.9, "力度换算不对：%.2f" % level.power())
	_expect(absf(level.launch_angle_deg() - 27.0) < 0.01, "角度换算不对：%.2f" % level.launch_angle_deg())
	var trajectory: PackedVector2Array = level.predict_trajectory()
	_expect(trajectory.size() > 3, "轨迹预测点太少：%d" % trajectory.size())
	# 起点是皮兜（在锚点后方），所以要看整条弧线的最远处 —— 必须朝右前方飞出去
	var farthest := 0.0
	var highest := 0.0
	for point in trajectory:
		farthest = maxf(farthest, point.x)
		highest = maxf(highest, level.anchor.y - point.y)
	_expect(farthest > level.anchor.x + 200.0, "轨迹没有朝右前方：最远 x=%.0f" % farthest)
	# 预测从皮兜出发（比锚点低 ~60px），所以弧高只需为正且可见
	_expect(highest > 8.0, "27° 出手的弹道应有可见弧高：%.0f" % highest)
	level.cancel_aim()
	_expect(level.phase == "ready", "取消瞄准应回到 ready")

	# 暂停菜单：暂停时树要停、菜单要可见
	level.hud.toggle_pause()
	_expect(get_tree().paused, "暂停后 SceneTree 应停住")
	_expect(level.hud.pause_menu.visible, "暂停菜单应可见")
	# 暂停状态下 await 帧会挂住，所以这里不 await，直接恢复
	level.hud.toggle_pause(false)
	await _frames(2)
	_expect(not get_tree().paused, "恢复后 SceneTree 应继续")

	level.hud.toggle_pause(false)
	_expect(not get_tree().paused and not level.hud.pause_menu.visible,
		"重复恢复不能反而打开暂停菜单")

	# 「回到书桌」的退出信号必须真的从 HUD 转发到关卡（此前没人接，点了没反应）。
	# 这里关卡挂在冒烟场景下而不是根场景，所以只应转发、不应切场景。
	var quit_seen := [false]
	level.request_quit.connect(func() -> void: quit_seen[0] = true)
	level.hud.quit_requested.emit()
	_expect(quit_seen[0], "HUD 的退出信号没有转发到关卡（「回到书桌」会失效）")
	_expect(get_tree().current_scene == self, "被实例化成子节点时退出不应切场景")

	# 结算面板
	level.hud.shake(8.0)
	level.hud.show_result({
		"won": true, "score": 2080, "stars": 3, "is_new_best": true,
		"unlocked_level": 4, "shots_used": 1, "targets_destroyed": 2, "blocks_destroyed": 5,
	})
	await _frames(2)
	_expect(level.hud.result_menu.visible, "结算面板应可见")
	level.hud.toggle_pause()
	_expect(level.hud.result_menu.visible and not level.hud.pause_menu.visible,
		"结算时 Esc / 暂停不能把结算界面撤掉")
	_expect(str(level.hud.result_menu.stars.text).contains("★"), "结算应显示星级")
	_expect(str(level.hud.result_menu.note.text).contains("回信已寄出"), "结算措辞应包装（T-1）")
	level.queue_free()
