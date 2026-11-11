# 《密信·1958》Godot 原型 —— 黑风口的风向预告与沙尘视觉（W-3）
#
# 纯代码绘制的 Node2D 层，由 C1958SandstormLevel 创建，不改动原有关卡 HUD：
#   · 顶部居中：风向袋 + 当前发 / 下一发的风向风力文字预告；
#   · 沙尘暴发次：半透明沙色纱幕 + 顺风向漂移的沙线，HUD（CanvasLayer）在其上不受影响；
#   · 所有漂移都是时间的确定函数，不引入随机，不干扰 W-1 的可复现要求。
extends Node2D

var host: C1958SandstormLevel
var _time := 0.0

const INK := Color(0.96, 0.90, 0.78)
const PANEL := Color(0.12, 0.08, 0.05, 0.55)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if host == null:
		return
	var wind := host.current_wind()
	if host.phase == "won" or host.phase == "lost":
		return
	if host.is_storm(wind):
		_draw_storm(host.wind_ax(wind))
	_draw_forecast(wind, host.next_wind())


# ============================================================ 沙尘（不遮 HUD，不完全遮画面）

func _draw_storm(ax: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, C1958Constants.WORLD), Color(0.86, 0.72, 0.50, 0.10))
	var dir := 1.0 if ax >= 0.0 else -1.0
	for i in 36:
		var y := fmod(i * 97.0, C1958Constants.WORLD.y)
		var speed := (240.0 + 40.0 * (i % 5)) * dir
		var x := fmod(i * 173.0 + _time * speed + 3000.0, 1500.0) - 110.0
		var length := 40.0 + 12.0 * (i % 4)
		var alpha := 0.08 + 0.02 * (i % 4)
		draw_line(Vector2(x, y), Vector2(x + length * dir, y + 6.0 * dir),
			Color(0.62, 0.50, 0.34, alpha), 1.5 + 0.5 * (i % 3), true)


# ============================================================ 风向袋 + 逐发预告

func _draw_forecast(wind: Dictionary, next: Dictionary) -> void:
	var rect := Rect2(430, 10, 420, 58)
	draw_rect(rect, PANEL)
	draw_rect(rect, Color(0.86, 0.70, 0.45, 0.6), false, 1.0)
	var font: Font = C1958Fonts.body()
	draw_string(font, Vector2(448, 34), "本发  " + _wind_text(wind),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	var next_text := "下一发  " + (_wind_text(next) if not next.is_empty() else "已是最后一发")
	draw_string(font, Vector2(448, 57), next_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, 0.8))
	_draw_sock(Vector2(826, 16), host.wind_ax(wind), host.is_storm(wind))


## 风向袋：杆顶小三角，指向风的去向；沙尘暴时染成警示红。
func _draw_sock(top: Vector2, ax: float, storm: bool) -> void:
	draw_line(top, top + Vector2(0, 44), INK, 2.0, true)
	var dir := 1.0 if ax >= 0.0 else -1.0
	var color := Color(0.86, 0.42, 0.26) if storm else Color(0.92, 0.80, 0.55)
	var tip := top + Vector2(26 * dir, 8)
	draw_colored_polygon(PackedVector2Array([top + Vector2(0, 2), top + Vector2(0, 18), tip]), color)


func _wind_text(wind: Dictionary) -> String:
	if wind.is_empty():
		return "无风"
	var ax := host.wind_ax(wind)
	if is_zero_approx(ax):
		return "无风"
	var arrow := "→" if ax > 0.0 else "←"
	var level := clampi(int(round(absf(ax) / 50.0)), 1, 6)
	var text := "%s %d 级 · %s" % [arrow, level, "顺风" if ax > 0.0 else "逆风"]
	if host.is_storm(wind):
		text += " · 沙尘暴"
	return text
