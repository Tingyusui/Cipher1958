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
	_out = ProjectSettings.globalize_path("user://screen_shots")
	DirAccess.make_dir_recursive_absolute(_out)
	print("截图输出目录：%s" % _out)
	await get_tree().process_frame
	await _shot_menu()
	await _shot_envelope()
	await _shot_archive()
	await _shot_settings()
	print("SHOT_DONE")
	get_tree().quit(0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _save(name: String) -> void:
	# 后台窗口会被系统降频、不再自动出帧；强制画一帧再取图，保证截到当前状态
	RenderingServer.force_draw()
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, name])
	print("shot: %s" % name)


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
	var archive: Node = load("res://scenes/menu/archive.tscn").instantiate()
	add_child(archive)
	await _frames(12)
	await _save("05_archive")
	archive._open_story(1)
	await _frames(8)
	await _save("06_archive_story")
	archive.queue_free()
	await _frames(2)


func _shot_settings() -> void:
	var settings: Node = load("res://scenes/menu/settings.tscn").instantiate()
	add_child(settings)
	await _frames(12)
	await _save("07_settings")
	settings.queue_free()
	await _frames(2)
