# 《密信·1958》Godot 原型 —— 公文包界面（档案）
#
# README 第 4.1 节（B-1 ~ B-5）：
#   · 以**多文件形式**展示，内页存放「档案」，每关一份；
#   · 只收**已归档**（已通关）的密信，未通关的完全不出现（B-3，与 E-2 一致）；
#   · 每份档案含该封密信的通关记录（星级 / 最好成绩）（B-4）；
#   · 点击展开剧情详情，剧情可逐页翻阅（B-2 / B-5）；
#   · 一份都没有时是一张空白档案页 +「档案尚未归档」，不是禁用态（M-6）。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@onready var files_box: HBoxContainer = %FilesBox
@onready var blank_page: Control = %BlankPage
@onready var story_overlay: Control = %StoryOverlay
@onready var story_title: Label = %StoryTitle
@onready var story_body: Label = %StoryBody
@onready var story_progress: Label = %StoryProgress
@onready var story_next: Button = %StoryNext

var _pages: PackedStringArray = []
var _page := 0
var _playing_level := 0


func _ready() -> void:
	get_tree().paused = false
	%BackButton.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto("menu"))
	%StoryClose.pressed.connect(_close_story)
	story_next.pressed.connect(_next_page)
	%StoryReplay.pressed.connect(_replay_level)
	story_overlay.visible = false
	_build_files()


# ============================================================ 档案列表

func _build_files() -> void:
	for child in files_box.get_children():
		child.queue_free()
	var cleared := _cleared_ids()
	blank_page.visible = cleared.is_empty()
	files_box.visible = not cleared.is_empty()
	if cleared.is_empty():
		%BlankTitle.text = "档案尚未归档"
		%BlankTip.text = "读过的密信会在这里留下记录。"
		return
	for id in cleared:
		files_box.add_child(_make_folder(id))


func _cleared_ids() -> Array[int]:
	var out: Array[int] = []
	for id in range(1, C1958Levels.count() + 1):
		if bool(Save.record(id).get("cleared", false)):
			out.append(id)
	return out


## 一份档案：文件夹外形 + 标签（第 N 封）+ 星级 / 最好成绩 + 「展开剧情」
func _make_folder(level_id: int) -> Control:
	var level := C1958Levels.get_level(level_id)
	var record := Save.record(level_id)
	var button := Button.new()
	button.custom_minimum_size = Vector2(196, 260)
	button.focus_mode = Control.FOCUS_ALL
	button.tooltip_text = "展开这一封的剧情"
	button.add_theme_stylebox_override("normal", _folder_style(false))
	button.add_theme_stylebox_override("hover", _folder_style(true))
	button.add_theme_stylebox_override("pressed", _folder_style(true))
	button.pressed.connect(func() -> void:
		Sfx.paper()
		_open_story(level_id))

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 6)
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = 22
	box.offset_bottom = -22
	button.add_child(box)

	box.add_child(_folder_label(Game.letter_label(level_id), 17, 0.85, C1958Fonts.calligraphy()))
	box.add_child(_folder_label(_short_title(level), 20, 1.0, C1958Fonts.body()))
	box.add_child(_folder_label(Game.stars_text(int(record.get("stars", 0))), 22, 1.0, C1958Fonts.body()))
	box.add_child(_folder_label("最好成绩 %s" % Game.format_number(float(record.get("best", 0))), 15, 0.8, C1958Fonts.body()))
	box.add_child(_folder_label("展开剧情", 15, 0.7, C1958Fonts.body()))
	return button


## 「第二封密信 · 校园初建」→「校园初建」，作为档案卡上的名字
func _short_title(level: Dictionary) -> String:
	var full := str(level.get("title", {}).get("zh", ""))
	var parts := full.split("·")
	return parts[parts.size() - 1].strip_edges() if parts.size() > 1 else full


func _folder_label(text: String, size: int, alpha: float, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(C1958Theme.INK, alpha))
	return label


func _folder_style(hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("d9bd8e") if hover else Color("c9a878")
	style.border_color = Color("6b4226")
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 12 if hover else 7
	style.shadow_offset = Vector2(0, 6 if hover else 3)
	return style


# ============================================================ 剧情浮层（B-2 / B-5）

func _open_story(level_id: int) -> void:
	_playing_level = level_id
	var level := C1958Levels.get_level(level_id)
	_pages = PackedStringArray()
	for line in _lines(level.get("story", {})):
		_pages.append(str(line))
	for line in _lines(level.get("epilogue", {})):
		_pages.append(str(line))
	if _pages.is_empty():
		_pages.append("（这一封没有留下文字）")
	_page = 0
	story_title.text = str(level.get("title", {}).get("zh", ""))
	story_overlay.visible = true
	_render_page()


func _render_page() -> void:
	story_body.text = _pages[_page]
	story_progress.text = "%d / %d" % [_page + 1, _pages.size()]
	story_next.text = "合上" if _page >= _pages.size() - 1 else "下一页"
	Sfx.paper()


func _next_page() -> void:
	if _page < _pages.size() - 1:
		_page += 1
		_render_page()
		return
	_close_story()


func _close_story() -> void:
	story_overlay.visible = false
	_build_files()


## 「任务回忆」：重进这一封对应的关卡（B-6）。
## 档案只收已通关的密信（B-3），所以走到这里的一定是已通关关卡。
func _replay_level() -> void:
	if _playing_level <= 0:
		return
	Sfx.click()
	Game.start_level(_playing_level)


func _lines(source: Variant) -> Array:
	if source is Dictionary:
		var value: Variant = (source as Dictionary).get("zh", (source as Dictionary).get("en", []))
		if value is Array:
			return value
		return [str(value)] if value != null else []
	return []
