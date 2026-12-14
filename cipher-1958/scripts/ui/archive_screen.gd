# 《密信·1958》Godot 原型 —— 公文包界面（档案）
#
# PDF 手稿 P4：
#   · 横版校史档案夹插在包底斜向层叠，支线勋章挂在后盖；
#   · 鼠标悬停时仅沿夹子轮廓亮起暖光并呼吸（与信封 P2 同款），夹子保持原位不抽出；
#   · 点击后同一张档案内页连续抽出，落定后显示正文，全程不闪白；
#     档案内页上有「已完成」印章，一页看完任务完成回函，也可「任务回忆」重进关卡。
#
# README 第 4.1 节：
#   · 只收已归档（已通关）的密信，未通关的完全不出现（B-3，与 E-2 一致）；
#   · 每份档案含完成记录，评分仅对相应玩法展示（B-4）；
#   · 文件夹可抽出 / 推入，点击展开任务完成回函（B-2 / B-5）；
#   · 一份都没有时是一张空白档案页 +「档案尚未归档」，不是禁用态（M-6）；
#   · 「任务回忆」放在「合上」的下方正中（B-6）。
extends Node2D

signal story_opened
signal story_closed

const ROOM_SIZE := Vector2(1280, 720)
const CARD_SIZE := Vector2(240, 180)
const SHEET_SIZE := Vector2(940, 626)
const SHEET_REST_ROT := 0.0
const VOLUME_SIZE := 4
const Medal := preload("res://scripts/ui/mission_medal.gd")
const MedalView := preload("res://scripts/ui/medal_view.gd")
const MedalPin := preload("res://scripts/ui/pinned_medal.gd")
const SideEnvelope := preload("res://scripts/ui/side_envelope.gd")

@onready var case_layer: Control = %Case
@onready var files_box: Control = %FilesBox
@onready var blank_page: Control = %BlankPage
@onready var header_count: Label = %HeaderCount
@onready var back_button: Button = %BackButton
@onready var story_overlay: Control = %StoryOverlay
@onready var letter_bg: Control = %LetterBg
@onready var story_stage: Control = %StoryStage
@onready var sheet: Control = %Sheet
@onready var text_layer: Control = %TextLayer
@onready var story_title: Label = %StoryTitle
@onready var story_record: Label = %StoryRecord
@onready var story_body: RichTextLabel = %StoryBody
@onready var story_scroll: ScrollContainer = %StoryScroll
@onready var story_close: Button = %StoryClose
@onready var story_replay: Button = %StoryReplay
@onready var dimmer: ColorRect = %Dimmer
@onready var white_flash: ColorRect = %WhiteFlash

var state := "case"
var _cards: Array[C1958ArchiveFolder] = []
var _pulled_card: C1958ArchiveFolder = null
var _caption_id := 0
var _playing_level := 0
var _reveal_tween: Tween
var _medal_view := MedalView.new()
var _main_ids: Array[int] = []
var _tabs: Array[Button] = []


func _ready() -> void:
	get_tree().paused = false
	back_button.pressed.connect(_return_to_desk)
	story_close.pressed.connect(_close_story)
	story_replay.pressed.connect(_replay_level)
	# Calligraphy 变体只登记在 Label 上；Button 需要显式注入书法体
	for button in [back_button, story_close, story_replay]:
		(button as Button).add_theme_font_override("font", C1958Fonts.calligraphy())
	var scroll_bar := story_scroll.get_v_scroll_bar()
	scroll_bar.custom_minimum_size = Vector2(5, 0)
	scroll_bar.modulate = Color(0.45, 0.28, 0.18, 0.55)
	story_overlay.visible = false
	letter_bg.visible = false
	text_layer.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	white_flash.modulate.a = 0.0
	state = "case"
	_prepare_camera()
	var front := $Ui/Case/Assembly/CaseFront as Polygon2D
	front.polygon = PackedVector2Array(C1958ArchiveFolder.FRONT_OCCLUSION)
	front.uv = front.polygon
	_project_blank_page()
	_medal_view.name = "MedalView"
	$Ui.add_child(_medal_view)
	_medal_view.put_back.connect(_put_back_medal)
	_build_files()


func _prepare_camera() -> void:
	var assembly := Node2D.new()
	assembly.name = "Assembly"
	assembly.scale = Vector2.ONE * C1958ArchiveSpace.ART_SCALE
	case_layer.add_child(assembly)
	for part in [files_box, blank_page, $Ui/Case/CaseFront]:
		part.reparent(assembly, false)
	var camera := ShaderMaterial.new()
	camera.shader = preload("res://ui/archive_camera.gdshader")
	camera.set_shader_parameter("camera_scale", C1958ArchiveSpace.ART_SCALE)
	$Ui/Case/Backdrop.material = camera
	case_layer.resized.connect(_align_case)
	_align_case()


## 窗口比例变化时，包盖、包底、实体热区和摄影稿一起平移，避免单独裁切底图。
func _align_case() -> void:
	var offset := C1958ArchiveSpace.ART_OFFSET + (case_layer.size - ROOM_SIZE) * 0.5
	$Ui/Case/Assembly.position = offset
	$Ui/Case/Backdrop.material.set_shader_parameter("camera_offset", offset)


func _project_blank_page() -> void:
	for child in blank_page.get_children():
		blank_page.remove_child(child)
		child.queue_free()
	blank_page.position = Vector2.ZERO
	blank_page.rotation = 0.0
	blank_page.pivot_offset = Vector2.ZERO
	var paper := C1958ArchiveFolder.new()
	paper.size = CARD_SIZE
	paper.disabled = true
	paper.interactive = false
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _card_label("档案尚未归档", 24, 1.0, C1958Fonts.calligraphy())
	title.position = Vector2(28, 54)
	title.size = Vector2(190, 38)
	paper.add_child(title)
	var note := _card_label("办妥的事情会在这里留下回信。", 14, 0.8, C1958Fonts.body())
	note.position = Vector2(28, 96)
	note.size = Vector2(180, 54)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper.add_child(note)
	blank_page.add_child(paper)
	paper.set_on_floor(C1958ArchiveSpace.paper_origin(0, 1), 10)


func _draw() -> void:
	# 窗口比例不为 16:9 时露出的缝隙用暗色兜住
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("0b0704"))


# ============================================================ 档案列表

func _build_files() -> void:
	for tab in _tabs:
		tab.free()
	_tabs.clear()
	var hooks := get_node_or_null("Ui/Case/Assembly/Medals")
	if hooks:
		hooks.free()
	_main_ids = Save.cleared_ids(C1958Missions.MAIN)
	var medal_count := _hang_medals()
	blank_page.visible = _main_ids.is_empty() and medal_count == 0
	files_box.visible = not _main_ids.is_empty()
	header_count.text = "尚无归档" if blank_page.visible else "已归档 %d 封" % _main_ids.size()
	$Ui/Case/Header/Hint.visible = not blank_page.visible
	$Ui/Case/Header/Hint.text = "点开档案夹，翻看回信"
	if medal_count > 0:
		header_count.text += "　·　勋章 %d 枚" % medal_count
		$Ui/Case/Header/Hint.text = "翻看档案夹，或取下包盖上的勋章"
	var volumes := ceili(float(_main_ids.size()) / VOLUME_SIZE)
	if volumes > 1:
		for i in volumes:
			var tab := Button.new()
			tab.name = "Volume%d" % (i + 1)
			var first := i * VOLUME_SIZE + 1
			var last := mini((i + 1) * VOLUME_SIZE, _main_ids.size())
			tab.text = "第%s卷　%02d" % [Game.cn_number(i + 1), first]
			if last > first:
				tab.text += " — %02d" % last
			tab.add_theme_font_override("font", C1958Fonts.calligraphy())
			tab.add_theme_font_size_override("font_size", 21)
			tab.add_theme_color_override("font_focus_color", Color("892719"))
			tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tab.position = Vector2(48, 250 + i * 64)
			tab.size = Vector2(202, 52)
			tab.rotation = -0.025 + i * 0.022
			tab.z_index = 49
			tab.pressed.connect(_show_volume.bind(i))
			case_layer.add_child(tab)
			_tabs.append(tab)
	_show_volume(maxi(0, volumes - 1))


func _show_volume(index: int) -> void:
	if state != "case":
		return
	if not _cards.is_empty():
		Sfx.paper()
	for i in _tabs.size():
		_tabs[i].position.x = 68 if i == index else 48
		_tabs[i].modulate = Color("ffdfa9") if i == index else Color("b99c75")
		_tabs[i].add_theme_color_override("font_color", Color("892719") if i == index else Color("422916"))
	_caption_id = 0
	%FolderCaption.text = ""
	for child in files_box.get_children():
		files_box.remove_child(child)
		child.queue_free()
	_cards.clear()
	_pulled_card = null
	for level_id in _main_ids.slice(index * VOLUME_SIZE, (index + 1) * VOLUME_SIZE):
		var card := _make_folder(level_id)
		files_box.add_child(card)
		_cards.append(card)
	_layout_cards()


## 两排绶带沿包盖缝线斜放，坐标与皮包共享相机。只为已获得的勋章创建热区。
func _hang_medals() -> int:
	var hooks := Node2D.new()
	hooks.name = "Medals"
	$Ui/Case/Assembly.add_child(hooks)
	var row := 0
	for route: String in C1958Missions.SIDE_ROUTES:
		var cleared := Save.cleared_ids(route)
		for i in cleared.size():
			var id := cleared[i]
			var pin := MedalPin.new()
			pin.setup(id, C1958ArchiveSpace.medal_quad(row, i))
			pin.pressed.connect(_open_medal.bind(pin))
			pin.mouse_entered.connect(_preview_medal.bind(id, pin, true))
			pin.mouse_exited.connect(_preview_medal.bind(id, pin, false))
			hooks.add_child(pin)
		row += 1
	return hooks.get_child_count()


func _preview_medal(id: int, pin: BaseButton, active: bool) -> void:
	pin.modulate = Color(1.26, 1.17, 1.08) if active else Color.WHITE
	if active and state == "case":
		Sfx.play("hover")
		_caption_id = id
		%FolderCaption.text = "%s　·　%s" % [Medal.name_for(id), _short_title(Game.letter(id))]
	else:
		_clear_folder_caption(id)


func _open_medal(pin: MedalPin) -> void:
	var id := pin.mission_id
	if state != "case" or not Save.record(id).cleared:
		return
	state = "medal"
	_preview_medal(id, pin, false)
	case_layer.process_mode = Node.PROCESS_MODE_DISABLED
	var mission := Game.letter(id)
	var caption := "%s　·　%s" % [SideEnvelope.LETTERS[mission.route].title, _short_title(mission)]
	if mission.get("scored", false):
		caption += "　　" + _record_text(mission, Save.record(id))
	_medal_view.present(pin, caption)


func _put_back_medal() -> void:
	case_layer.process_mode = Node.PROCESS_MODE_INHERIT
	state = "case"


## 纸夹贴合包底的两个消失方向，逐枚向右错开，露出左侧竖排标题带。
## 包口前沿由 CaseFront 前景层压住夹子下缘，夹子才像收在包里。悬浮仅暖光高亮，点击后才抽出（B-5）。
func _layout_cards() -> void:
	var count := _cards.size()
	if count == 0:
		return
	for i in count:
		_cards[i].set_on_floor(C1958ArchiveSpace.paper_origin(i, count), 10 + i)


func _make_folder(level_id: int) -> C1958ArchiveFolder:
	var level := C1958Missions.get_level(level_id)
	var record := Save.record(level_id)
	var card := C1958ArchiveFolder.new()
	card.name = "Folder%d" % level_id
	card.level_id = level_id
	card.custom_minimum_size = CARD_SIZE
	card.size = CARD_SIZE
	card.tooltip_text = "%s · %s" % [Game.letter_label(level_id), _short_title(level)]
	card.pressed.connect(_on_folder_pressed.bind(level_id))
	card.preview_started.connect(_show_folder_caption)
	card.preview_ended.connect(_clear_folder_caption)
	_add_card_text(card, level, record)
	return card


func _add_card_text(card: C1958ArchiveFolder, level: Dictionary, record: Dictionary) -> void:
	# 竖排标题写在每枚露出的左侧纸脊；成绩在抽起时读到，始终随纸面投影。
	var vertical_title := "\n".join(_short_title(level).split(""))
	var title := _card_label(vertical_title, 20, 1.0, C1958Fonts.calligraphy())
	title.position = Vector2(15, 24)
	title.add_theme_constant_override("line_spacing", -7)
	title.size = Vector2(28, 150)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(title)

	var record_text := _record_text(level, record)
	var stats := _card_label(record_text, 16, 0.8, C1958Fonts.body())
	stats.position = Vector2(58, 140)
	stats.size = Vector2(168, 24)
	stats.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(stats)


func _show_folder_caption(level_id: int) -> void:
	_caption_id = level_id
	var record := Save.record(level_id)
	%FolderCaption.text = "%s\n%s" % [
		_short_title(C1958Missions.get_level(level_id)),
		_record_text(C1958Missions.get_level(level_id), record),
	]


func _record_text(mission: Dictionary, record: Dictionary) -> String:
	if not bool(mission.get("scored", false)):
		return "已完成 · 回信已归档"
	return "%s · 最好 %s" % [Game.stars_text(int(record.get("stars", 0))),
		Game.format_number(float(record.get("best", 0)))]


func _clear_folder_caption(level_id: int) -> void:
	if _caption_id == level_id:
		_caption_id = 0
		%FolderCaption.text = ""


func _card_label(text: String, font_size: int, alpha: float, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.231, 0.129, 0.067, alpha))
	return label


## 「第一封密信 · 戈壁滩的呼唤」→「戈壁滩的呼唤」
func _short_title(level: Dictionary) -> String:
	var full := str(level.get("title", {}).get("zh", ""))
	var parts := full.split("·")
	return parts[parts.size() - 1].strip_edges() if parts.size() > 1 else full


func _on_folder_pressed(level_id: int) -> void:
	if state != "case":
		return
	Sfx.paper()
	_open_story(level_id)


# ============================================================ P4 → P3 重读页

func _open_story(level_id: int) -> void:
	if state != "case" or not _main_ids.has(level_id):
		return
	var level := C1958Missions.get_level(level_id)
	if level.is_empty() or not bool(Save.record(level_id).get("cleared", false)):
		return
	_playing_level = level_id
	story_title.text = _short_title(level)
	story_record.text = "致来信人　·　%s" % _record_text(level, Save.record(level_id))
	story_replay.visible = bool(level.get("replayable", false))
	var short_reply := not _short_reply(level).is_empty()
	story_title.visible = not short_reply
	story_record.visible = not short_reply
	%Rule.visible = not short_reply
	%Footer.visible = not short_reply
	story_body.text = _reply_bbcode(level)

	_pulled_card = null
	for card in _cards:
		card.lock()
		if card.level_id == level_id:
			_pulled_card = card
	if _pulled_card == null:
		return

	state = "pulling"
	Sfx.play("letter")
	_set_story_buttons_enabled(false)
	story_scroll.scroll_vertical = 0
	text_layer.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	white_flash.modulate.a = 0.0
	letter_bg.visible = false
	story_overlay.modulate.a = 1.0
	story_overlay.visible = true
	story_stage.visible = true
	back_button.disabled = true
	%FolderCaption.text = ""
	_caption_id = 0

	# 档案内页先在夹子所在的位置缩着，随后被「抽」向画面中心
	var card_center := _pulled_card.get_global_transform() * _pulled_card.project_uv(Vector2(0.5, 0.5))
	sheet.position = card_center - SHEET_SIZE * 0.5
	sheet.rotation = _pulled_card.rest_rotation
	sheet.scale = Vector2(0.30, 0.30)
	_pulled_card.play_pull()
	_run_open()


## B-8：只有一张纸从夹中连续飞出，背景在纸张下方淡入，不再次闪白。
func _run_open() -> void:
	letter_bg.modulate.a = 0.0
	letter_bg.visible = true
	var flight := create_tween().set_parallel(true)
	flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flight.tween_property(letter_bg, "modulate:a", 1.0, 0.45)
	flight.tween_property(sheet, "position", (story_stage.size - SHEET_SIZE) * 0.5, 0.55)
	flight.tween_property(sheet, "rotation", SHEET_REST_ROT, 0.55)
	flight.tween_property(sheet, "scale", Vector2.ONE, 0.55)
	await flight.finished
	case_layer.visible = false
	_fade_story_in()


## E-14 的同款渐显：标题、记录、正文、印章与按钮一起出现，不做逐字逐行。
func _fade_story_in() -> void:
	if state != "pulling":
		return
	_reveal_tween = create_tween()
	_reveal_tween.tween_property(text_layer, "modulate:a", 1.0, 0.85) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _reveal_tween.finished
	if state != "pulling":
		return
	state = "story"
	_set_story_buttons_enabled(true)
	story_opened.emit()


func _short_reply(level: Dictionary) -> String:
	var reply: Dictionary = level.get("reply", {})
	return str(reply.get("text", "")).strip_edges()


## 回函默认分三段，终章可在信纸上只放一行正文。
func _reply_bbcode(level: Dictionary) -> String:
	var short_reply := _short_reply(level)
	if not short_reply.is_empty():
		return "[center][font_size=44]%s[/font_size][/center]" % short_reply.replace("[", "[lb]")
	var reply: Dictionary = level.get("reply", {})
	var parts := PackedStringArray()
	for section in [["received", "来信收悉"], ["completed", "办理回报"], ["note", "归档附记"]]:
		parts.append("[font_size=21][b][color=#6f2f1b]%s[/color][/b][/font_size]\n%s" % [
			section[1], str(reply.get(section[0], ""))])
	return "\n\n".join(parts)


func _close_story() -> void:
	if state != "story":
		return
	state = "closing"
	_set_story_buttons_enabled(false)
	Sfx.paper()
	case_layer.visible = true
	var fade := create_tween()
	fade.tween_property(story_overlay, "modulate:a", 0.0, 0.25) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await fade.finished
	story_overlay.visible = false
	letter_bg.visible = false
	text_layer.modulate.a = 0.0
	story_overlay.modulate.a = 1.0
	var pushed := _pulled_card
	_pulled_card = null
	var push_tween: Tween = null
	for card in _cards:
		if card == pushed:
			push_tween = card.play_push()
		else:
			card.reset_pose()
	if push_tween != null:
		await push_tween.finished
	back_button.disabled = false
	state = "case"
	story_closed.emit()


## 「任务回忆」：重进这一封对应的关卡（B-6）。
## 档案只收已通关的密信（B-3），所以走到这里的一定是已通关关卡。
func _replay_level() -> void:
	if state != "story" or _playing_level <= 0 or not story_replay.visible:
		return
	Sfx.click()
	Game.start_level(_playing_level)


func _set_story_buttons_enabled(enabled: bool) -> void:
	story_close.disabled = not enabled
	story_replay.disabled = not enabled


func _return_to_desk() -> void:
	Sfx.click()
	Game.goto("menu")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if state == "medal":
		_medal_view.close()
	elif state == "story":
		_close_story()
	elif state == "case" or state == "pulling":
		_return_to_desk()


## 仅截图验收调用：显示 3D 包底、格线与每层纸的支撑垂线，玩家界面不展示。
func show_projection_guide() -> Node2D:
	var guide := Node2D.new()
	guide.z_index = 47
	$Ui/Case/Assembly.add_child(guide)
	var floor := C1958ArchiveSpace.FLOOR_CORNERS.duplicate()
	floor.append(floor[0])
	_guide_line(guide, floor, Color(0.40, 0.85, 0.95, 0.9))
	for i in range(1, 5):
		var u := float(i) / 5.0
		_guide_line(guide, [C1958ArchiveSpace.project(Vector3(420 * u, 0, 0)),
			C1958ArchiveSpace.project(Vector3(420 * u, 0, 250))], Color(0.40, 0.85, 0.95, 0.45))
		_guide_line(guide, [C1958ArchiveSpace.project(Vector3(0, 0, 250 * u)),
			C1958ArchiveSpace.project(Vector3(420, 0, 250 * u))], Color(0.40, 0.85, 0.95, 0.45))
	for corner in [Vector3.ZERO, Vector3(420, 0, 0), Vector3(420, 0, 250), Vector3(0, 0, 250)]:
		_guide_line(guide, [C1958ArchiveSpace.project(corner),
			C1958ArchiveSpace.project(corner + Vector3(0, 32, 0))], Color(1.0, 0.68, 0.24, 0.9))
	for i in _cards.size():
		var paper := C1958ArchiveSpace.paper_quad(C1958ArchiveSpace.paper_origin(i, _cards.size()))
		paper.append(paper[0])
		_guide_line(guide, paper, Color(1.0, 0.82, 0.36, 0.85))
	return guide


func _guide_line(parent: Node2D, points: Array, color: Color) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array(points)
	line.width = 1.3
	line.default_color = color
	line.antialiased = true
	parent.add_child(line)
