# 《密信·1958》Godot 原型 —— 界面截图自检（窗口模式下逐屏存 PNG）
#
# 与 screen_smoke.gd 的分工：冒烟查「交互链路」，本脚本查「画面长什么样」——
# 美术位图接入后，静态检查与冒烟都证明不了视觉效果，只能靠真渲染出来的截图。
#
# 用法（必须在窗口模式跑，headless 没有渲染结果）：
#   godot --path cipher-1958-demo res://scenes/debug/screen_shot.tscn
# 产物：user://screen_shots/*.png（macOS 在 ~/Library/Application Support/Godot/app_userdata/...）
extends Node

var _out := ""


func _ready() -> void:
	Save.use_memory_only()
	# 后台启动时窗口被终端盖住，macOS 会节流到不出帧，等 process_frame 就永远等不到
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground()
	_out = ProjectSettings.globalize_path("user://screen_shots")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			_out = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(_out)
	print("截图输出目录：%s" % _out)
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--routes"):
		await _shot_routes()
		print("SHOT_DONE")
		Game.quit(0)
		return
	C1958Missions.use_fixture(C1958Levels.list())
	if OS.get_cmdline_user_args().has("--reply-only"):
		await _shot_replies()
		print("SHOT_DONE")
		Game.quit(0)
		return
	if OS.get_cmdline_user_args().has("--archive-only"):
		await _shot_archive_count(0, "05a_archive_empty")
		await _shot_archive_count(1, "05a_archive_one")
		await _shot_archive()
		await _shot_archive_count(5, "05d_archive_five")
		await _shot_replies()
		print("SHOT_DONE")
		Game.quit(0)
		return
	await _shot_menu()
	await _shot_envelope()
	await _shot_archive_count(0, "05a_archive_empty")
	await _shot_archive_count(1, "05a_archive_one")
	await _shot_archive()
	await _shot_archive_count(5, "05d_archive_five")
	await _shot_settings()
	print("SHOT_DONE")
	Game.quit(0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## 正式发行表的两次来信、三线同桌、全归档与每枚勋章。全程只写内存存档。
func _shot_routes() -> void:
	var main := C1958Missions.ids(C1958Missions.MAIN)
	for id in main.slice(0, 6):
		Save.record_result(id, {"won": true})
	var desk: Node = load(Game.SCENES.menu).instantiate()
	add_child(desk)
	desk.set_process_input(false)
	for route: String in C1958Missions.SIDE_ROUTES:
		await get_tree().create_timer(0.45).timeout
		await _save("invite_" + route)
		desk._accept_invitation()
		await get_tree().create_timer(0.5).timeout
	await _save("desk")
	desk.queue_free()
	await _frames(2)
	for id in C1958Missions.ids():
		Save.record_result(id, {"won": true, "score": 2200, "stars": 3})
	desk = load(Game.SCENES.menu).instantiate()
	add_child(desk)
	await _frames(5)
	await _save("delivered")
	desk.queue_free()
	await _frames(2)
	var archive: Node = load(Game.SCENES.archive).instantiate()
	add_child(archive)
	await _frames(8)
	await _save("case")
	for tab in archive._tabs:
		tab.pressed.emit()
		await _frames(6)
		await _save(tab.name)
	for pin in archive.get_node("Ui/Case/Assembly/Medals").get_children():
		pin.pressed.emit()
		await get_tree().create_timer(0.55).timeout
		await _save(pin.name)
		archive._medal_view.close()
		await archive._medal_view.put_back
	archive.queue_free()
	await _frames(2)


func _save(name: String) -> void:
	# 后台窗口会被系统降频、不再自动出帧；强制画一帧再取图，保证截到当前状态
	RenderingServer.force_draw()
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, name])
	if name == "05d_archive_five" or name == "05d_archive_five_hover":
		var right := image.get_region(Rect2i(740, 530, 270, 190))
		right.resize(810, 570, Image.INTERPOLATE_NEAREST)
		right.save_png("%s/%s_right_detail.png" % [_out, name])
		var front := image.get_region(Rect2i(330, 455, 350, 165))
		front.resize(1050, 495, Image.INTERPOLATE_NEAREST)
		front.save_png("%s/%s_front_detail.png" % [_out, name])
	print("shot: %s" % name)


## 抽信转场有定时器节拍，截图按状态轮询，别用固定帧数撞时机
func _wait_state(node: Node, want: String, max_seconds: float = 6.0) -> void:
	var waited := 0.0
	while waited < max_seconds and str(node.get("state")) != want:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1


func _shot_menu() -> void:
	Save.data["levels"] = {}
	var menu: Node = load("res://scenes/menu/main_menu.tscn").instantiate()
	add_child(menu)
	menu.set_process_input(false)   # 截图固定机位，避免真实指针带动视差让前后两版不可比
	await _frames(12)
	await _save("01_main_menu")
	menu.gear.mouse_entered.emit()
	await _frames(24)
	await _save("01b_main_menu_gear_hover")
	menu.gear.mouse_exited.emit()
	await _frames(6)
	# 截图窗口里真实指针不在信封上，引擎随时可能补发 mouse_exited；先摘掉自动复位，
	# 让暗相/亮相两张截图都稳定停在 hover 状态，拍完再接回。
	menu.envelope.mouse_exited.disconnect(menu.envelope._on_mouse_exited)
	menu.envelope.mouse_entered.emit()
	await _frames(24)
	await _save("01c_main_menu_envelope_hover")
	await get_tree().create_timer(1.55).timeout
	await _save("01c2_main_menu_envelope_breath")
	menu.envelope.mouse_exited.connect(menu.envelope._on_mouse_exited)
	menu.envelope.mouse_exited.emit()
	await _frames(6)
	menu._lift_envelope()
	await get_tree().create_timer(0.26).timeout
	await _save("01d_main_menu_envelope_lift")
	await get_tree().create_timer(0.36).timeout
	await _save("01d2_main_menu_envelope_reveal")
	menu.queue_free()
	await _frames(2)
	# 公文包单独起一个未推近的主界面，拍悬停暗相 / 亮相 / 推近
	var case_menu: Node = load("res://scenes/menu/main_menu.tscn").instantiate()
	add_child(case_menu)
	case_menu.set_process_input(false)
	await _frames(12)
	case_menu.briefcase.mouse_exited.disconnect(case_menu.briefcase._on_mouse_exited)
	case_menu.briefcase.mouse_entered.emit()
	await _frames(24)
	await _save("01e_main_menu_briefcase_hover")
	await get_tree().create_timer(1.55).timeout
	await _save("01e2_main_menu_briefcase_breath")
	case_menu.briefcase.mouse_exited.connect(case_menu.briefcase._on_mouse_exited)
	case_menu.briefcase.mouse_exited.emit()
	await _frames(6)
	case_menu._push_in(case_menu.briefcase.position)
	await get_tree().create_timer(0.27).timeout
	await _save("01f_main_menu_briefcase_push")
	case_menu.queue_free()
	await _frames(2)


func _shot_envelope() -> void:
	Save.data["levels"] = {}
	var envelope: Node = load("res://scenes/menu/envelope.tscn").instantiate()
	add_child(envelope)
	await _frames(12)
	await _save("02_envelope_closeup")
	await get_tree().create_timer(1.55).timeout
	await _save("02b_envelope_breath")
	envelope._on_envelope_clicked()
	await get_tree().create_timer(0.30).timeout
	await _save("03_envelope_opening")
	await get_tree().create_timer(0.44).timeout
	await _save("03b_envelope_white")
	await get_tree().create_timer(1.55).timeout
	await _save("04_envelope_letter")
	envelope.letter_scroll.scroll_vertical = 9999
	await _frames(6)
	await _save("04b_envelope_letter_scrolled")
	envelope._reveal_all()
	await _frames(6)
	envelope.queue_free()
	await _frames(2)


func _shot_archive() -> void:
	Save.data["levels"] = {}
	Save.record_result(1, {"won": true, "score": 1120, "stars": 3, "shots_used": 1})
	Save.record_result(2, {"won": true, "score": 980, "stars": 2, "shots_used": 2})
	Save.record_result(3, {"won": true, "score": 1240, "stars": 3, "shots_used": 2})
	var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(archive)
	await _frames(12)
	await _save("05_archive")
	_check_back_button_pixels(archive)
	# 悬停不靠真实指针：后台窗口的指针位置不可控，直接驱动夹子的悬停状态
	var files := archive.get_node("%FilesBox") as Control
	var card := files.get_child(1) as Button
	card._mouse_inside = true
	card._refresh_pose()
	await get_tree().create_timer(0.35).timeout
	await _save("05b_archive_hover")
	card._mouse_inside = false
	card._refresh_pose()
	await get_tree().create_timer(0.25).timeout
	card.pressed.emit()
	await get_tree().create_timer(0.42).timeout
	await _save("05c_archive_pull")
	await _wait_state(archive, "story")
	await get_tree().create_timer(0.9).timeout
	await _save("06_archive_story")
	archive.queue_free()
	await _frames(2)


## 仅有 visible=true / pressed 信号不足以发现被不透明包口盖住的返回按钮。
func _check_back_button_pixels(archive: Node) -> void:
	RenderingServer.force_draw()
	var shown := get_viewport().get_texture().get_image()
	archive.back_button.visible = false
	RenderingServer.force_draw()
	var hidden := get_viewport().get_texture().get_image()
	archive.back_button.visible = true
	var rect: Rect2i = Rect2i(archive.back_button.get_global_rect())
	var changed := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if shown.get_pixel(x, y) != hidden.get_pixel(x, y):
				changed += 1
	assert(changed > 50, "回书桌按钮被前景遮挡，实渲染看不到文字")
	print("BACK_PIXEL_OK %d 个可见按钮像素" % changed)


func _shot_settings() -> void:
	var settings: Node = load("res://scenes/menu/settings.tscn").instantiate()
	add_child(settings)
	await _frames(12)
	await _save("07_settings")
	settings.queue_free()
	await _frames(2)


## 空档案、单封与全部归档也要看真实遮挡，不能只验三封的构图。
func _shot_archive_count(count: int, shot_name: String) -> void:
	Save.data["levels"] = {}
	for id in range(1, count + 1):
		Save.record_result(id, {"won": true, "score": 1000 + id * 120, "stars": 3, "shots_used": 1})
	var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(archive)
	await _frames(12)
	await _save(shot_name)
	if count == 5:
		_check_occlusion_pixels(archive)
		var guide: Node2D = archive.show_projection_guide()
		await _frames(3)
		await _save(shot_name + "_model")
		guide.queue_free()
		await _frames(2)
		var card := archive.files_box.get_child(0) as C1958ArchiveFolder
		card._mouse_inside = true
		card._refresh_pose()
		await get_tree().create_timer(0.35).timeout
		await _save(shot_name + "_hover")
	archive.queue_free()
	await _frames(2)


## 比较同帧有纸 / 无纸的实渲染像素，包壁区域必须完全一致，不能只看 z_index。
func _check_occlusion_pixels(archive: Node) -> void:
	RenderingServer.force_draw()
	var with_paper := get_viewport().get_texture().get_image()
	archive.files_box.visible = false
	RenderingServer.force_draw()
	var bare_case := get_viewport().get_texture().get_image()
	archive.files_box.visible = true
	RenderingServer.force_draw()
	for source_point in [Vector2(1090, 550), Vector2(1025, 588), Vector2(900, 560)]:
		var screen_point: Vector2 = source_point * C1958ArchiveSpace.ART_SCALE + C1958ArchiveSpace.ART_OFFSET
		var pixel := Vector2i(screen_point.round())
		var actual := with_paper.get_pixelv(pixel)
		var expected := bare_case.get_pixelv(pixel)
		var delta := Vector3(actual.r - expected.r, actual.g - expected.g, actual.b - expected.b).length()
		assert(delta < 0.02, "包壁实渲染像素被纸张污染：%s" % source_point)
	print("RIM_PIXEL_OK 3 处包壁像素与无纸底图一致")


## 所有完成回函默认一页看全；额外用超长文本验证滚动与底部按钮不重叠。
func _shot_replies() -> void:
	for mission in C1958Levels.list():
		var id := int(mission.id)
		Save.data["levels"] = {str(id): {"cleared": true, "stars": 2, "best": 1200}}
		var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
		add_child(archive)
		await _frames(3)
		archive._open_story(id)
		await archive.story_opened
		await _frames(3)
		var bar: VScrollBar = archive.story_scroll.get_v_scroll_bar()
		assert(bar.max_value <= bar.page + 1.0, "当前短回函应在一页完整展示：%d" % id)
		await _save("08_reply_%d" % id)
		archive.queue_free()
		await _frames(2)
	var first: Dictionary = C1958Levels.list()[0]
	var original: Dictionary = first.reply.duplicate(true)
	first.reply.completed = str(first.reply.completed).repeat(24)
	Save.data["levels"] = {str(int(first.id)): {"cleared": true}}
	var long_reply: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(long_reply)
	await _frames(3)
	long_reply._open_story(int(first.id))
	await _wait_state(long_reply, "story")
	assert(str(long_reply.state) == "story", "长回函展开未完成")
	await _frames(3)
	var long_bar: VScrollBar = long_reply.story_scroll.get_v_scroll_bar()
	assert(long_bar.max_value > long_bar.page, "长回函应能在内页滚动")
	assert(long_reply.story_close.get_global_rect().position.y > long_reply.story_scroll.get_global_rect().end.y,
		"长回函不得压住合上按钮")
	long_reply.story_scroll.scroll_vertical = 99999
	await _frames(3)
	await _save("09_reply_long_scrolled")
	first.reply = original
	long_reply.queue_free()
	print("REPLY_PIXEL_OK 全部短回函一页完整；长回函滚动且按钮保持可见")
