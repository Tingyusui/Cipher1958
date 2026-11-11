# 《密信·1958》Godot 原型 —— 首页右上角齿轮（设置入口）
#
# 摄影稿里的齿轮是一整张底图，没法单独转：这里把齿轮原位裁出一片带羽化边的
# 贴图盖回去，悬停时让它轻微往复转动，并叠一圈暖光与缓转刻度环。
# 静止时贴图与底图逐像素重合，看不出第二层。
extends C1958MenuHotspot

const ART_SCALE := 5.0 / 7.0   # 1792×1024 定稿铺进 1280×720 的缩放
const HOVER_RATE := 5.0

@onready var overlay: Sprite2D = $Overlay

var _hover := 0.0
var _time := 0.0


func _ready() -> void:
	super()
	overlay.scale = Vector2.ONE * ART_SCALE
	hover_changed.connect(_on_hover_changed)
	set_process(false)


func _on_hover_changed(_is_hovered: bool) -> void:
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_hover = move_toward(_hover, 1.0 if hovered else 0.0, delta * HOVER_RATE)
	overlay.rotation = sin(_time * 1.7) * 0.05 * _hover
	overlay.scale = Vector2.ONE * ART_SCALE * (1.0 + 0.015 * _hover)
	queue_redraw()
	if _hover <= 0.0 and not hovered:
		set_process(false)


func _draw() -> void:
	if _hover <= 0.001:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 2.1)
	for i in 6:
		var t := float(i) / 6.0
		var radius := lerpf(64.0, 36.0, t)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.72, 0.36, 0.028 * _hover * (0.55 + 0.45 * pulse)))
	for i in 12:
		var angle := _time * 0.55 + TAU * float(i) / 12.0
		draw_arc(Vector2.ZERO, 44.0 + pulse * 2.0, angle, angle + 0.20, 8,
				Color(1.0, 0.86, 0.56, 0.55 * _hover), 1.6, true)
