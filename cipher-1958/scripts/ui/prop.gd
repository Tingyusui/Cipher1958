# 《密信·1958》Godot 原型 —— 桌面道具基类（信封 / 公文包共用）
#
# 两件道具的交互规则完全一致（M-2 / M-3）：悬停微微抬起、投影变长、指针变为可点击，
# 点击后播放「推近 + 拾起」动效再切场景；文字控件悬停时画一笔毛笔下划线（M-9）。
#
# 子类只需实现 `_draw_figure()`（道具本体）与 `_default_hint()`（悬停提示语）。
class_name C1958Prop
extends Area2D

## 道具被点击（主界面据此切场景）
signal activated

const LIFT := 12.0
const COLOR_SHADOW := Color(0.24, 0.14, 0.05, 0.5)

@export var label := ""
## 道具本体尺寸（用于投影与点击范围）
@export var figure_size := Vector2(200, 130)
## 布局：以「底部中心」为锚点
@export var base_position := Vector2.ZERO
## 美术留位：赋值后道具本体整张换成位图（等比 contain 进 figure_size 框，底边对齐锚点），
## 子类的 _draw_figure() 程序化绘制自动让位；投影 / 抬起 / 点击范围规则不变。
@export var figure_texture: Texture2D = null

var hovered := false
var lift := 0.0
var active := true          # 全通关时信封为空：仍可点，但给出提示而不是进关卡（M-5）
var hint := ""

var _collider: CollisionShape2D = null


func _ready() -> void:
	position = base_position
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)
	hint = _default_hint()
	set_process(true)
	# setup() 在父节点 _ready 里才会定下 figure_size，碰撞盒推迟到那之后再造
	call_deferred("_build_collider")


func _build_collider() -> void:
	var shape := RectangleShape2D.new()
	shape.size = figure_size * 1.2
	_collider = CollisionShape2D.new()
	_collider.shape = shape
	add_child(_collider)


func _process(delta: float) -> void:
	var target := LIFT if hovered else 0.0
	if absf(target - lift) < 0.05:
		return
	lift = lerpf(lift, target, clampf(delta * 10.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	_draw_shadow()
	draw_set_transform(Vector2(0, -lift), 0.0, Vector2.ONE)
	if figure_texture != null:
		_draw_figure_bitmap()
	else:
		_draw_figure()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 位图道具：等比 contain 进 figure_size 框，底边对齐锚点（与程序化绘制的坐标约定一致）
func _draw_figure_bitmap() -> void:
	var tex_size := figure_texture.get_size()
	var factor := minf(figure_size.x / tex_size.x, figure_size.y / tex_size.y)
	var draw_size := tex_size * factor
	draw_texture_rect(
		figure_texture,
		Rect2(Vector2(-draw_size.x / 2.0, -draw_size.y), draw_size),
		false
	)


func _draw_shadow() -> void:
	# 位图道具自带烘焙光影，投影用径向渐变椭圆补一片柔和的落地影；
	# 程序化道具维持原来的「同心圆 + 底带」画法
	if figure_texture != null:
		_draw_soft_ellipse_shadow()
		return
	var width := figure_size.x * (1.32 if hovered else 1.2)
	var height := figure_size.y * 0.34 + lift * 0.6
	var center := Vector2(0, -height * 0.35)
	for i in 6:
		var t := float(i) / 5.0
		draw_circle(
			center, width * (0.5 - t * 0.06),
			Color(COLOR_SHADOW, COLOR_SHADOW.a * (0.22 - t * 0.03))
		)
	draw_rect(
		Rect2(-width / 2.0, center.y - height / 2.0, width, height),
		Color(0.24, 0.14, 0.05, 0.16)
	)


static var _soft_shadow_tex: GradientTexture2D = null

func _draw_soft_ellipse_shadow() -> void:
	if _soft_shadow_tex == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0, 0, 0, 0.62))
		gradient.set_color(1, Color(0, 0, 0, 0))
		_soft_shadow_tex = GradientTexture2D.new()
		_soft_shadow_tex.gradient = gradient
		_soft_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_soft_shadow_tex.fill_to = Vector2(1.0, 0.5)
		_soft_shadow_tex.width = 128
		_soft_shadow_tex.height = 128
	var width := figure_size.x * (0.92 if hovered else 0.84) + lift * 2.0
	var height := width * 0.16
	draw_texture_rect(
		_soft_shadow_tex,
		Rect2(Vector2(-width / 2.0, -height * 0.8), Vector2(width, height)),
		false,
		Color(0.24, 0.14, 0.05, 0.55)
	)


## 子类实现：以原点为「本体底部中心」绘制道具。
func _draw_figure() -> void:
	pass


## 子类实现：悬停提示语。
func _default_hint() -> String:
	return label


func _on_mouse_entered() -> void:
	hovered = true
	set_process(true)


func _on_mouse_exited() -> void:
	hovered = false


func _on_input_event(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		Sfx.click()
		activated.emit()


## 点击时的「推近 / 拾起」动效：本体向画面中心上方升起并放大，然后回调。
func play_pickup(center: Vector2, done: Callable) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2(1.12, 1.12), 0.32).set_trans(Tween.TRANS_SINE)
	tween.tween_property(
		self, "position", base_position.lerp(center, 0.18) - Vector2(0, 26), 0.32
	).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(done)
