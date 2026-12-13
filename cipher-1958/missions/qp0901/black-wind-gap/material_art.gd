# 《密信·1958》Godot 原型 —— 构件绘制
#
# 通用材质由 StageArt 贴图绘制，受损构件仍叠加裂纹。
#
# **美术留位**：每个函数开头的 `_texture_for()` 一旦拿到位图，
# 就直接贴图并跳过程序化绘制。填图的位置只有一处：
# scripts/data/materials.gd 里的 `texture` 字段。
#
# 所有函数都是静态的，画在调用方传入的 CanvasItem 上；
# `world` 为 true 时按世界坐标画（构件自绘），false 时按控件局部坐标画。
extends RefCounted

const Materials := preload("materials.gd")
const StageArt := preload("res://scripts/mission_stage/stage_art.gd")

## 构件破损后用裂纹表达剩余耐久：低于这个比例开始出现裂纹
const CRACK_THRESHOLD := 0.75


static func texture_for(material_id: String) -> Texture2D:
	var path := Materials.texture_of(material_id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var loaded := load(path)
	return loaded as Texture2D


# ============================================================ 矩形构件

## 画一个矩形构件。`size` 为矩形尺寸，`center` 为矩形中心。
static func draw_box(
	canvas: CanvasItem,
	material_id: String,
	center: Vector2,
	size: Vector2,
	hp_ratio: float = 1.0,
	seed: int = 0,
	rotation: float = 0.0
) -> void:
	var texture := texture_for(material_id)
	if texture != null:
		var rect := Rect2(center - size / 2.0, size)
		canvas.draw_set_transform(center, rotation, Vector2.ONE)
		canvas.draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	canvas.draw_set_transform(center, rotation, Vector2.ONE)
	var rect := Rect2(-size / 2.0, size)
	match material_id:
		"glass":
			StageArt.draw_glass(canvas, rect)
		"steel":
			StageArt.draw_steel(canvas, rect)
		"stone":
			StageArt.draw_stone(canvas, rect)
		_:
			StageArt.draw_wood(canvas, rect)
	if hp_ratio < CRACK_THRESHOLD:
		_draw_cracks(canvas, rect, hp_ratio, seed)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 破损裂纹：耐久越低裂得越多（1~3 条），位置由 seed 固定。
static func _draw_cracks(canvas: CanvasItem, rect: Rect2, hp_ratio: float, seed: int) -> void:
	var cracks := 3 if hp_ratio < 0.35 else (2 if hp_ratio < 0.6 else 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 7
	for i in cracks:
		var point := rect.position + Vector2(rng.randf_range(0, rect.size.x), rng.randf_range(0, rect.size.y))
		var previous := point
		for step in 3:
			var next := previous + Vector2(
				rng.randf_range(-0.25, 0.25) * rect.size.x,
				rng.randf_range(-0.25, 0.25) * rect.size.y
			)
			canvas.draw_line(previous, next, Color(0.18, 0.12, 0.08, 0.65), 1.8)
			previous = next


# ============================================================ 圆形构件

static func draw_target(canvas: CanvasItem, center: Vector2, radius: float, hp_ratio: float = 1.0, seed: int = 0) -> void:
	var texture := texture_for("target")
	if texture != null:
		canvas.draw_texture_rect(texture, Rect2(center - Vector2(radius, radius), Vector2(radius * 2, radius * 2)), false)
		return
	StageArt.draw_target(canvas, center, radius)
	if hp_ratio < CRACK_THRESHOLD:
		_draw_cracks(canvas, Rect2(center - Vector2(radius, radius), Vector2(radius * 2, radius * 2)), hp_ratio, seed)


static func draw_glass_ball(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	var texture := texture_for("glass")
	if texture != null:
		canvas.draw_texture_rect(texture, Rect2(center - Vector2(radius, radius), Vector2(radius * 2, radius * 2)), false)
		return
	canvas.draw_circle(center, radius, Color(0.80, 0.91, 0.95, 0.85))
	canvas.draw_arc(center, radius, 0, TAU, 40, Color(0.43, 0.63, 0.71, 0.9), 2.0)
	canvas.draw_circle(center - Vector2(radius * 0.35, radius * 0.4), radius * 0.28, Color(1, 1, 1, 0.9))


## 投射物：科大校徽（金底 + 红环 + 五角星）
static func draw_emblem(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	var texture := texture_for("projectile")
	if texture != null:
		canvas.draw_texture_rect(texture, Rect2(center - Vector2(radius, radius), Vector2(radius * 2, radius * 2)), false)
		return
	StageArt.draw_emblem(canvas, center, radius)


# ============================================================ 通用部件

## 一张「旧纸」：纸色 + 毛边 + 双线内框。
static func draw_text(
	canvas: CanvasItem,
	font: Font,
	text: String,
	position: Vector2,
	font_size: int,
	color: Color = Color("3e2723"),
	outline: Color = Color(0, 0, 0, 0),
	outline_size: int = 0
) -> void:
	if font == null:
		return
	if outline_size > 0 and outline.a > 0.0:
		canvas.draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline)
	canvas.draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
