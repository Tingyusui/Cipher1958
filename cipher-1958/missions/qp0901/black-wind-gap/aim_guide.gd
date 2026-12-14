# 《密信·1958》Godot 原型 —— 瞄准反馈（弹弓木架 + 皮筋 + 校徽 + 轨迹预测 + 力度环）
#
# 对应 h5-demo/js/engine/renderer.js 的 drawSlingshot / drawTrajectory / drawAimMeter。
# 全部是只读绘制：位置来自关卡层，物理一律不在这里算。
extends Node2D

const Constants := preload("constants.gd")
const MaterialArt := preload("material_art.gd")
const StageArt := preload("res://scripts/mission_stage/stage_art.gd")

var anchor := Constants.DEFAULT_ANCHOR
var ground_y := Constants.DEFAULT_GROUND_Y
var pouch := Constants.DEFAULT_ANCHOR
var phase_name := "ready"
var power := 0.0
var angle_deg := 0.0
var trajectory := PackedVector2Array()
var hit_point := Vector2.INF
var visible_aids := false


func _draw() -> void:
	_draw_frame()
	if phase_name == "ready" or phase_name == "aiming":
		_draw_bands()
		_draw_emblem()
	if not visible_aids:
		return
	_draw_trajectory()
	_draw_meter()


# ============================================================ 弹弓

func _draw_frame() -> void:
	StageArt.draw_sling_frame(self, anchor, ground_y)


func _draw_bands() -> void:
	StageArt.draw_sling_bands(self, anchor, pouch)


func _draw_emblem() -> void:
	if phase_name != "ready" and phase_name != "aiming":
		return
	MaterialArt.draw_emblem(self, pouch, Constants.PROJECTILE_R)


func _draw_trajectory() -> void:
	StageArt.draw_trajectory(self, trajectory, hit_point)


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
	var font := ThemeDB.get_project_theme().get_font("font", "Calligraphy")
	var text := "%d%%  %d°" % [roundi(power * 100.0), roundi(angle_deg)]
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	MaterialArt.draw_text(
		self, font, text, anchor + Vector2(-size.x / 2.0, 118), 22,
		Color("3e2723"), Color(0.96, 0.90, 0.83, 0.9), 5
	)
