# 《密信·1958》Godot 原型 —— 信封特写（P2）与密信（P3）
#
# 视觉以 PDF 手稿 P2 / P3 为准：
#   · P2 = 暗底整幅信封特写（envelope_closeup.png），火漆封口居中；
#   · P3 = 暗色皮革垫上的竖版撕裂信纸（letter_paper_p3.png），
#          火漆「开始行动」按钮与信纸分层、压在信纸下缘。
# 交互：
#   · P2 信封本体常亮呼吸 + 边缘微光，提示可点击；
#   · 点击后封泥渐隐、封口向上揭开、画面短暂变暗，白屏起场后展示信纸；
#   · 白屏退去后，标题与正文同时渐显；点击信纸可立即显示全文。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@onready var backdrop: Node2D = $Backdrop
@onready var envelope: C1958MenuHotspot = $Envelope
@onready var open_backdrop: Node2D = $OpenBackdrop
@onready var dimmer: ColorRect = %Dimmer
@onready var letter_bg: Control = %LetterBg
@onready var letter_stage: Control = %LetterStage
@onready var letter_paper: TextureRect = %Paper
@onready var letter_text: Control = %TextLayer
@onready var start_wax: C1958WaxButton = %StartWax
@onready var back_button: Button = %BackButton
@onready var white_flash: ColorRect = %WhiteFlash
@onready var letter_body: RichTextLabel = %LetterBody
@onready var letter_scroll: ScrollContainer = %LetterScroll

var level: Dictionary = {}
var state := "sealed"
var _reveal_tween: Tween = null
var _white_tween: Tween = null


func _ready() -> void:
	get_tree().paused = false
	var id := Save.queue_head()
	if id == 0:
		# 全部送达：不黑屏、不报错，回书桌并给提示（M-5）
		Game.goto("menu")
		return
	level = Game.letter(id)
	envelope.activated.connect(_on_envelope_clicked)
	start_wax.pressed.connect(_start_level)
	# Calligraphy 变体只登记在 Label 上；Button 需要显式注入书法体
	back_button.add_theme_font_override("font", C1958Fonts.calligraphy())
	back_button.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto("menu"))
	var scroll_bar := letter_scroll.get_v_scroll_bar()
	scroll_bar.custom_minimum_size = Vector2(5, 0)
	scroll_bar.modulate = Color(0.45, 0.28, 0.18, 0.55)
	open_backdrop.visible = false
	open_backdrop.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	letter_bg.visible = false
	letter_stage.visible = false
	back_button.visible = false
	white_flash.modulate.a = 0.0
	state = "sealed"
	_refresh_texts()
	queue_redraw()


func _draw() -> void:
	# 摄影稿边缘有暗角，窗口比例不为 16:9 时露出的缝隙用同色黑兜住
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("0b0704"))


# ============================================================ P2 → P3

## P2 手稿：封泥渐隐、封口向上揭开、短暂变暗，最后白屏起场。
func _on_envelope_clicked() -> void:
	if state != "sealed":
		return
	Sfx.play("open")
	Sfx.paper()
	_play_open()
	_run_open()


## 播放封口揭开的交叉与短暂压暗；状态与动画拆开，便于自检逐步断言。
func _play_open() -> void:
	state = "opening"
	envelope.enabled = false
	envelope.hovered = false
	envelope.idle_strength = 0.0
	envelope.set_process(false)
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	open_backdrop.visible = true
	open_backdrop.modulate.a = 0.0
	# 先在暗处换掉封口画面，再提亮：避免两张摄影稿交叉成双影
	var dim := create_tween()
	dim.tween_property(dimmer, "modulate:a", 0.82, 0.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _run_open() -> void:
	await get_tree().create_timer(0.15).timeout
	open_backdrop.modulate.a = 1.0
	Sfx.paper()
	await get_tree().create_timer(0.08).timeout
	var dim := create_tween()
	dim.tween_property(dimmer, "modulate:a", 0.0, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await dim.finished
	var white := create_tween()
	white.tween_property(white_flash, "modulate:a", 1.0, 0.22) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await white.finished
	_show_letter()


## 白屏之下换场：撤下信封、显示皮革与信纸；白屏退去后标题与正文同时渐显。
func _show_letter() -> void:
	state = "letter"
	open_backdrop.visible = false
	open_backdrop.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	backdrop.visible = false
	envelope.visible = false
	letter_bg.visible = true
	letter_stage.visible = true
	back_button.visible = true
	letter_scroll.scroll_vertical = 0
	letter_text.modulate.a = 0.0
	start_wax.modulate.a = 0.0
	start_wax.disabled = true
	start_wax.scale = Vector2.ONE
	var white := create_tween()
	_white_tween = white
	white.tween_property(white_flash, "modulate:a", 0.0, 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await white.finished
	_fade_letter_in()


## E-14：标题与三段正文同时渐显（不逐字逐行），火漆按钮随正文一起出现。
func _fade_letter_in() -> void:
	if state != "letter":
		return
	_reveal_tween = create_tween().set_parallel(true)
	_reveal_tween.tween_property(letter_text, "modulate:a", 1.0, 0.85) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reveal_tween.tween_property(start_wax, "modulate:a", 1.0, 0.85) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reveal_tween.finished.connect(func() -> void:
		if state == "letter":
			start_wax.disabled = false)


# ============================================================ 文案渲染

func _refresh_texts() -> void:
	%LetterTitle.text = _text(level.get("title", {}))
	%LetterBody.bbcode_enabled = true
	%LetterBody.text = _letter_bbcode()


func _letter_bbcode() -> String:
	var parts := PackedStringArray()
	parts.append("[font_size=20][b][color=#6f2f1b]历史背景[/color][/b][/font_size]")
	parts.append("")
	var background := _lines(level.get("background", {}))
	for i in background.size():
		parts.append(str(background[i]))
		if i < background.size() - 1:
			parts.append("")
	parts.append("")
	parts.append("[font_size=20][b][color=#6f2f1b]任务[/color][/b][/font_size]")
	parts.append("")
	parts.append(_text(level.get("mission", {})))
	var strategy := _lines(level.get("strategy"))
	if strategy.is_empty():
		return "\n".join(parts)
	parts.append("")
	parts.append("[font_size=20][b][color=#6f2f1b]行动建议[/color][/b][/font_size]")
	parts.append("")
	for i in strategy.size():
		parts.append("· %s" % str(strategy[i]))
		if i < strategy.size() - 1:
			parts.append("")
	return "\n".join(parts)


func _text(source: Variant) -> String:
	if source is Dictionary:
		var dictionary := source as Dictionary
		return str(dictionary.get("zh", dictionary.get("en", "")))
	return str(source)


func _lines(source: Variant) -> Array:
	if source is Dictionary:
		var value: Variant = (source as Dictionary).get("zh", (source as Dictionary).get("en", []))
		if value is Array:
			return value
		return [str(value)] if value != null else []
	return []


# ============================================================ 信纸 → 关卡

## 点击信纸立即显示全文（E-14）。
func _reveal_all() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	letter_text.modulate.a = 1.0
	start_wax.modulate.a = 1.0
	if state == "letter":
		start_wax.disabled = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		Sfx.click()
		Game.goto("menu")


## 在 GUI 消费滚动容器内的点击之前检查纸面，按钮仍走正常 GUI 路由。
func _input(event: InputEvent) -> void:
	if state != "letter" or white_flash.modulate.a > 0.01:
		return
	if event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = letter_paper.get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, letter_paper.size).has_point(local):
			_reveal_all()


## E-14 / E-18：「开始行动」一步进关；本界面的临时状态随场景切换一次性撤净。
func _start_level() -> void:
	Sfx.click()
	if Game.start_level(int(level.get("id", 0))):
		_leave()


func _leave() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	if _white_tween != null and _white_tween.is_valid():
		_white_tween.kill()
	white_flash.modulate.a = 0.0
	letter_text.modulate.a = 0.0
	start_wax.modulate.a = 0.0
	start_wax.scale = Vector2.ONE
	start_wax.disabled = true
	letter_scroll.scroll_vertical = 0
	letter_stage.visible = false
	letter_bg.visible = false
	back_button.visible = false
	state = "sealed"
