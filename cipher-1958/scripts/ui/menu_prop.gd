# 《密信·1958》Godot 原型 —— 道具热区（首页信封 / 公文包、信封特写）
#
# 摄影稿里的道具是烘焙图层，没法像齿轮那样单独裁出来转；反馈只做「光」：
# 悬停时沿道具轮廓亮起一圈加色暖光，内侧透出被灯照亮的暖色，并让亮度缓慢呼吸；
# 移出后熄灭。加色混合叠在摄影稿上，暗木桌处能把边缘照亮，亮纸面处也不会压暗纹理。
# idle_strength > 0 时改为常亮呼吸（P2 信封特写用它提示可点击）。
extends C1958MenuHotspot

const HOVER_RATE := 5.0
const BREATH_RATE := 1.76

@export var glow_color := Color(1.0, 0.76, 0.42)
@export var glow_strength := 1.0
@export_range(0.0, 1.0) var idle_strength := 0.0
@export var glow_scale := 1.0

var _hover := 0.0
var _time := 0.0


func _ready() -> void:
	super()
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	hover_changed.connect(_on_hover_changed)
	set_process(idle_strength > 0.0)


func _on_hover_changed(_is_hovered: bool) -> void:
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_hover = move_toward(_hover, 1.0 if hovered else 0.0, delta * HOVER_RATE)
	queue_redraw()
	if _hover <= 0.0 and not hovered and idle_strength <= 0.0:
		set_process(false)


func _draw() -> void:
	var active := maxf(_hover, idle_strength)
	if active <= 0.001 or hit_polygon.size() < 3:
		return
	# 明暗呼吸：从最暗处起步，约 3.6s 一次完整起伏
	var breath := 0.5 + 0.5 * sin(_time * BREATH_RATE - PI * 0.5)
	var swell := 0.60 + 0.40 * breath
	var center := Vector2.ZERO
	for point in hit_polygon:
		center += point
	center /= float(hit_polygon.size())
	# 表面亮度呼吸：四层由外向内递进，整件道具随呼吸被暖光提亮
	for i in 4:
		var inset := 1.0 - 0.02 * float(i)
		var shape := PackedVector2Array()
		for point in hit_polygon:
			shape.append(center + (point - center) * inset)
		var alpha := (0.012 + 0.028 * breath) * (1.0 - 0.22 * float(i))
		draw_colored_polygon(shape, Color(glow_color, alpha * glow_strength * active))
	# 沿轮廓的三层柔光：宽而淡的溢出，亮度与表面同呼吸，不画硬边
	var outline := hit_polygon.duplicate()
	outline.append(hit_polygon[0])
	draw_polyline(outline, Color(glow_color, 0.060 * glow_strength * active * swell), 26.0 * glow_scale, true)
	draw_polyline(outline, Color(glow_color, 0.115 * glow_strength * active * swell), 10.0 * glow_scale, true)
	draw_polyline(outline, Color(glow_color, 0.175 * glow_strength * active * swell), 3.0 * glow_scale, true)
