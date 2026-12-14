# 《密信·1958》Godot 原型 —— 端到端导航自检（真实走 Game.goto 切场景）
#
# test_runner / screen_smoke 都把场景**实例化成子节点**来验，验不到「切场景」本身 ——
# 「关卡退出后回不了书桌」「信封界面打开后什么也看不见」这类根场景链路问题，
# 只有真的从 A 场景切到 B 场景才暴露。本脚本补这一层：
#
#   关卡 ──HUD 退出信号──▶ 书桌 ──打开信封──▶ 信封界面（必须可见）──「回书桌」──▶ 书桌
#
# 用法：godot --headless --path . res://scenes/debug/nav_probe.tscn
# 输出：NAV_OK n / NAV_FAIL f/n（+ 逐条 ✗），退出码 0 / 1。
extends Node


func _ready() -> void:
	Save.use_memory_only()
	# 驱动器必须挂到 SceneTree 根、与本场景平级：Game.goto 切场景会释放 current_scene，
	# 挂在场景内的节点会跟着死掉，后面的验证就做不完了。
	var driver := _Driver.new()
	driver.name = "NavDriver"
	get_tree().root.add_child.call_deferred(driver)


class _Driver extends Node:
	var _failures: PackedStringArray = []
	var _checks := 0


	func _ready() -> void:
		_run.call_deferred()


	func _expect(condition: bool, what: String) -> void:
		_checks += 1
		if not condition:
			_failures.append(what)


	## 轮询直到当前场景换成 path（切场景是延迟执行，中间会有 current_scene 为空的帧）
	func _wait_scene(path: String, max_frames: int = 300) -> Node:
		for i in max_frames:
			var scene := get_tree().current_scene
			if scene != null and scene.scene_file_path == path:
				return scene
			await get_tree().process_frame
		return null


	## 抽信转场约 2.2s，按真实时间等它走完
	func _wait_story(archive: Node, max_seconds: float = 6.0) -> bool:
		var elapsed := 0.0
		while elapsed < max_seconds:
			if str(archive.get("state")) == "story":
				return true
			await get_tree().create_timer(0.1).timeout
			elapsed += 0.1
		return false


	## 输入经过 Viewport 的命中与 GUI 路由，不直接发 pressed 信号。
	func _click_at(point: Vector2) -> void:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		get_viewport().push_input(motion, true)
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = point
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			get_viewport().push_input(click, true)
		await get_tree().process_frame
		await get_tree().process_frame


	func _click(button: Control) -> void:
		await _click_at(button.get_global_transform_with_canvas() * (button.size * 0.5))


	func _escape() -> void:
		for down in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.physical_keycode = KEY_ESCAPE
			key.pressed = down
			get_viewport().push_input(key, true)
		await get_tree().process_frame


	func _check_framework() -> void:
		Save.data["levels"] = {}
		Game.goto("archive")
		var archive := await _wait_scene(Game.SCENES.archive)
		if archive == null:
			_expect(false, "空档案场景未打开")
			return
		await get_tree().process_frame
		var back: Button = archive.get_node("%BackButton")
		var front: Polygon2D = archive.get_node("Ui/Case/Assembly/CaseFront")
		_expect(back.z_index > front.z_index, "回书桌必须画在包口前景之上")
		_expect(get_viewport().get_visible_rect().encloses(back.get_global_rect()), "返回按钮必须位于可见视口内")
		await _click(back)
		_expect(await _wait_scene(Game.SCENES.menu) != null, "空档案用鼠标点回书桌应返回")

		Save.data["levels"] = {"1": {"cleared": true, "stars": 3, "best": 1200}}
		Game.goto("archive")
		archive = await _wait_scene(Game.SCENES.archive)
		if archive == null:
			return
		await get_tree().process_frame
		var folder: Control = archive.get_node("%FilesBox").get_child(0)
		var point: Vector2 = folder.get_global_transform_with_canvas() * folder.project_uv(Vector2(0.4, 0.4))
		await _click_at(point)
		_expect(str(archive.state) == "pulling", "鼠标命中真实档案纸面应开始抽信")
		var no_flash := true
		var same_sheet: int = archive.sheet.get_instance_id()
		for i in 70:
			no_flash = no_flash and archive.white_flash.modulate.a < 0.01
			if str(archive.state) == "story":
				break
			await get_tree().create_timer(0.03).timeout
		_expect(str(archive.state) == "story" and no_flash, "抽信应完成且逐帧无白屏")
		if str(archive.state) == "story":
			_expect(archive.get_node_or_null("%StoryNext") == null and archive.get_node_or_null("%StoryProgress") == null,
				"档案应只有一页，不得出现下一页或页码")
			_expect(str(archive.story_body.text).contains(str(C1958Missions.get_level(1).reply.completed)),
				"档案必须展示对应任务已完成的回函")
			_expect(archive.sheet.get_instance_id() == same_sheet and archive.white_flash.modulate.a < 0.01,
				"单页回函必须沿用展开的内页且不闪白")
			await _escape()
			for i in 40:
				no_flash = no_flash and archive.white_flash.modulate.a < 0.01
				if str(archive.state) == "case":
					break
				await get_tree().create_timer(0.03).timeout
			_expect(str(archive.state) == "case" and no_flash, "Esc 合上后应无白屏地回到档案列表")
			_expect(not folder.disabled and not archive.back_button.disabled, "合上后夹页及返回必须恢复可点")
		await _escape()
		_expect(await _wait_scene(Game.SCENES.menu) != null, "有档案时 Esc 应返回书桌")

		Save.data["levels"] = {}
		Game.letter_id = 5
		Game.goto("envelope")
		var envelope := await _wait_scene(Game.SCENES.envelope)
		if envelope != null:
			_expect(int(envelope.level.id) == 1, "信封必须读存档队首，不能残留之前回忆的密信")
			await _escape()
			_expect(await _wait_scene(Game.SCENES.menu) != null, "信封特写 Esc 应回书桌")
		Game.open_envelope()
		envelope = await _wait_scene(Game.SCENES.envelope)
		if envelope != null:
			envelope._on_envelope_clicked()
			for i in 80:
				if str(envelope.state) == "letter" and envelope.white_flash.modulate.a < 0.01:
					break
				await get_tree().create_timer(0.02).timeout
			# 长正文的 Control 高度超过视口，点可见滚动区，不能点全文矩形中心。
			await _click(envelope.letter_scroll)
			_expect(is_instance_valid(envelope), "点可见正文不能误触离场按钮")
			if not is_instance_valid(envelope):
				return
			_expect(envelope.letter_text.modulate.a > 0.99 and not envelope.start_wax.disabled,
				"点击滚动正文内部也应立即显示全文并启用开始行动")
			await _escape()
			_expect(await _wait_scene(Game.SCENES.menu) != null, "密信正文 Esc 应回书桌")

		Game.open_settings()
		var settings := await _wait_scene(Game.SCENES.settings)
		if settings != null:
			await _click(settings.get_node("%ResetButton"))
			_expect(settings.confirm_panel.visible, "鼠标点重置信息应打开确认窗口")
			await _escape()
			_expect(is_instance_valid(settings) and not settings.confirm_panel.visible,
				"确认窗口 Esc 只撤销确认，不离开设置")
			await _escape()
			_expect(await _wait_scene(Game.SCENES.menu) != null, "设置页 Esc 应返回来处")
		Save.data["levels"] = {}
		Game.letter_id = 0
		Game.level_id = 0


	## 正式发行表在样板和 Demo 替换目录前验证。只模拟完成记录，取信与回忆走实际热区。
	func _check_routes() -> void:
		var main := C1958Missions.ids(C1958Missions.MAIN)
		var gobi := C1958Missions.ids("qp0901")
		var classmates := C1958Missions.ids("flyto")
		if main.size() < 6 or gobi.is_empty() or classmates.is_empty():
			return
		var desk: Node
		for count: int in [3, 6]:
			var route := "qp0901" if count == 3 else "flyto"
			var first := gobi[0] if count == 3 else classmates[0]
			for i in range(count - 3, count - 1):
				Save.record_result(main[i], {"won": true})
			Game.goto("menu")
			desk = await _wait_scene(Game.SCENES.menu)
			_expect(desk != null and not desk.has_node("Ui/Invitation") and not desk.has_node("World/" + route),
				"主线完成 %d 封时不能提前发出 %s 邀请" % [count - 1, route])

			Save.record_result(main[count - 1], {"won": true})
			Game.goto("menu")
			desk = await _wait_scene(Game.SCENES.menu)
			if desk == null:
				_expect(false, "未回到正式书桌")
				return
			await get_tree().create_timer(0.6).timeout
			var accept := desk.get_node_or_null("Ui/Invitation/Accept") as BaseButton
			_expect(accept != null and accept.is_visible_in_tree(), "完成主线 %d 封后应能收好邀请信" % count)
			if accept == null:
				return
			await _click(accept)
			await get_tree().create_timer(0.6).timeout
			var entry := desk.get_node_or_null("World/" + route) as BaseButton
			_expect(entry != null and entry.is_visible_in_tree(), "收信后应出现 %s 小信封" % route)
			if entry == null:
				return
			await _click(entry)
			var letter := await _wait_scene(Game.SCENES.envelope)
			_expect(letter != null and letter.level.id == first, "%s 信封应投递本线第一封" % route)
			if letter == null:
				return
			_expect(not is_instance_valid(entry) or entry.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"%s 转场残留的小信封不能拦截下一次点击" % route)
			Save.data = Save.normalize(Save.data)
			await _escape()
			desk = await _wait_scene(Game.SCENES.menu)
			_expect(desk != null and not desk.has_node("Ui/Invitation") and desk.has_node("World/qp0901")
				and desk.has_node("World/" + route), "已收好的邀请不重复，已到达的小信封仍可用")
			if desk == null:
				return
			if count == 3:
				Save.record_result(first, {"won": true, "score": 1200, "stars": 2})
				_expect(Save.queue_head() == main[3] and Save.queue_head(route) == (gobi[1] if gobi.size() > 1 else 0),
					"完成戈壁来信只推进戈壁一线")

		if main.size() > 6:
			# 刚从信封返回时先让物理拾取同步新场景的 Area2D。
			await get_tree().create_timer(0.15).timeout
			await _click_at(desk.envelope.global_position)
			var letter := await _wait_scene(Game.SCENES.envelope)
			_expect(letter != null and letter.level.id == main[6], "读过同窗来信后大信封仍应投递主线")
			if letter == null:
				return
			await _escape()
			desk = await _wait_scene(Game.SCENES.menu)
			if desk == null:
				_expect(false, "信封返回书桌失败")
				return
		await get_tree().create_timer(0.15).timeout
		await _click_at(desk.briefcase.global_position)
		await _check_medal(gobi[0])


	func _check_medal(id: int) -> void:
		var archive := await _wait_scene(Game.SCENES.archive)
		if archive == null:
			_expect(false, "未能点开公文包")
			return
		var folders := archive.get_node("%FilesBox")
		_expect(folders.get_child_count() in range(1, 5), "每卷主线档案应有一至四份")
		for folder in folders.get_children():
			_expect(C1958Missions.route_for(folder.level_id) == C1958Missions.MAIN, "支线不能占用主线档案夹")
		_expect(archive.get_node("Ui/Case/Assembly/Medals").get_child_count() == 1, "未完成的勋章不占位")
		await _check_full_case(archive)
		for action in ["PutBack", "Replay"]:
			var medal := archive.get_node_or_null("Ui/Case/Assembly/Medals/Medal%d" % id) as BaseButton
			_expect(medal != null, "已完成的戈壁来信应挂上勋章")
			if medal == null:
				return
			await _click(medal)
			await get_tree().create_timer(0.6).timeout
			var memory := archive.get_node_or_null("Ui/MedalView/Memory") as Label
			_expect(memory != null and memory.is_visible_in_tree() and not memory.text.is_empty(),
				"点开勋章应显示回忆旁白")
			var button := archive.get_node_or_null("Ui/MedalView/" + action) as BaseButton
			_expect(button != null and button.is_visible_in_tree(), "勋章应能放回和重玩")
			if button == null:
				return
			await _click(button)
			if action == "PutBack":
				await get_tree().create_timer(0.6).timeout
				_expect(not is_instance_valid(memory) or not memory.is_visible_in_tree(), "放回后应收起勋章旁白")
		var replay := await _wait_scene(C1958Missions.get_level(id).scene)
		_expect(replay != null and Game.level_id == id, "勋章任务回忆应重进对应支线任务")


	func _check_full_case(archive: Node) -> void:
		for mission_id in C1958Missions.ids():
			Save.record_result(mission_id, {"won": true})
		archive._build_files()
		await get_tree().process_frame
		var archived: Array[int] = []
		for tab in archive._tabs:
			await _click(tab)
			for folder in archive._cards:
				archived.append(folder.level_id)
		_expect(archived == C1958Missions.ids(C1958Missions.MAIN), "索引签可查到每一封主线回函")
		var pins := archive.get_node("Ui/Case/Assembly/Medals").get_children()
		_expect(pins.size() == Save.cleared_count() - archived.size(), "每封支线只挂一枚勋章")
		var names: Array[String] = []
		for pin in pins:
			var corners: Array[Vector2] = pin.screen_corners()
			_expect(corners[1].y > corners[0].y and corners[2].y > corners[3].y,
				"章面上下沿都应顺着包盖缝线向右下方倾斜")
			await _click(pin)
			await get_tree().create_timer(0.5).timeout
			var title: Label = archive.get_node("Ui/MedalView/Title")
			var memory: Label = archive.get_node("Ui/MedalView/Memory")
			var replay: Button = archive.get_node("Ui/MedalView/Replay")
			_expect(title.is_visible_in_tree() and not title.text.is_empty() and title.text not in names,
				"每枚勋章均能独立点开并有专属章名")
			names.append(title.text)
			_expect(not memory.text.is_empty() and memory.get_global_rect().end.y < replay.get_global_rect().position.y,
				"勋章旁白必须在按钮上方完整展示")
			await _escape()
			await get_tree().create_timer(0.4).timeout
			_expect(archive.state == "case" and pin.visible, "Esc 放回原来的勋章")


	func _check_formal_sample() -> void:
		var mission := C1958Missions.load_package("framework/sample")
		_expect(not mission.is_empty(), "正式版应保留最简样板")
		if mission.is_empty():
			return
		if Save.queue_head() != int(mission.id):
			C1958Missions.use_fixture([mission])
		Game.goto("menu")
		var desk := await _wait_scene(Game.SCENES.menu)
		if desk == null:
			_expect(false, "正式书桌未打开")
			return
		desk.envelope.activated.emit()
		_expect(desk.get_node_or_null("EnvelopeLift") != null, "正式样板沿用书桌拾信动画")
		var envelope := await _wait_scene(Game.SCENES.envelope)
		if envelope == null:
			_expect(false, "拾信动画未进入正式样板信封")
			return
		_expect(envelope.state == "sealed" and envelope.level.id == mission.id, "拾信落定后展示样板封口")
		envelope.envelope.activated.emit()
		for i in 100:
			if envelope.state == "letter" and not envelope.start_wax.disabled:
				break
			await get_tree().create_timer(0.025).timeout
		_expect(envelope.state == "letter" and not envelope.start_wax.disabled
			and envelope.letter_text.modulate.a > 0.99, "拆封动画结束后正文渐显且开始行动可点")
		await _click(envelope.start_wax)
		var sample := await _wait_scene(mission.scene)
		if sample == null:
			_expect(false, "开始行动未进入样板")
			return
		_expect(not is_instance_valid(envelope), "信封、信纸和转场随场景离开")
		await _click(sample.get_node("%SignButton"))
		var result: C1958MissionResult = sample.get_node("Result")
		_expect(result.visible and result.title.text == "任务达成" and not result.score.visible,
			"样板显示共用结算，隐藏战果")
		_expect(Save.record(mission.id).cleared, "样板签收后写入已完成记录")
		await _click(result.get_node("%DeskButton"))
		desk = await _wait_scene(Game.SCENES.menu)
		if desk == null:
			_expect(false, "结算没有返回书桌")
			return
		desk.briefcase.activated.emit()
		var archive := await _wait_scene(Game.SCENES.archive)
		if archive == null:
			_expect(false, "书桌公文包没有打开")
			return
		var folder: Control = archive.get_node("%FilesBox").get_child(0)
		var point: Vector2 = folder.get_global_transform_with_canvas() * folder.project_uv(Vector2(0.4, 0.4))
		await _click_at(point)
		_expect(await _wait_story(archive), "样板档案抽出并打开单页回函")
		_expect(archive.story_body.text.contains(mission.reply.completed), "样板归档展示自己的完成回函")
		await _click(archive.story_replay)
		sample = await _wait_scene(mission.scene)
		_expect(sample != null and not sample.get_node("Result").visible, "从样板回函重玩时重新开始")

	func _run() -> void:
		print("======== 《密信·1958》Godot 原型 · 端到端导航 ========")
		# 不依赖磁盘存档：内存里清空，保证队首是第一封
		Save.data["levels"] = {}
		Game.letter_id = 0
		Game.level_id = 0

		await _check_routes()
		Save.use_memory_only()
		await _check_formal_sample()
		C1958Missions.use_fixture(C1958Levels.list())
		await _check_framework()

		var original: Array[Dictionary] = C1958Levels.list().duplicate(true)
		var alternate: Dictionary = original[0].duplicate(true)
		alternate.id = 42
		alternate.scene = "res://scenes/menu/settings.tscn"
		alternate.scored = false
		C1958Missions.use_fixture([alternate])
		Game.start_level(42)
		var routed := await _wait_scene(alternate.scene)
		_expect(routed != null and Game.level_id == 42, "不同玩法必须按任务独立场景路由，不能按数组下标或固定弹弓场景")
		if routed != null:
			var outsider := Node.new()
			add_child(outsider)
			_expect(Game.finish_mission(outsider, true).is_empty(), "场景外节点不能写入任务结果")
			outsider.queue_free()
			_expect(not Game.finish_mission(routed, false).is_empty(), "失败可以结算")
			_expect(Game.finish_mission(routed, true).is_empty(), "单次尝试只允许上报一次")
			_expect(not Save.record(42).cleared, "失败不会归档")
			_expect(Game.restart_mission(routed), "允许独立重开")
			routed = await _wait_scene(alternate.scene)
			if routed != null:
				_expect(not Game.finish_mission(routed, true, {"score": 150, "stars": 3}).is_empty(),
					"重开后可以完成")
				_expect(Save.record(42).cleared and Save.record(42).attempts == 2
					and Save.record(42).best == 0, "成功归档，无评分任务忽略分数")
				Game.leave_mission(routed)
				_expect(await _wait_scene(Game.SCENES.menu) != null, "独立任务可以回到书桌")
		C1958Missions.use_fixture(original)
		Save.data["levels"] = {}
		Game.level_id = 0

		# ① 关卡 → 书桌：HUD 的退出信号要真的把关卡切回主界面
		Game.goto("level")
		var level := await _wait_scene("res://scenes/game/level.tscn")
		_expect(level != null, "Game.goto(\"level\") 没有切到关卡场景")
		if level != null:
			for i in 3:
				await get_tree().process_frame
			_expect(str(level.get("phase")) == "ready", "关卡初始应为 ready")
			(level.get_node("Hud") as Node).emit_signal("quit_requested")
			var desk := await _wait_scene("res://scenes/menu/main_menu.tscn")
			_expect(desk != null, "关卡内触发退出后应回到书桌")

		# ② 书桌 → 信封界面：打开后整个界面（含信封道具）必须真的可见
		Game.open_envelope()
		var envelope := await _wait_scene("res://scenes/menu/envelope.tscn")
		_expect(envelope != null, "书桌打开信封界面失败（队首密信缺失？）")
		if envelope != null:
			_expect((envelope as Node2D).visible, "信封界面根节点不可见（打开后看不到信封与桌面）")
			_expect((envelope.get_node("Envelope") as Node2D).visible, "信封界面里的信封道具不可见")
			# ③ 「回书桌」按钮走真实 pressed 信号回主界面
			(envelope.get_node("%BackButton") as Button).pressed.emit()
			var back := await _wait_scene("res://scenes/menu/main_menu.tscn")
			_expect(back != null, "信封界面「回书桌」应返回主界面")

		# ④ 档案 → 任务回忆：已通关密信的剧情浮层里点「任务回忆」要真进对应关卡（B-6）
		Save.data["levels"] = {"2": {"cleared": true, "stars": 2, "best": 1500}}
		Game.level_id = 0
		Game.goto("archive")
		var archive := await _wait_scene("res://scenes/menu/archive.tscn")
		_expect(archive != null, "Game.goto(\"archive\") 没有切到档案场景")
		if archive != null:
			var files_box := archive.get_node("%FilesBox") as Control
			_expect(files_box.get_child_count() == 1, "只归档了第 2 封，档案应恰好一份")
			if files_box.get_child_count() == 1:
				(files_box.get_child(0) as Button).pressed.emit()
				_expect(await _wait_story(archive), "点开档案后重读页没有完成抽信转场")
				var overlay := archive.get_node("%StoryOverlay") as Control
				_expect(overlay.visible, "点开档案后重读页应可见")
				var replay := archive.get_node("%StoryReplay") as Button
				_expect(replay != null and replay.visible and not replay.disabled,
						"重读页里应有可用的「任务回忆」按钮")
				replay.pressed.emit()
				var replayed := await _wait_scene("res://scenes/game/level.tscn")
				_expect(replayed != null and Game.level_id == 2, "任务回忆应进入第 2 封对应的关卡")

		print("--------------------------------------------------")
		if _failures.is_empty():
			print("NAV_OK %d 项端到端导航检查全部通过" % _checks)
			Game.quit(0)
			return
		print("NAV_FAIL %d/%d 项未通过：" % [_failures.size(), _checks])
		for failure in _failures:
			print("  ✗ %s" % failure)
		Game.quit(1)
