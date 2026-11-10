# 《密信·1958》Godot 原型 —— 构件绘制
#
# 每种材质一套程序化画法，与 h5-demo/js/engine/renderer.js 的观感对齐：
# 玻璃（半透明 + 高光）、木板（渐变 + 木纹）、石头（渐变 + 石斑）、
# 钢材（金属渐变 + 铆钉）、目标物（同心环）、校徽（圆心五角星）。
#
# **美术留位**：每个函数开头的 `_texture_for()` 一旦拿到位图，
# 就直接贴图并跳过程序化绘制。填图的位置只有一处：
# scripts/data/materials.gd 里的 `texture` 字段。
#
# 所有函数都是静态的，画在调用方传入的 CanvasItem 上；
# `world` 为 true 时按世界坐标画（构件自绘），false 时按控件局部坐标画。
class_name MaterialArt
extends RefCounted

## 构件破损后用裂纹表达剩余耐久：低于这个比例开始出现裂纹
const CRACK_THRESHOLD := 0.75


static func texture_for(material_id: String) -> Texture2D:
	var path := C1958Materials.texture_of(material_id)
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
			_draw_glass(canvas, rect)
		"steel":
			_draw_steel(canvas, rect)
		"stone":
			_draw_stone(canvas, rect, seed)
		_:
			_draw_wood(canvas, rect)
	if hp_ratio < CRACK_THRESHOLD:
		_draw_cracks(canvas, rect, hp_ratio, seed)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_glass(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color(0.78, 0.90, 0.94, 0.62))
	canvas.draw_rect(rect, Color(0.43, 0.63, 0.71, 1.0), false, 2.0)
	canvas.draw_line(
		rect.position + Vector2(3, rect.size.y * 0.18),
		rect.position + Vector2(rect.size.x - 3, rect.size.y * 0.10),
		Color(1, 1, 1, 0.7), 2.0
	)


static func _draw_wood(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color("8b5a2b"))
	canvas.draw_rect(rect, Color("5b3a1c"), false, 2.0)
	# 木纹：沿长边等分几条细线
	var lines := maxi(2, int(minf(rect.size.x, rect.size.y) / 12.0))
	var horizontal := rect.size.x >= rect.size.y
	for i in range(1, lines):
		var t := float(i) / lines
		if horizontal:
			var y := rect.position.y + rect.size.y * t
			canvas.draw_line(Vector2(rect.position.x + 4, y), Vector2(rect.end.x - 4, y), Color(0.35, 0.23, 0.11, 0.45), 1.4)
		else:
			var x := rect.position.x + rect.size.x * t
			canvas.draw_line(Vector2(x, rect.position.y + 4), Vector2(x, rect.end.y - 4), Color(0.35, 0.23, 0.11, 0.45), 1.4)


static func _draw_steel(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color("6e7b8b"))
	canvas.draw_rect(rect, Color("3f4854"), false, 2.0)
	for corner in [Vector2(7, 7), Vector2(rect.size.x - 7, 7), Vector2(7, rect.size.y - 7), Vector2(rect.size.x - 7, rect.size.y - 7)]:
		canvas.draw_circle(rect.position + corner, 2.6, Color(0.86, 0.89, 0.93, 0.55))


static func _draw_stone(canvas: CanvasItem, rect: Rect2, seed: int) -> void:
	canvas.draw_rect(rect, Color("7d766c"))
	canvas.draw_rect(rect, Color("55504a"), false, 2.2)
	# 石斑：按 seed 固定，重画不会跳动
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var count := maxi(4, int(rect.size.x * rect.size.y / 900.0))
	for i in count:
		var point := rect.position + Vector2(rng.randf_range(4, rect.size.x - 4), rng.randf_range(4, rect.size.y - 4))
		canvas.draw_circle(point, rng.randf_range(1.2, 3.6), Color(0.24, 0.22, 0.20, 0.28))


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
	var rings := [
		[1.0, "b0342a"], [0.78, "f2e2c4"], [0.58, "c0392b"], [0.38, "d9a441"], [0.18, "3e2723"],
	]
	for ring in rings:
		canvas.draw_circle(center, radius * float(ring[0]), Color(ring[1]))
	canvas.draw_arc(center, radius, 0, TAU, 48, Color(0.24, 0.12, 0.08, 0.6), 2.0)
	canvas.draw_circle(center - Vector2(radius * 0.3, radius * 0.35), radius * 0.16, Color(1, 1, 1, 0.28))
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
	canvas.draw_circle(center, radius, Color("d9a441"))
	canvas.draw_arc(center, radius, 0, TAU, 40, Color("8d2f26"), 2.4)
	canvas.draw_arc(center, radius * 0.7, 0, TAU, 36, Color(0.55, 0.18, 0.15, 0.75), 1.6)
	canvas.draw_colored_polygon(_star_points(center, radius * 0.55, radius * 0.24, 5), Color("8d2f26"))


static func _star_points(center: Vector2, outer: float, inner: float, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var radius := outer if i % 2 == 0 else inner
		var angle := -PI / 2.0 + float(i) * PI / points
		out.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return out


# ============================================================ 通用部件

## 一张「旧纸」：纸色 + 毛边 + 双线内框。
static func draw_paper(canvas: CanvasItem, rect: Rect2, border: float = 6.0) -> void:
	canvas.draw_rect(rect, C1958Theme.PAPER)
	canvas.draw_rect(rect, Color(0.55, 0.38, 0.20, 0.25), false, 1.0)
	var inner := rect.grow(-border)
	canvas.draw_rect(inner, Color(0.55, 0.38, 0.20, 0.18), false, 1.0)
	# 毛边：沿上下边画几段短线，模拟手工纸的不齐
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rect.size.x * 7 + rect.size.y * 13)
	var count := int(rect.size.x / 26.0)
	for i in count:
		var x := rect.position.x + rng.randf_range(0, rect.size.x)
		var length := rng.randf_range(6, 18)
		var alpha := rng.randf_range(0.05, 0.14)
		canvas.draw_line(Vector2(x, rect.position.y), Vector2(x + length, rect.position.y), Color(0.35, 0.24, 0.13, alpha), 2.0)
		canvas.draw_line(Vector2(x, rect.end.y), Vector2(x + length, rect.end.y), Color(0.35, 0.24, 0.13, alpha), 2.0)


## 墨色文字（可带一笔描边，替代表情文字用的阴影）。
static func draw_text(
	canvas: CanvasItem,
	font: Font,
	text: String,
	position: Vector2,
	font_size: int,
	color: Color = C1958Theme.INK,
	outline: Color = Color(0, 0, 0, 0),
	outline_size: int = 0
) -> void:
	if font == null:
		return
	if outline_size > 0 and outline.a > 0.0:
		canvas.draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline)
	canvas.draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
