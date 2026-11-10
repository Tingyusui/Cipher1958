# 《密信·1958》Godot 原型 —— 瞄准反馈（弹弓木架 + 皮筋 + 校徽 + 轨迹预测 + 力度环）
#
# 对应 h5-demo/js/engine/renderer.js 的 drawSlingshot / drawTrajectory / drawAimMeter。
# 全部是只读绘制：位置来自关卡层，物理一律不在这里算。
#
# **美术留位**：木架与皮筋现在是程序化画的，要换成素材时给 `slingshot_texture`
# 赋值即可（见 set_texture），程序化绘制自动让位。
extends Node2D

var anchor := C1958Constants.DEFAULT_ANCHOR
var ground_y := C1958Constants.DEFAULT_GROUND_Y
var pouch := C1958Constants.DEFAULT_ANCHOR
var phase_name := "ready"
var power := 0.0
var angle_deg := 0.0
var trajectory := PackedVector2Array()
var hit_point := Vector2.INF
var visible_aids := false

var slingshot_texture: Texture2D = null


func _draw() -> void:
	_draw_frame()
	if not visible_aids:
		return
	_draw_bands()
	_draw_emblem()
	_draw_trajectory()
	_draw_meter()


# ============================================================ 弹弓

func _draw_frame() -> void:
	if slingshot_texture != null:
		draw_texture_rect(slingshot_texture, Rect2(anchor - Vector2(40, 120), Vector2(80, 150)), false)
		return
	var wood := Color("6b4423")
	draw_line(Vector2(anchor.x, ground_y), Vector2(anchor.x, anchor.y + 34), wood, 14.0)
	draw_line(Vector2(anchor.x, anchor.y + 36), Vector2(anchor.x - 20, anchor.y - 6), wood, 11.0)
	draw_line(Vector2(anchor.x, anchor.y + 36), Vector2(anchor.x + 20, anchor.y - 6), wood, 11.0)
	# 高光：让木架有体积感
	draw_line(
		Vector2(anchor.x - 4, ground_y - 20), Vector2(anchor.x - 4, anchor.y + 40),
		Color(1.0, 0.92, 0.78, 0.25), 3.0
	)


func _draw_bands() -> void:
	var band := Color(0.24, 0.16, 0.12, 0.85)
	draw_line(Vector2(anchor.x - 20, anchor.y - 6), pouch, band, 5.0)
	draw_line(Vector2(anchor.x + 20, anchor.y - 6), pouch, band, 5.0)


func _draw_emblem() -> void:
	if phase_name != "ready" and phase_name != "aiming":
		return
	MaterialArt.draw_emblem(self, pouch, C1958Constants.PROJECTILE_R)


func _draw_trajectory() -> void:
	if trajectory.is_empty():
		return
	for i in trajectory.size():
		var t := float(i) / float(trajectory.size())
		var radius := 5.0 - t * 2.6
		draw_circle(trajectory[i], radius, Color(0.97, 0.95, 0.89, 0.75 * (1.0 - t * 0.85)))
		draw_arc(trajectory[i], radius, 0, TAU, 12, Color(0.24, 0.15, 0.14, 0.35 * (1.0 - t)), 1.0)
	if hit_point.is_finite():
		draw_arc(hit_point, 12.0, 0, TAU, 24, Color("8d2f26"), 2.0)
		draw_line(hit_point - Vector2(18, 0), hit_point + Vector2(18, 0), Color("8d2f26"), 2.0)
		draw_line(hit_point - Vector2(0, 18), hit_point + Vector2(0, 18), Color("8d2f26"), 2.0)


func _draw_meter() -> void:
	# 力度环：起点 -153°，扫过 126°
	var from := -PI * 0.85
	draw_arc(anchor, 78.0, from, from + PI * 0.7, 32, Color(0.24, 0.15, 0.14, 0.35), 6.0)
	var color := Color("8d2f26") if power > 0.85 else Color("8b4513")
	draw_arc(anchor, 78.0, from, from + PI * 0.7 * power, 32, color, 7.0)
	# 发射方向虚线
	var direction := Vector2(cos(deg_to_rad(angle_deg)), -sin(deg_to_rad(angle_deg)))
	for i in 6:
		var start := anchor + direction * (18.0 + i * 22.0)
		draw_line(start, start + direction * 12.0, Color(0.24, 0.15, 0.14, 0.5), 2.0)
	# 数值
	var font := C1958Fonts.calligraphy()
	var text := "%d%%  %d°" % [roundi(power * 100.0), roundi(angle_deg)]
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	MaterialArt.draw_text(
		self, font, text, anchor + Vector2(-size.x / 2.0, 118), 22,
		C1958Theme.INK, Color(0.96, 0.90, 0.83, 0.9), 5
	)


## 换木架素材（美术后期接入时调用）。
func set_texture(texture: Texture2D) -> void:
	slingshot_texture = texture
	queue_redraw()
