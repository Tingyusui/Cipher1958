# 《密信·1958》Godot 原型 —— 公文包界面（档案）
#
# PDF 手稿 P4：
#   · 3/4 侧视打开的公文包停在书桌右侧，横版档案夹插在包内斜向层叠，每一枚代表一关；
#   · 鼠标悬停时沿夹子轮廓亮起暖光并呼吸（与信封 P2 同款），夹子从层叠中抽出；
#   · 点击后信纸被拉出，压暗换场、白屏起落，进入 P3 式竖版信纸；
#     信纸上有「已完成」印章，可逐页重读剧情 / 结语，也可「任务回忆」重进关卡。
#
# README 第 4.1 节：
#   · 只收已归档（已通关）的密信，未通关的完全不出现（B-3，与 E-2 一致）；
#   · 每份档案含该关的通关记录（星级 / 最好成绩）（B-4）；
#   · 文件夹可抽出 / 推入，点击展开剧情详情（B-2 / B-5）；
#   · 一份都没有时是一张空白档案页 +「档案尚未归档」，不是禁用态（M-6）；
#   · 「任务回忆」放在「下一页 / 合上」一排的下方正中（B-6）。
extends Node2D

signal story_opened
signal story_closed

const ROOM_SIZE := Vector2(1280, 720)
const CARD_SIZE := Vector2(240, 180)
const SHEET_SIZE := Vector2(496, 659)
const SHEET_REST_POS := Vector2(392, 30.5)
const SHEET_REST_ROT := -0.0174533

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
@onready var story_body: Label = %StoryBody
@onready var story_scroll: ScrollContainer = %StoryScroll
@onready var story_progress: Label = %StoryProgress
@onready var story_next: Button = %StoryNext
@onready var story_close: Button = %StoryClose
@onready var story_replay: Button = %StoryReplay
@onready var dimmer: ColorRect = %Dimmer
@onready var white_flash: ColorRect = %WhiteFlash

var state := "case"
var _cards: Array[C1958ArchiveFolder] = []
var _pulled_card: C1958ArchiveFolder = null
var _pages: PackedStringArray = []
var _page := 0
var _caption_id := 0
var _playing_level := 0
var _reveal_tween: Tween


func _ready() -> void:
	get_tree().paused = false
	back_button.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto("menu"))
	story_next.pressed.connect(_next_page)
	story_close.pressed.connect(_close_story)
	story_replay.pressed.connect(_replay_level)
	# Calligraphy 变体只登记在 Label 上；Button 需要显式注入书法体
	for button in [back_button, story_next, story_close, story_replay]:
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
	_build_files()


func _prepare_camera() -> void:
	var assembly := Node2D.new()
	assembly.name = "Assembly"
	assembly.position = C1958ArchiveSpace.ART_OFFSET
	assembly.scale = Vector2.ONE * C1958ArchiveSpace.ART_SCALE
	case_layer.add_child(assembly)
	for part in [files_box, blank_page, $Ui/Case/CaseFront]:
		part.reparent(assembly, false)
	var camera := ShaderMaterial.new()
	camera.shader = preload("res://ui/archive_camera.gdshader")
	$Ui/Case/Backdrop.material = camera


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
	var note := _card_label("读过的密信会在这里留下记录。", 14, 0.8, C1958Fonts.body())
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
	for child in files_box.get_children():
		files_box.remove_child(child)
		child.queue_free()
	_cards.clear()
	_pulled_card = null
	var cleared := _cleared_ids()
	blank_page.visible = cleared.is_empty()
	files_box.visible = not cleared.is_empty()
	header_count.text = "尚无归档" if cleared.is_empty() else "已归档 %d 封" % cleared.size()
	if cleared.is_empty():
		return
	for level_id in cleared:
		var card := _make_folder(level_id)
		files_box.add_child(card)
		_cards.append(card)
	_layout_cards()


func _cleared_ids() -> Array[int]:
	var out: Array[int] = []
	for id in range(1, C1958Levels.count() + 1):
		if bool(Save.record(id).get("cleared", false)):
			out.append(id)
	return out


## 纸夹贴合包底的两个消失方向，逐枚向右错开，露出左侧竖排标题带。
## 包口前沿由 CaseFront 前景层压住夹子下缘，夹子才像收在包里。悬浮时整枚抬起。
func _layout_cards() -> void:
	var count := _cards.size()
	if count == 0:
		return
	for i in count:
		_cards[i].set_on_floor(C1958ArchiveSpace.paper_origin(i, count), 10 + i)


func _make_folder(level_id: int) -> C1958ArchiveFolder:
	var level := C1958Levels.get_level(level_id)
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
	var title := _card_label(vertical_title, 18, 1.0, C1958Fonts.calligraphy())
	title.position = Vector2(22, 27)
	title.add_theme_constant_override("line_spacing", -7)
	title.size = Vector2(28, 150)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(title)

	var record_text := "%s · 最好 %s" % [
		Game.stars_text(int(record.get("stars", 0))),
		Game.format_number(float(record.get("best", 0))),
	]
	var stats := _card_label(record_text, 16, 0.8, C1958Fonts.body())
	stats.position = Vector2(58, 140)
	stats.size = Vector2(168, 24)
	stats.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(stats)


func _show_folder_caption(level_id: int) -> void:
	_caption_id = level_id
	var record := Save.record(level_id)
	%FolderCaption.text = "%s\n%s · 最好成效 %s" % [
		_short_title(C1958Levels.get_level(level_id)),
		Game.stars_text(int(record.get("stars", 0))),
		Game.format_number(float(record.get("best", 0))),
	]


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
	if state != "case":
		return
	var level := C1958Levels.get_level(level_id)
	_playing_level = level_id
	_pages = PackedStringArray()
	for line in _lines(level.get("story", {})):
		_pages.append(str(line))
	for line in _lines(level.get("epilogue", {})):
		_pages.append(str(line))
	if _pages.is_empty():
		_pages.append("（这一封没有留下文字）")
	_page = 0
	story_title.text = str(level.get("title", {}).get("zh", ""))
	var record := Save.record(level_id)
	story_record.text = "%s · 最好成绩 %s" % [
		Game.stars_text(int(record.get("stars", 0))),
		Game.format_number(float(record.get("best", 0))),
	]
	_render_page(false)

	_pulled_card = null
	for card in _cards:
		card.lock()
		if card.level_id == level_id:
			_pulled_card = card
	if _pulled_card == null:
		return

	state = "pulling"
	Sfx.open()
	_set_story_buttons_enabled(false)
	story_scroll.scroll_vertical = 0
	text_layer.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	white_flash.modulate.a = 0.0
	letter_bg.visible = false
	story_overlay.visible = true
	story_stage.visible = true

	# 信纸先在夹子所在的位置缩着，随后被「抽」向画面中心
	var card_center := _pulled_card.get_global_transform() * _pulled_card.project_uv(Vector2(0.5, 0.5))
	sheet.position = card_center - SHEET_SIZE * 0.5
	sheet.rotation = _pulled_card.rest_rotation
	sheet.scale = Vector2(0.30, 0.30)
	_pulled_card.play_pull()
	_run_open()


## 与信封 P2→P3 同一套节拍：压暗 0.15s → 暗处换场 → 0.08s → 提亮 0.35s
## → 白屏 0.22s → 白屏下换成重读页 → 白屏退去 0.55s → 正文与印章同时渐显 0.85s。
func _run_open() -> void:
	var dim := create_tween()
	dim.tween_property(dimmer, "modulate:a", 0.82, 0.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.15).timeout
	letter_bg.visible = true
	# 夹子带 z_index，会穿透浮层层级盖住信纸；换场时整层包内场景一并撤下
	case_layer.visible = false
	Sfx.paper()
	await get_tree().create_timer(0.08).timeout
	var undim := create_tween()
	undim.tween_property(dimmer, "modulate:a", 0.0, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var fly := create_tween().set_parallel(true)
	fly.tween_property(sheet, "position", SHEET_REST_POS, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fly.tween_property(sheet, "rotation", SHEET_REST_ROT, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fly.tween_property(sheet, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await undim.finished
	var white := create_tween()
	white.tween_property(white_flash, "modulate:a", 1.0, 0.22) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await white.finished
	_show_story()


## 白屏之下换场：信纸归位、正文归零；白屏退去后整页同时渐显。
func _show_story() -> void:
	sheet.position = SHEET_REST_POS
	sheet.rotation = SHEET_REST_ROT
	sheet.scale = Vector2.ONE
	text_layer.modulate.a = 0.0
	story_scroll.scroll_vertical = 0
	var white := create_tween()
	white.tween_property(white_flash, "modulate:a", 0.0, 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await white.finished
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


func _render_page(play_sfx: bool = true) -> void:
	if _pages.is_empty():
		return
	story_body.text = _pages[_page]
	story_progress.text = "%d / %d" % [_page + 1, _pages.size()]
	story_next.text = "下一页" if _page < _pages.size() - 1 else "合上"
	if play_sfx:
		Sfx.paper()


func _next_page() -> void:
	if state != "story":
		return
	if _page < _pages.size() - 1:
		_page += 1
		_render_page()
		story_scroll.scroll_vertical = 0
		return
	_close_story()


func _close_story() -> void:
	if state != "story":
		return
	state = "closing"
	_set_story_buttons_enabled(false)
	Sfx.paper()
	var white := create_tween()
	white.tween_property(white_flash, "modulate:a", 1.0, 0.22) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await white.finished
	story_overlay.visible = false
	letter_bg.visible = false
	text_layer.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	case_layer.visible = true
	var pushed := _pulled_card
	_pulled_card = null
	for card in _cards:
		if card == pushed:
			card.play_push()
		else:
			card.reset_pose()
	var fade := create_tween()
	fade.tween_property(white_flash, "modulate:a", 0.0, 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await fade.finished
	state = "case"
	story_closed.emit()


## 「任务回忆」：重进这一封对应的关卡（B-6）。
## 档案只收已通关的密信（B-3），所以走到这里的一定是已通关关卡。
func _replay_level() -> void:
	if state != "story" or _playing_level <= 0:
		return
	Sfx.click()
	Game.start_level(_playing_level)


func _set_story_buttons_enabled(enabled: bool) -> void:
	story_next.disabled = not enabled
	story_close.disabled = not enabled
	story_replay.disabled = not enabled


func _unhandled_input(event: InputEvent) -> void:
	if state == "story" and event.is_action_pressed("ui_cancel"):
		_close_story()


func _lines(source: Variant) -> Array:
	if source is Dictionary:
		var value: Variant = (source as Dictionary).get("zh", (source as Dictionary).get("en", []))
		if value is Array:
			return value
		return [str(value)] if value != null else []
	return []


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
