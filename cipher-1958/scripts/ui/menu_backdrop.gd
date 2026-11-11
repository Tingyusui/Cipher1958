# 《密信·1958》Godot 原型 —— 首页定稿美术
#
# 一张 1792×1024 的摄影稿，按 cover 方式铺满 1280×720 画框：
# 等比放大到刚好盖住画面，多出的部分从上下裁掉（设计稿与画框只差 1.5%）。
# 指针视差由父节点 World 统一平移，热区与美术一起动，命中始终对齐。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@export var texture: Texture2D


func _draw() -> void:
	if texture == null:
		draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("0b0704"))
		return
	var tex_size := texture.get_size()
	var factor := maxf(ROOM_SIZE.x / tex_size.x, ROOM_SIZE.y / tex_size.y)
	var size := tex_size * factor
	draw_texture_rect(texture, Rect2((ROOM_SIZE - size) / 2.0, size), false)
