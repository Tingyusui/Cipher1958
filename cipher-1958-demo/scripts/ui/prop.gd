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

var hovered := false
var lift := 0.0
var active := true          # 全通关时信封为空：仍可点，但给出提示而不是进关卡（M-5）
var hint := ""


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = figure_size * 1.2
	var collider := CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)
	position = base_position
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)
	hint = _default_hint()
	set_process(true)


func _process(delta: float) -> void:
	var target := LIFT if hovered else 0.0
	if absf(target - lift) < 0.05:
		return
	lift = lerpf(lift, target, clampf(delta * 10.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	_draw_shadow()
	draw_set_transform(Vector2(0, -lift), 0.0, Vector2.ONE)
	_draw_figure()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_shadow() -> void:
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
