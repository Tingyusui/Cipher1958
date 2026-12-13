## QP0901 关卡共用的场景贴图和瞄准绘制。
extends RefCounted

const GOBI := preload("res://assets/art/qp0901/gobi_pass.webp")
const EARTH := preload("res://assets/art/qp0901/earth.webp")
const WOOD := preload("res://assets/art/qp0901/wood_plank.png")
const STAND := preload("res://assets/art/qp0901/wood_stand.png")
const CRATE := preload("res://assets/art/qp0901/pine_crate.png")
const STONE := preload("res://assets/art/qp0901/fieldstone.png")
const STEEL := preload("res://assets/art/qp0901/steel_bar.png")
const GLASS := preload("res://assets/art/qp0901/glass_panel.png")
const TARGET := preload("res://assets/art/qp0901/target_disc.png")
const EMBLEM := preload("res://assets/art/qp0901/enamel_token.png")
const SACK := preload("res://assets/art/qp0901/grain_sack.png")
const TENT := preload("res://assets/art/qp0901/canvas_tent.png")
const PAPER := preload("res://assets/art/panel_letter_paper.png")

const BACKDROP_BLEED := 480.0


static func draw_wood(canvas: CanvasItem, rect: Rect2, tint := Color("a57655")) -> void:
	canvas.draw_rect(rect, Color("4a2c20"))
	_draw_material(canvas, WOOD, rect, tint)
	canvas.draw_rect(rect, Color("3e281f"), false, 1.8)
	canvas.draw_line(rect.position + Vector2(1, 1), Vector2(rect.end.x - 1, rect.position.y + 1), Color("c8986d"), 1.1, true)


static func draw_steel(canvas: CanvasItem, rect: Rect2) -> void:
	_draw_material(canvas, STEEL, rect)


static func draw_glass(canvas: CanvasItem, rect: Rect2) -> void:
	_draw_material(canvas, GLASS, rect)


static func _draw_material(canvas: CanvasItem, texture: Texture2D, rect: Rect2, tint := Color.WHITE) -> void:
	if rect.size.y > rect.size.x:
		# Godot 转置贴图时也会交换绘制宽高，先交换尺寸以保持原轮廓。
		var transposed := Rect2(rect.position, Vector2(rect.size.y, rect.size.x))
		canvas.draw_texture_rect(texture, transposed, false, tint, true)
	else:
		canvas.draw_texture_rect(texture, rect, false, tint)


static func draw_stone(canvas: CanvasItem, rect: Rect2) -> void:
	if rect.size.x > rect.size.y * 2.7:
		var size := STONE.get_size()
		var face := Rect2(size * Vector2(0.23, 0.29), size * Vector2(0.55, 0.44))
		canvas.draw_texture_rect_region(STONE, rect, face)
		canvas.draw_rect(rect, Color(0.26, 0.20, 0.16, 0.62), false, 1.3)
	else:
		canvas.draw_texture_rect(STONE, rect, false)


static func draw_crate(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_texture_rect(CRATE, rect, false)


static func draw_paper(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_texture_rect(PAPER, rect, false)


static func draw_sack(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_texture_rect(SACK, Rect2(rect.position + Vector2(4, 5), rect.size), false, Color(0.20, 0.13, 0.09, 0.24))
	canvas.draw_texture_rect(SACK, rect, false)


static func draw_tent(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_texture_rect(TENT, rect, false, Color(0.89, 0.86, 0.79))


static func draw_target(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_texture_rect(TARGET, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)


static func draw_emblem(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	canvas.draw_texture_rect(EMBLEM, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)


static func draw_distance(canvas: CanvasItem, world: Vector2, texture: Texture2D = GOBI) -> void:
	# 上、下及横向留边覆盖开场拉远与画幅扩展。
	canvas.draw_texture_rect(texture, Rect2(-BACKDROP_BLEED, -300, world.x + BACKDROP_BLEED * 2.0, world.y + 440), false)


static func draw_ground(canvas: CanvasItem, world: Vector2, ground_y: float) -> void:
	var earth := Rect2(-BACKDROP_BLEED, ground_y, world.x + BACKDROP_BLEED * 2.0, world.y - ground_y + BACKDROP_BLEED)
	canvas.draw_texture_rect(EARTH, earth, false)
	canvas.draw_line(earth.position, earth.position + Vector2(earth.size.x, 0), Color(0.28, 0.20, 0.15, 0.32), 2.0)


static func draw_sling_frame(canvas: CanvasItem, anchor: Vector2, ground_y: float) -> void:
	var frame := Rect2(anchor.x - 30.0, anchor.y - 10.0, 60.0, ground_y - anchor.y + 10.0)
	canvas.draw_texture_rect(STAND, frame, false)


static func draw_sling_bands(canvas: CanvasItem, anchor: Vector2, pouch: Vector2) -> void:
	var band := Color(0.24, 0.16, 0.12, 0.85)
	canvas.draw_line(Vector2(anchor.x - 20, anchor.y - 6), pouch, band, 5.0)
	canvas.draw_line(Vector2(anchor.x + 20, anchor.y - 6), pouch, band, 5.0)


static func draw_trajectory(canvas: CanvasItem, trajectory: PackedVector2Array, hit_point: Vector2) -> void:
	if trajectory.is_empty():
		return
	for i in trajectory.size():
		var t := float(i) / float(trajectory.size())
		var radius := 5.0 - t * 2.6
		canvas.draw_circle(trajectory[i], radius, Color(0.97, 0.95, 0.89, 0.75 * (1.0 - t * 0.85)))
		canvas.draw_arc(trajectory[i], radius, 0, TAU, 12, Color(0.24, 0.15, 0.14, 0.35 * (1.0 - t)), 1.0)
	if hit_point.is_finite():
		canvas.draw_arc(hit_point, 12.0, 0, TAU, 24, Color("8d2f26"), 2.0)
		canvas.draw_line(hit_point - Vector2(18, 0), hit_point + Vector2(18, 0), Color("8d2f26"), 2.0)
		canvas.draw_line(hit_point - Vector2(0, 18), hit_point + Vector2(0, 18), Color("8d2f26"), 2.0)
