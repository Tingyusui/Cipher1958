extends Button

## 两枚纸底印章。图案表达技能，悬停时补充说明。
const Rocket := preload("rocket.gd")
const INK := Color("613f2c")
const CINNABAR := Color("a53927")
const PAPER := Color("f8edd1")

@export var split_icon := false
var used := false
var selected := false

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func set_state(spent: bool, active: bool, locked: bool) -> void:
	used = spent
	selected = active
	disabled = used or locked
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	var action := "分裂 · 上下两枚（2）" if split_icon else "放大 · 大号弹丸（1）"
	tooltip_text = action + (" · 已用" if used else "")
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var tint := CINNABAR if selected else INK
	var accent := CINNABAR if not used else Color("91806a")
	var fill := PAPER if not used else Color("d9c9ad")
	if is_hovered() and not disabled:
		fill = Color("fff8da")
		tint = CINNABAR
	draw_circle(c + Vector2(1, 3), 36, Color(0.32, 0.18, 0.10, 0.19), true, -1, true)
	draw_circle(c, 36, fill, true, -1, true)
	draw_arc(c, 35, 0, TAU, 80, tint, 3.5 if selected else 1.6, true)
	draw_arc(c, 31, 0, TAU, 80, Color(tint, 0.45), 1.1, true)
	if split_icon:
		# 一条线分成上下两束，各自指向一枚小弹。
		for side in [-1, 1]:
			var branch := c + Vector2(5, side * 12)
			draw_polyline(PackedVector2Array([c + Vector2(-22, 0), c + Vector2(-9, 0), branch]), accent, 3.4, true)
			Rocket.draw_model(self, c + Vector2(11, side * 13), side * 0.36, 10)
	else:
		Rocket.draw_model(self, c, -0.28, 14)
		for side in [-1, 1]:
			var tip: Vector2 = c + Vector2(15, -19) * side
			draw_line(tip, c + Vector2(6, -10) * side, accent, 2.8, true)
			draw_polyline(PackedVector2Array([tip + Vector2(-10, 0) * side, tip, tip + Vector2(0, 10) * side]), accent, 2.8, true)
	if used:
		draw_circle(c, 34, Color(0.84, 0.78, 0.69, 0.61), true, -1, true)
		draw_line(c + Vector2(-23, 23), c + Vector2(23, -23), INK, 3, true)
	elif selected:
		draw_circle(c + Vector2(24, 24), 10, CINNABAR, true, -1, true)
		draw_polyline(PackedVector2Array([c + Vector2(19, 24), c + Vector2(23, 28), c + Vector2(29, 20)]), PAPER, 2.5, true)
