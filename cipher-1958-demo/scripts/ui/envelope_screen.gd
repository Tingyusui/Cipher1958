# 《密信·1958》Godot 原型 —— 信封界面（单一密信 + 三态）
#
# README 第 3 章的落地，三个互斥状态依次流转（E-1 ~ E-18）：
#   拾起 PICKUP ──点击信封──▶ 旁白 NARRATION（写在信封旁、一次显示完）──拆封──▶ 密信 LETTER
#        ▲                                                                        │
#        └────────────── 「开始行动」一步进关，本界面内容同时撤净 ◀────────────────┘
#
# 关键约束（都写在代码注释里，便于逐条核验）：
#   · E-1 / E-2：没有关卡列表、翻页箭头、页码、锁定占位；只展示存档队首那一封；
#   · E-9 / E-10：旁白**不弹窗**、不逐行等待，信封保持未拆封留在画面里，只留「拆封」一个入口；
#   · E-14：点「开始行动」直接进关卡，不再插居中剧情浮层；
#   · E-18：离开时信纸、旁白、滚动位置全部归零，下次回来从「拾起」开始。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)
const ENVELOPE_CENTER := Vector2(640, 470)
const ENVELOPE_SIDE := Vector2(352, 468)

@onready var desk: Node2D = $Desk
@onready var envelope: C1958Prop = $Envelope
@onready var pickup_stage: Control = %PickupStage
@onready var narration_stage: Control = %NarrationStage
@onready var letter_stage: Control = %LetterStage
@onready var narration_box: VBoxContainer = %NarrationBox
@onready var letter_body: RichTextLabel = %LetterBody
@onready var letter_scroll: ScrollContainer = %LetterScroll
@onready var toast: Label = %Toast

var level: Dictionary = {}
var state := "pickup"
var _pointer := Vector2(0.5, 0.5)
var _parallax := Vector2.ZERO
var _reveal_tween: Tween = null


func _ready() -> void:
	get_tree().paused = false
	var id := Game.letter_id if Game.letter_id > 0 else Save.queue_head()
	if id == 0:
		# 全部送达：不黑屏、不报错，回书桌并给提示（M-5）
		Game.goto("menu")
		return
	level = Game.letter(id)
	envelope.call("setup", false)
	envelope.activated.connect(_on_envelope_clicked)
	%UnsealButton.pressed.connect(func() -> void:
		Sfx.paper()
		_open_letter())
	%StartButton.pressed.connect(_start_level)
	%BackButton.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto("menu"))
	set_state("pickup")
	_refresh_texts()
	queue_redraw()


func _process(delta: float) -> void:
	var want := (_pointer - Vector2(0.5, 0.5)) * 2.0
	_parallax = _parallax.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	desk.call("set_parallax", _parallax)
	envelope.position = envelope.base_position + _parallax * Vector2(-5, -3)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pointer = Vector2(
			clampf(motion.position.x / ROOM_SIZE.x, 0.0, 1.0),
			clampf(motion.position.y / ROOM_SIZE.y, 0.0, 1.0)
		)


# ============================================================ 三态切换

func set_state(new_state: String) -> void:
	state = new_state
	pickup_stage.visible = state == "pickup"
	narration_stage.visible = state == "narration"
	letter_stage.visible = state == "letter"
	match state:
		"pickup":
			envelope.base_position = ENVELOPE_CENTER
			envelope.position = ENVELOPE_CENTER
			envelope.scale = Vector2(1.35, 1.35)
			envelope.active = true
		"narration":
			envelope.base_position = ENVELOPE_SIDE
			envelope.position = ENVELOPE_SIDE
			envelope.scale = Vector2.ONE
			envelope.active = false
		_:
			envelope.base_position = ENVELOPE_SIDE
			envelope.scale = Vector2.ONE
			envelope.active = false


## 状态一 → 状态二：点击信封后触发旁白引入（E-6）
func _on_envelope_clicked() -> void:
	if state != "pickup":
		return
	Sfx.play("open")
	Sfx.paper()
	set_state("narration")
	_render_narration()


# ============================================================ 文案渲染

func _refresh_texts() -> void:
	%LetterTitle.text = _text(level.get("title", {}))
	%LetterMission.text = _text(level.get("mission", {}))
	%NarrationHint.text = "这封信本不该被看到。读完它，或者把它烧掉。"
	%LetterBody.bbcode_enabled = true
	%LetterBody.text = _letter_bbcode()


func _render_narration() -> void:
	for child in narration_box.get_children():
		child.queue_free()
	var lines: Array = _lines(level.get("narration", {}))
	for index in lines.size():
		var label := Label.new()
		label.text = str(lines[index])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(520, 0)
		label.add_theme_font_override("font", C1958Fonts.calligraphy())
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", C1958Theme.INK)
		label.modulate.a = 0.0
		narration_box.add_child(label)
		var tween := create_tween()
		tween.tween_interval(0.22 * index)
		tween.tween_property(label, "modulate:a", 1.0, 0.5)


func _letter_bbcode() -> String:
	var parts := PackedStringArray()
	parts.append("[center][font_size=34]%s[/font_size][/center]" % _text(level.get("title", {})))
	parts.append("")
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


# ============================================================ 状态二 → 状态三

## E-11：密信必须依次包含历史背景 / 任务 / 行动建议三块；E-14：逐行显现，点击立即显示全文。
func _open_letter() -> void:
	set_state("letter")
	letter_scroll.scroll_vertical = 0
	letter_body.visible_ratio = 0.0
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = create_tween()
	_reveal_tween.tween_property(letter_body, "visible_ratio", 1.0, 1.6).set_trans(Tween.TRANS_SINE)


## 点击信纸：立即显示全文（E-14）
func _reveal_all() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	letter_body.visible_ratio = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if state == "letter" and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_reveal_all()


# ============================================================ 状态三 → 关卡

## E-14 / E-18：「开始行动」一步进关；信封界面的内容随场景切换一次性撤净。
func _start_level() -> void:
	_leave()
	Game.start_level(int(level.get("id", 1)))


## 把本界面的临时状态清零（下次回来仍从「拾起」开始）。
func _leave() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	letter_body.visible_ratio = 1.0
	letter_scroll.scroll_vertical = 0
	# 用 remove_child + queue_free：光 queue_free 要等帧末才真正摘掉节点，
	# 期间「旁白是否已撤净」的检查会看到残留（E-18 要求一次性撤净）。
	for child in narration_box.get_children():
		narration_box.remove_child(child)
		child.queue_free()
	set_state("pickup")


func show_toast(text: String) -> void:
	toast.text = text
	toast.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(toast, "modulate:a", 0.0, 0.4)
