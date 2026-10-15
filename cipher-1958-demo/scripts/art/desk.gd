# 《密信·1958》Godot 原型 —— 书桌（主界面与信封界面共用的背景）
#
# README M-1 要求主界面是「3D 空间中的工作台的局部特写」，不是一个平面背景：
#   · 桌面带透视（近大远小），四边伸出画框 —— 被画框切掉的是桌沿，没有「桌面边框 + 四角」；
#   · 轻微俯视；指针移动时桌面 / 铺纸 / 道具按不同系数视差，制造纵深；
#   · 道具带落地投影与厚度（由 C1958Prop 自己画）。
#
# **美术留位**：`desk_texture` / `paper_texture` 一旦赋值，对应层就整张换成位图，
# 程序化绘制自动让位 —— 后期接入书桌照片 / 手绘素材时只改这里。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@export var desk_texture: Texture2D = null
@export var paper_texture: Texture2D = null
## 铺纸的缩放：信封界面要把纸放大一点，让信纸落在纸面正中
@export var paper_scale := 1.0

var parallax := Vector2.ZERO


func set_parallax(value: Vector2) -> void:
	parallax = value
	queue_redraw()


func _draw() -> void:
	_draw_room()
	_draw_desk()
	_draw_paper()


## 房间底色：中心亮、四边暗
func _draw_room() -> void:
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("5a3c22"))
	for i in 18:
		var t := float(i) / 17.0
		var inset := t * 420.0
		draw_rect(
			Rect2(inset, inset * 0.6, ROOM_SIZE.x - inset * 2, ROOM_SIZE.y - inset * 1.2),
			Color(0.42, 0.27, 0.13, 0.05)
		)


## 桌面：上窄下宽的梯形 + 从消失点发散的木纹
func _draw_desk() -> void:
	if desk_texture != null:
		# 位图模式同样保留视差：四边各留 24px 出血，按视差反向平移
		var bleed := Vector2(24, 16)
		draw_texture_rect(
			desk_texture,
			Rect2(-bleed + parallax * Vector2(10, 6), ROOM_SIZE + bleed * 2.0),
			false
		)
		return
	var top := 118.0 + parallax.y * 6.0
	var bottom := ROOM_SIZE.y + 220.0
	var top_half := 660.0
	var bottom_half := 1080.0
	var center := ROOM_SIZE.x / 2.0 + parallax.x * 10.0
	var bands := 12
	for i in bands:
		var t0 := float(i) / bands
		var t1 := float(i + 1) / bands
		var y0 := lerpf(top, bottom, t0)
		var y1 := lerpf(top, bottom, t1)
		var half0 := lerpf(top_half, bottom_half, t0)
		var half1 := lerpf(top_half, bottom_half, t1)
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(center - half0, y0), Vector2(center + half0, y0),
				Vector2(center + half1, y1), Vector2(center - half1, y1),
			]),
			Color("7d5730").lerp(Color("3d2511"), t0)
		)
	var vanish := Vector2(ROOM_SIZE.x / 2.0 + parallax.x * 4.0, top - 260.0)
	for i in 34:
		var x := lerpf(center - bottom_half, center + bottom_half, float(i) / 33.0)
		draw_line(vanish, Vector2(x, bottom), Color(0.16, 0.09, 0.04, 0.05 + 0.05 * sin(float(i) * 1.7)), 2.0)
	# 桌后沿暗部：制造纵深
	draw_rect(Rect2(0, 0, ROOM_SIZE.x, 34), Color(0, 0, 0, 0.55))


## 铺在桌面上的旧纸：标题与道具都落在纸面上，纸边出画
func _draw_paper() -> void:
	var offset := parallax * Vector2(4, 2)
	if paper_texture != null:
		var size := ROOM_SIZE * paper_scale
		draw_texture_rect(
			paper_texture,
			Rect2(offset + (ROOM_SIZE - size) / 2.0, size),
			false
		)
		return
	var rect := Rect2(Vector2(150 + offset.x, 44 + offset.y) - (ROOM_SIZE * (paper_scale - 1.0)) / 2.0, ROOM_SIZE * paper_scale)
	draw_set_transform(rect.get_center(), deg_to_rad(-1.4), Vector2.ONE)
	var local := Rect2(-rect.size / 2.0, rect.size)
	MaterialArt.draw_paper(self, local, 10.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
