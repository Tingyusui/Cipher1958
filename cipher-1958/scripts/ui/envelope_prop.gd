# 《密信·1958》Godot 原型 —— 桌上的信封（主界面左道具）
#
# 造型要求（M-2）：牛皮纸、封口朝上一枚**暗红火漆印章**是视觉焦点；
# 纸做旧、有折痕与毛边，印章带蜡质高光与轻微凹凸。
#
# 全通关时呈**空信封**态（封口敞开、无印章），点击给提示而不是进关卡（M-5）。
extends C1958Prop

var is_empty := false

const KRAFT := Color("c8a878")
const KRAFT_DARK := Color("9d7a4c")
const SEAL := Color("8d2f26")

## 美术位图：封口态 / 空信封态（M-5）；位图的视觉焦点就是暗红火漆印章
const TEXTURE_SEALED: Texture2D = preload("res://assets/art/prop_envelope_sealed.png")
const TEXTURE_EMPTY: Texture2D = preload("res://assets/art/prop_envelope_empty.png")


func setup(empty: bool) -> void:
	is_empty = empty
	figure_size = Vector2(350, 315)
	base_position = Vector2(400, 540)
	label = "信件"
	figure_texture = TEXTURE_EMPTY if empty else TEXTURE_SEALED
	queue_redraw()


func _default_hint() -> String:
	return "密信已全部送达" if is_empty else "拾起这封信"


func _draw_figure() -> void:
	var half := figure_size / 2.0
	var rect := Rect2(-half, figure_size)

	if is_empty:
		# 空信封：封口敞开（上盖向后翻）
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(-half.x, -figure_size.y), Vector2(0, -figure_size.y * 0.42),
				Vector2(half.x, -figure_size.y),
			]),
			KRAFT_DARK
		)
	draw_rect(rect, KRAFT)
	draw_rect(rect, Color(0.35, 0.24, 0.13, 0.55), false, 2.0)

	# 折痕：两道斜线（信封背面的三角折）
	draw_line(Vector2(-half.x, 0), Vector2(0, -figure_size.y * 0.34), KRAFT_DARK, 1.6)
	draw_line(Vector2(half.x, 0), Vector2(0, -figure_size.y * 0.34), KRAFT_DARK, 1.6)

	if not is_empty:
		# 封口（上盖）+ 火漆印章
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(-half.x, -figure_size.y * 0.72), Vector2(0, 0),
				Vector2(half.x, -figure_size.y * 0.72),
			]),
			KRAFT.lightened(0.06)
		)
		draw_line(Vector2(-half.x, -figure_size.y * 0.72), Vector2(0, 0), KRAFT_DARK, 1.4)
		draw_line(Vector2(half.x, -figure_size.y * 0.72), Vector2(0, 0), KRAFT_DARK, 1.4)
		var seal_center := Vector2(0, -figure_size.y * 0.34)
		draw_circle(seal_center, 20.0, SEAL.darkened(0.12))
		draw_circle(seal_center, 17.0, SEAL)
		draw_circle(seal_center - Vector2(5, 6), 5.0, Color(1, 0.85, 0.8, 0.35))
		draw_arc(seal_center, 12.0, 0, TAU, 24, Color(0.35, 0.10, 0.08, 0.55), 1.6)

	# 毛边：上下沿各画几段短线
	var rng := RandomNumberGenerator.new()
	rng.seed = 1958
	for i in 10:
		var x := rng.randf_range(-half.x, half.x)
		draw_line(
			Vector2(x, -figure_size.y), Vector2(x + rng.randf_range(5, 14), -figure_size.y),
			Color(0.55, 0.42, 0.26, 0.25), 2.0
		)
	# 悬停时封口微微掀起，暗示「可以打开」
	if hovered and not is_empty:
		draw_line(Vector2(-half.x * 0.6, -figure_size.y), Vector2(0, -figure_size.y * 1.06), Color(1, 1, 1, 0.18), 3.0)
