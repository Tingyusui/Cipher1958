# 《密信·1958》Godot 原型 —— 桌上的公文包（主界面右道具）
#
# 造型要求（M-3）：做旧棕色皮革、双铜扣、皮质提手，包身**压印「档案」二字**；
# 悬停规则与信封一致；点击后推近 + 开合翻盖再切场景。
#
# 无任何通关记录时**仍可打开**（M-6）：包里是一张空白档案页 + 说明，不是禁用态。
extends C1958Prop

var has_files := false

const LEATHER := Color("6b4226")
const LEATHER_DARK := Color("4a2c17")
const COPPER := Color("b98a4b")

## 美术位图：双铜扣、皮提手、「档案」压印都在位图里（M-3）
const TEXTURE_CASE: Texture2D = preload("res://assets/art/prop_briefcase.png")


func setup(files: bool) -> void:
	has_files = files
	figure_size = Vector2(350, 322)
	base_position = Vector2(880, 540)
	label = "档案"
	figure_texture = TEXTURE_CASE
	queue_redraw()


func _default_hint() -> String:
	return "翻看已归档的密信" if has_files else "档案尚未归档"


func _draw_figure() -> void:
	var half := figure_size / 2.0
	var body := Rect2(-half, figure_size)

	# 提手（皮质，拱形）
	draw_arc(Vector2(0, -figure_size.y), 34.0, PI, TAU, 24, LEATHER_DARK, 9.0)
	draw_arc(Vector2(0, -figure_size.y), 34.0, PI, TAU, 24, Color(0.55, 0.36, 0.20, 0.55), 3.0)

	# 包身：上盖 + 主体（悬停时上盖抬起一点）
	var lid_lift := 6.0 if hovered else 0.0
	var lid := Rect2(Vector2(-half.x, -figure_size.y * 0.55 - lid_lift), Vector2(figure_size.x, figure_size.y * 0.63))
	draw_rect(body, LEATHER)
	draw_rect(lid, LEATHER.lightened(0.08))
	draw_rect(body, LEATHER_DARK, false, 2.4)
	draw_rect(lid, LEATHER_DARK, false, 2.0)

	# 压印「档案」二字
	var font := C1958Fonts.calligraphy()
	var emboss := "档案"
	var size := font.get_string_size(emboss, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	MaterialArt.draw_text(
		self, font, emboss, Vector2(-size.x / 2.0, body.position.y + figure_size.y * 0.52), 30,
		Color(0.20, 0.11, 0.05, 0.85), Color(0.85, 0.72, 0.52, 0.5), 4
	)

	# 双铜扣
	for x in [-half.x * 0.62, half.x * 0.62]:
		var center := Vector2(x, -figure_size.y * 0.06)
		draw_circle(center, 9.0, COPPER)
		draw_circle(center, 9.0, Color(0.30, 0.19, 0.08, 0.7), false, 2.0)
		draw_circle(center - Vector2(2.5, 2.5), 3.0, Color(1, 0.94, 0.78, 0.6))

	# 皮革划痕：按固定种子，重画不跳
	var rng := RandomNumberGenerator.new()
	rng.seed = 1959 if has_files else 1958
	for i in 8:
		var start := Vector2(rng.randf_range(-half.x + 8, half.x - 8), rng.randf_range(-figure_size.y + 8, -8))
		draw_line(start, start + Vector2(rng.randf_range(-16, 16), rng.randf_range(-6, 6)), Color(0.16, 0.09, 0.04, 0.25), 1.4)
