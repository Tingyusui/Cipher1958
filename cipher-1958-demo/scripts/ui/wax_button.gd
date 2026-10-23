# 《密信·1958》Godot 原型 —— 火漆按钮（P3 密信页尾）
#
# PDF 手稿 P3：信纸下缘压着一枚红色蜡封按钮，与信纸分层，作为「开始行动」入口。
# 这里用绘制而不是位图：蜡封边缘要随尺寸保持不规则，悬停时只加一圈暖光，
# 不引入第二张美术资源。文字用子 Label 画在蜡面上，避免盖住 Button 自带文本。
class_name C1958WaxButton
extends Button

@export var label_text: String = "开始行动":
	set(value):
		label_text = value
		if is_instance_valid(_label):
			_label.text = value

var _hover := 0.0
var _pressed := false
var _label: Label


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	text = ""
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

	_label = Label.new()
	_label.name = "WaxLabel"
	_label.text = label_text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.add_theme_font_override("font", C1958Fonts.calligraphy())
	_label.add_theme_font_size_override("font_size", 25)
	_label.add_theme_color_override("font_color", Color("f2d9b4"))
	_label.add_theme_color_override("font_outline_color", Color(0.16, 0.035, 0.025, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)

	resized.connect(_sync_pivot)
	mouse_entered.connect(_on_hover_changed.bind(true))
	mouse_exited.connect(_on_hover_changed.bind(false))
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	_sync_pivot()
	queue_redraw()


func _sync_pivot() -> void:
	pivot_offset = size * 0.5


func _on_hover_changed(is_hovered: bool) -> void:
	if disabled:
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_hover, _hover, 1.0 if is_hovered else 0.0, 0.16)
	if not _pressed:
		var target := Vector2.ONE * (1.04 if is_hovered else 1.0)
		tween.parallel().tween_property(self, "scale", target, 0.16)


func _set_hover(value: float) -> void:
	_hover = value
	queue_redraw()


func _on_button_down() -> void:
	if disabled:
		return
	_pressed = true
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE * 0.96, 0.08)


func _on_button_up() -> void:
	if disabled:
		return
	_pressed = false
	var target := Vector2.ONE * (1.04 if _hover > 0.5 else 1.0)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", target, 0.12)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.46
	var dim := 0.45 if disabled else 1.0

	# 接触阴影：四层叠加出柔边，不依赖额外的阴影位图
	for i in 4:
		var spread := 3.0 + 2.0 * float(i)
		var alpha := (0.12 - 0.025 * float(i)) * dim
		draw_circle(center + Vector2(1.5, 7.0 + float(i) * 1.2), radius + spread,
				Color(0.04, 0.015, 0.01, alpha))

	# 蜡封外沿：深色底 + 三层提亮，半径逐层收小
	draw_colored_polygon(_wax_shape(center, radius, 0.0), Color(0.20, 0.045, 0.035, dim))
	draw_colored_polygon(_wax_shape(center, radius * 0.965, 0.7), Color(0.34, 0.075, 0.05, dim))
	draw_colored_polygon(_wax_shape(center, radius * 0.90, 1.9), Color(0.47, 0.115, 0.075, dim))
	draw_colored_polygon(_wax_shape(center, radius * 0.78, 3.1), Color(0.40, 0.095, 0.062, dim))

	# 左上方高光：只画一段弧，模拟蜡面反射
	var highlight := PackedVector2Array()
	for i in 12:
		var angle := deg_to_rad(196.0 + float(i) * 7.0)
		highlight.append(center + Vector2(cos(angle), sin(angle)) * radius * 0.88)
	if highlight.size() > 1:
		draw_polyline(highlight, Color(0.93, 0.55, 0.42, 0.30 * dim), 2.4, true)

	# 压印内圈：暗线 + 错位亮线，形成凹下去的一圈
	draw_arc(center, radius * 0.62, 0.0, TAU, 64, Color(0.16, 0.035, 0.025, 0.75 * dim), 2.2, true)
	draw_arc(center + Vector2(1.0, -1.0), radius * 0.62, 0.0, TAU, 64,
			Color(0.86, 0.45, 0.34, 0.22 * dim), 1.4, true)

	# 蜡面细斑：固定分布，避免每帧闪动
	for i in 18:
		var angle := TAU * float(i) / 18.0 + 0.35
		var distance := radius * (0.20 + 0.055 * float(i % 5))
		var spot := center + Vector2(cos(angle), sin(angle)) * distance
		var alpha := (0.05 if i % 3 == 0 else 0.03) * dim
		draw_circle(spot, 1.1 + float(i % 3) * 0.5, Color(0.10, 0.02, 0.015, alpha))

	if _hover > 0.01:
		draw_arc(center, radius + 6.0, 0.0, TAU, 72,
				Color(1.0, 0.62, 0.36, 0.18 * _hover), 3.0, true)


## 不规则蜡边：固定相位叠加，保证每帧形状一致。
func _wax_shape(center: Vector2, radius: float, phase: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 72
	for i in count:
		var angle := TAU * float(i) / float(count)
		var wobble := 1.0 \
				+ 0.020 * sin(3.0 * angle + phase + 0.6) \
				+ 0.012 * sin(7.0 * angle + phase * 1.7 + 2.1) \
				+ 0.006 * sin(11.0 * angle + phase * 0.5)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius * wobble)
	return points
