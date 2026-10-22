# 《密信·1958》Godot 原型 —— 信封特写（P2）
#
# 视觉以 assets/art/envelope_closeup.png 为准：暗底整幅信封特写，火漆封口居中。
# 交互按 PDF 手稿 P2：
#   · 信封本体常亮呼吸 + 边缘微光，提示可点击；
#   · 点击后封泥渐隐、封口向上揭开、画面短暂变暗，白屏起场后展示信纸（P3）。
# P3 的信纸界面将在下一步按手稿重制，这里先把「白屏 → 信纸」的落点接通。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@onready var backdrop: Node2D = $Backdrop
@onready var envelope: C1958MenuHotspot = $Envelope
@onready var open_backdrop: Node2D = $OpenBackdrop
@onready var dimmer: ColorRect = %Dimmer
@onready var letter_bg: ColorRect = %LetterBg
@onready var letter_stage: Control = %LetterStage
@onready var white_flash: ColorRect = %WhiteFlash
@onready var letter_body: RichTextLabel = %LetterBody
@onready var letter_scroll: ScrollContainer = %LetterScroll

var level: Dictionary = {}
var state := "sealed"
var _reveal_tween: Tween = null


func _ready() -> void:
	get_tree().paused = false
	var id := Game.letter_id if Game.letter_id > 0 else Save.queue_head()
	if id == 0:
		# 全部送达：不黑屏、不报错，回书桌并给提示（M-5）
		Game.goto("menu")
		return
	level = Game.letter(id)
	envelope.activated.connect(_on_envelope_clicked)
	%StartButton.pressed.connect(_start_level)
	%BackButton.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto("menu"))
	open_backdrop.visible = false
	open_backdrop.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	letter_bg.visible = false
	letter_stage.visible = false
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


## 白屏之下换场：撤下信封、显示信纸；随后白场退去，正文同时渐显。
func _show_letter() -> void:
	state = "letter"
	open_backdrop.visible = false
	open_backdrop.modulate.a = 0.0
	dimmer.modulate.a = 0.0
	backdrop.visible = false
	envelope.visible = false
	letter_bg.visible = true
	letter_stage.visible = true
	letter_scroll.scroll_vertical = 0
	letter_body.visible_ratio = 0.0
	var white := create_tween()
	white.tween_property(white_flash, "modulate:a", 0.0, 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(0.15)
	_reveal_tween.tween_property(letter_body, "visible_ratio", 1.0, 1.6) \
			.set_trans(Tween.TRANS_SINE)


# ============================================================ 文案渲染

func _refresh_texts() -> void:
	%LetterTitle.text = _text(level.get("title", {}))
	%LetterMission.text = _text(level.get("mission", {}))
	%LetterBody.bbcode_enabled = true
	%LetterBody.text = _letter_bbcode()


func _letter_bbcode() -> String:
	var parts := PackedStringArray()
	parts.append("[b]历史背景[/b]")
	for line in _lines(level.get("background", {})):
		parts.append(str(line))
		parts.append("")
	parts.append("[b]任务[/b]")
	parts.append(_text(level.get("mission", {})))
	parts.append("")
	parts.append("[b]行动建议[/b]")
	for line in _lines(level.get("strategy", {})):
		parts.append("· %s" % str(line))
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
	letter_body.visible_ratio = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if state == "letter" and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_reveal_all()


## E-14 / E-18：「开始行动」一步进关；本界面的临时状态随场景切换一次性撤净。
func _start_level() -> void:
	_leave()
	Game.start_level(int(level.get("id", 1)))


func _leave() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	letter_body.visible_ratio = 1.0
	letter_scroll.scroll_vertical = 0
	state = "sealed"
