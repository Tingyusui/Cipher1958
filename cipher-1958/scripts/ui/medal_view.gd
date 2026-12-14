## 从后盖摘下勋章，在皮革衬底上近看。放回时回到原来那枚挂钉。
extends Control

signal put_back

const Medal := preload("res://scripts/ui/mission_medal.gd")
const MedalPin := preload("res://scripts/ui/pinned_medal.gd")
const LEATHER := preload("res://assets/art/leather_texture.png")
const GOLD := Color("e5c38a")
const IVORY := Color("f3e0c1")

var _source: MedalPin
var _medal := Polygon2D.new()
var _title := Label.new()
var _caption := Label.new()
var _memory := Label.new()
var _return := Button.new()
var _replay := Button.new()
var _moving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	hide()
	add_child(_medal)
	_prepare_label(_title, "Title", 44, GOLD, C1958Fonts.calligraphy())
	_prepare_label(_caption, "Caption", 21, GOLD, C1958Fonts.body())
	_prepare_label(_memory, "Memory", 23, IVORY, C1958Fonts.body())
	_memory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_memory.add_theme_constant_override("line_spacing", 8)
	_prepare_button(_return, "PutBack", "放回")
	_prepare_button(_replay, "Replay", "任务回忆")
	_return.pressed.connect(close)
	_replay.pressed.connect(_revisit)
	resized.connect(_layout)
	_layout()


func _prepare_label(label: Label, key: String, text_size: int, color: Color, font: Font) -> void:
	label.name = key
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", font)
	add_child(label)


func _prepare_button(button: Button, key: String, label: String) -> void:
	button.name = key
	button.text = label
	button.size = Vector2(154, 52)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", C1958Fonts.calligraphy())
	button.add_theme_color_override("font_focus_color", Color("812a1c"))
	button.add_theme_color_override("font_hover_color", Color("812a1c"))
	add_child(button)


func _draw() -> void:
	draw_texture_rect(LEATHER, Rect2(Vector2.ZERO, size), false, Color("554131"))
	# 两条短金线引出章名，旁白在章下留白处。
	var center := size * 0.5
	for side in [-1, 1]:
		var p := center + Vector2(side * 82, -300)
		draw_line(p, p + Vector2(130 * side, 0), Color(GOLD, 0.47), 1, true)
		draw_circle(p, 2.1, GOLD, true, -1, true)


func _layout() -> void:
	var center := size * 0.5
	_title.position = center + Vector2(-200, -332)
	_title.size = Vector2(400, 64)
	_caption.position = center + Vector2(-360, 65)
	_caption.size = Vector2(720, 36)
	_memory.position = center + Vector2(-297, 104)
	_memory.size = Vector2(594, 124)
	_return.position = center + Vector2(-174 if _replay.visible else -77, 252)
	_replay.position = center + Vector2(20, 252)
	if visible and _source and not _moving:
		_position_medal(1.0)
	queue_redraw()


func present(source: MedalPin, caption: String) -> void:
	_source = source
	var id := source.mission_id
	_medal.texture = source.face.texture
	show()
	_title.text = Medal.name_for(id)
	_caption.text = caption
	_memory.text = Medal.memory_for(id)
	_replay.visible = Game.letter(id).get("replayable", false)
	_layout()
	Sfx.play("bell")
	_source.hide()
	await _move(true)
	_return.grab_focus()


func close() -> void:
	if _moving or not visible:
		return
	Sfx.click()
	await _move(false)
	hide()
	_source.show()
	put_back.emit()


func _position_medal(amount: float) -> void:
	var corners := _source.screen_corners()
	var dest := (size - MedalPin.FACE_SIZE) * 0.5 - Vector2(0, 105)
	var uv := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for i in corners.size():
		corners[i] = corners[i].lerp(dest + MedalPin.FACE_SIZE * uv[i], amount)
	MedalPin.project(_medal, corners)
	_medal.modulate = _source.face.modulate.lerp(Color.WHITE, amount)


func _move(opening: bool) -> void:
	_moving = true
	_replay.disabled = true
	_return.disabled = true
	var t := 0.4 if opening else 0.32
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var start := 0.0 if opening else 1.0
	_position_medal(start)
	motion.tween_method(_position_medal, start, 1.0 - start, t)
	motion.tween_property(self, "self_modulate:a", 1.0 if opening else 0.0, t).from(0.0 if opening else 1.0)
	for element in [_title, _caption, _memory, _return, _replay]:
		motion.tween_property(element, "modulate:a", 1.0 if opening else 0.0, t * 0.55) \
			.from(0.0 if opening else 1.0).set_delay(t * 0.45 if opening else 0.0)
	await motion.finished
	_moving = false
	_replay.disabled = false
	_return.disabled = false


func _revisit() -> void:
	if not _moving and _replay.visible and visible:
		Sfx.click()
		Game.start_level(_source.mission_id)
