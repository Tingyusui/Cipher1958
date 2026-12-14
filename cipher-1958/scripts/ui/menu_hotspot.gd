# 《密信·1958》Godot 原型 —— 首页热区
#
# 定稿首页是一张整体摄影稿，道具没有独立节点；这里用「贴合道具轮廓的多边形」
# 接管鼠标事件：悬停变手型并发出 hover_changed，点击发出 activated。
# 多边形坐标写的是 1280×720 画框内的局部坐标（由美术像素 ×0.7143 换算）。
class_name C1958MenuHotspot
extends Area2D

signal activated
signal hover_changed(is_hovered: bool)

@export var element_name := ""
@export var hint := ""
@export var hit_polygon := PackedVector2Array()

var hovered := false
var enabled := true


func _ready() -> void:
	input_pickable = true
	var shape := CollisionPolygon2D.new()
	shape.polygon = hit_polygon
	add_child(shape)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)


func _on_mouse_entered() -> void:
	if not enabled:
		return
	hovered = true
	Sfx.play("hover")
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	hover_changed.emit(true)


func _on_mouse_exited() -> void:
	hovered = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	hover_changed.emit(false)


func _on_input_event(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton \
			and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		activated.emit()
