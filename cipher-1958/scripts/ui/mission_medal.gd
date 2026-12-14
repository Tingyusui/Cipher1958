## 公文包后盖与放大展示共用的勋章。图案、名称、回忆随任务 ID，不随挂放次序。
extends Control

const BRASS := preload("res://assets/art/qp0901/enamel_token.png")
const INK := Color("391e11")
const BRONZE := Color("88471f")
const GOLD := Color("d59340")
const LIGHT := Color("ffe5a0")
const IVORY := Color("fff3ca")
const RED := Color("b43022")

const MEDALS := {
	20000: {
		"title": "读风", "glaze": Color("295354"), "tips": 16, "inner": 98,
		"memory": "把站志从书架上取下来，书缝里还往外落沙。翻到那一页，只见一行小字，写的是「大风，工作照常」。",
	},
	20001: {
		"title": "存稿", "glaze": Color("7b2c22"), "tips": 8, "inner": 99,
		"memory": "两包图纸在长桌上摊了一夜。天快亮时，同伴拂去纸角的烟灰，把最后一个尺寸念了出来。",
	},
	20002: {
		"title": "一粒", "glaze": Color("435634"), "tips": 12, "inner": 95,
		"memory": "木箱挪开，账本摊在交接台上。记到最后一份，有人把秤盘里剩的那一粒粮食也捡回了袋里。",
	},
	20003: {
		"title": "初光", "glaze": Color("97271b"), "tips": 16, "inner": 90,
		"memory": "我们都记得",
	},
	30000: {
		"title": "双响", "glaze": Color("26465f"), "tips": 24, "inner": 100,
		"memory": "弦只响了一声，木牌却一前一后响了两声。我们蹲在地上数了两遍，十三面，一面也不少。",
	},
	30001: {
		"title": "流火", "glaze": Color("53302c"), "tips": 6, "inner": 94,
		"memory": "一阵风从门缝挤进来，两张红脸一齐翻了面。小陆笑得握不住笔，末了那一圈，还是我替他画的。",
	},
	30002: {
		"title": "连环", "glaze": Color("1f5149"), "tips": 8, "inner": 91,
		"memory": "飞靶停了，细铜丝还在窗前打着转。小陆把记录纸推过来，两道弧线中间，工工整整地写着你的名字。",
	},
}

var mission_id := 0:
	set(value):
		mission_id = value
		queue_redraw()


static func name_for(id: int) -> String:
	return MEDALS.get(id, {}).get("title", "纪念")


static func memory_for(id: int) -> String:
	return MEDALS.get(id, {}).get("memory", "")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	# 章心为原点。包含绶带、包边、右下投影的画幅为 236 × 300。
	var ratio := minf(size.x / 236.0, size.y / 300.0)
	if ratio <= 0.0:
		return
	draw_set_transform(size * 0.5 + Vector2(0, 36) * ratio, 0, Vector2.ONE * ratio)
	var style: Dictionary = MEDALS.get(mission_id, MEDALS[20003])
	_ribbon(Color("254a56") if mission_id >= 30000 else Color("972d23"))
	_cast(style.tips, style.inner, style.glaze)
	match mission_id:
		20000: _windsock()
		20001: _scroll()
		20002: _wheat()
		30000: _echo()
		30001: _flame()
		30002: _links()
		_: _star()
	# 珐琅釉面上方的弧光。
	draw_arc(Vector2.ZERO, 69, 3.49, 4.96, 32, Color(1, 0.94, 0.73, 0.23), 3, true)


func _ribbon(silk: Color) -> void:
	# 两路来信分别用绛红、靛青织带，织纹与金线一起收进下端的吊环。
	_fill([-58,-174, 62,-174, 62,-137, 4,-109, -58,-137], Color(0.08, 0.04, 0.01, 0.45))
	for i in range(-56, 57, 2):
		var x := absi(i)
		var stripe := silk
		if x >= 50 or (x >= 36 and x <= 42):
			stripe = GOLD
		elif x == 30:
			stripe = LIGHT
		var bottom := -115.0 - x * 0.49
		var shade := stripe.lightened(0.08 * sin(i * 0.14)).darkened(0.12 if i % 4 else 0.0)
		draw_line(Vector2(i, -174), Vector2(i, bottom), shade, 2.4)
		draw_line(Vector2(i, -174), Vector2(i, bottom), Color(0, 0, 0, 0.14), 0.9, true)
	_fill([-57,-175, 57,-175, 57,-156, 12,-166, -57,-148], Color(0.09, 0.01, 0, 0.22))
	draw_rect(Rect2(-63, -182, 126, 13), INK)
	draw_rect(Rect2(-61, -181, 122, 10), BRONZE)
	draw_rect(Rect2(-61, -180, 122, 5), GOLD)
	draw_line(Vector2(-61, -180), Vector2(61, -180), LIGHT, 1.5)
	for x in [-53, 53]:
		_stud(Vector2(x, -176), 3.7)
	for r in [15, 11]:
		draw_circle(Vector2(0, -113), r, INK, false, 5.0, true)
	draw_circle(Vector2(0, -113), 13, GOLD, false, 5.0, true)
	draw_arc(Vector2(0, -113), 14, PI, 1.6 * PI, 16, LIGHT, 2.0, true)


func _cast(tips: int, inner: float, glaze: Color) -> void:
	# 压铸花边，每棱分出迎光和背光两面。铜圈沿用风口任务里的做旧金属材质。
	var edge := PackedVector2Array()
	for i in tips * 2:
		edge.append(Vector2.UP.rotated(PI * i / tips) * (107.0 if i % 2 == 0 else inner))
	for i in range(3, 0, -1):
		var shadow := Transform2D(0, Vector2(2, 3) * i)
		draw_colored_polygon(shadow * edge, Color(0.06, 0.02, 0.0, 0.22))
	draw_colored_polygon(Transform2D(0, Vector2(1, 4)) * edge, BRONZE)
	draw_colored_polygon(edge, GOLD)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		var sheen := 0.5 + 0.37 * (b - a).normalized().dot(Vector2(0.74, -0.67))
		var color := BRONZE.lerp(LIGHT, sheen)
		draw_colored_polygon([a, b, Vector2.ZERO], color.darkened(0.28 if i % 2 else 0.0))
		draw_line(a, b, color.lightened(0.19), 1.8, true)
	draw_texture_rect(BRASS, Rect2(-94, -94, 188, 188), false)
	for i in 36:
		_stud(Vector2.UP.rotated(TAU * i / 36.0) * 84.0, 2.6)
	draw_circle(Vector2.ZERO, 79, LIGHT, true, -1, true)
	draw_circle(Vector2(0, -1), 77, INK, true, -1, true)
	# 内圈压暗，偏向左上的小片釉色更亮。
	for i in 16:
		var t := i / 15.0
		draw_circle(Vector2(-10, -14) * t, 74 - 32 * t,
			glaze.darkened(0.38).lerp(glaze.lightened(0.13), sin(t * PI / 2.0)), true, -1, true)


func _stud(p: Vector2, radius: float) -> void:
	draw_circle(p, radius, INK, true, -1, true)
	draw_circle(p + Vector2(-0.4, -0.6), radius * 0.83, GOLD, true, -1, true)
	draw_circle(p + Vector2(-0.7, -1.1), radius * 0.46, LIGHT, true, -1, true)


## 章面图案的坐标按 x, y 成对记录，金丝沿填色边缘镶嵌。
func _fill(xy: PackedFloat32Array, color: Color, rim: float = 0) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	draw_colored_polygon(points, color)
	if rim > 0:
		points.append(points[0])
		draw_polyline(points, LIGHT, rim, true)


func _windsock() -> void:
	_fill([-62,23, -28,12, 18,31, 58,26, 28,47, -10,46], GOLD)
	_fill([-57,34, -19,36, 31,16, 64,13, 22,31, -14,52], LIGHT)
	draw_line(Vector2(-33, -47), Vector2(-33, 33), GOLD, 8, true)
	draw_line(Vector2(-35, -47), Vector2(-35, 31), LIGHT, 2, true)
	_stud(Vector2(-33, -48), 6)
	_fill([-24,-40, 53,-25, 58,-7, -24,0], RED, 3)
	_fill([-8,-36, 7,-33, 8,-4, -8,-2], IVORY)
	_fill([23,-30, 37,-27, 40,-7, 25,-5], IVORY)
	draw_line(Vector2(-33, -41), Vector2(-24, -1), LIGHT, 2, true)
	draw_line(Vector2(-33, -41), Vector2(-23, -39), LIGHT, 2, true)
	draw_line(Vector2(-13, 9), Vector2(25, 6), LIGHT, 2.6, true)


func _scroll() -> void:
	_fill([-39,-44, 31,-44, 39,-35, 34,47, -36,47, -45,41, -39,27], Color("ebca83"), 3)
	_fill([-36,-43, 40,-43, 45,-38, 45,-29, 30,-29, 30,-35, -36,-36], GOLD, 2)
	_fill([-44,32, 24,32, 25,41, 34,47, -40,47, -46,41], GOLD, 2)
	draw_rect(Rect2(-28, -25, 51, 47), BRONZE, false, 2.4)
	draw_circle(Vector2(-7, -5), 13, BRONZE, false, 3, true)
	draw_line(Vector2(-24, -5), Vector2(19, -5), BRONZE, 2)
	draw_line(Vector2(-7, -21), Vector2(-7, 17), BRONZE, 2)
	draw_rect(Rect2(8, 7, 23, 23), RED)
	draw_rect(Rect2(12, 11, 15, 15), LIGHT, false, 2)
	draw_line(Vector2(19, 10), Vector2(19, 26), LIGHT, 2)


func _wheat() -> void:
	draw_line(Vector2(0, -41), Vector2(0, 58), GOLD, 5, true)
	_fill([0,-66, 8,-50, 6,-40, 0,-34, -6,-40, -8,-50], LIGHT)
	for side: int in [-1, 1]:
		_fill([0,53, 28*side,21, 53*side,-5, 45*side,20, 27*side,41], GOLD, 2)
		for i in 4:
			var y := i * 17 - 31
			draw_line(Vector2(5 * side, y + 10), Vector2(33 * side, y - 21), LIGHT, 1.5, true)
			_fill([side, y+13, 7*side,y, 26*side,y-12, 22*side,y+2, 15*side,y+10], GOLD, 2)
			_fill([side, y+13, 7*side,y, 26*side,y-12], LIGHT)
		_fill([0,41, 25*side,45, 20*side,56, 0,48], RED, 1.8)
	_stud(Vector2(0, 45), 6)


func _star() -> void:
	for i in 30:
		var a := Vector2.UP.rotated(TAU * i / 30.0)
		draw_line(a * 24, a * (66 if i % 2 else 57), GOLD, 2, true)
	for i in 10:
		var a := Vector2.UP.rotated(PI * i / 5) * (60 if i % 2 == 0 else 27)
		var b := Vector2.UP.rotated(PI * (i + 1) / 5) * (27 if i % 2 == 0 else 60)
		draw_colored_polygon([Vector2.ZERO, a, b], GOLD if i % 2 == 0 else LIGHT)
		draw_line(a, b, IVORY, 2, true)


func _echo() -> void:
	for p: Vector2 in [Vector2(-17, -30), Vector2(29, 12)]:
		var start := Vector2(-47, 43)
		var trail := PackedVector2Array()
		for i in 21:
			trail.append(start.bezier_interpolate(Vector2(-35, 9), p - Vector2(35, 9), p, i / 20.0))
		draw_polyline(trail, LIGHT, 5, true)
		draw_circle(p, 28, INK, true, -1, true)
		draw_circle(p, 26, LIGHT, true, -1, true)
		draw_circle(p, 23, RED, true, -1, true)
		draw_circle(p, 15, IVORY, true, -1, true)
		draw_circle(p, 8, RED, true, -1, true)


func _flame() -> void:
	_fill([-19,48, -37,36, -48,18, -47,-5, -36,-23, -29,2, -17,-15, -12,-39,
		-18,-61, 4,-46, 18,-21, 20,-4, 33,-20, 34,-36, 48,-8, 47,14, 34,38, 12,50], RED, 4)
	_fill([-15,47, -29,29, -26,8, -16,21, -4,6, 3,-23, 15,8, 14,19, 32,5,
		29,28, 18,44, 0,53], GOLD, 2)
	_fill([-12,42, -8,26, 2,12, 13,34, 8,47, 0,52], IVORY)


func _links() -> void:
	# 双翼下的铜环交替从另一环的上、下方穿过。
	for side: int in [-1, 1]:
		for i in 3:
			var y := -34 + 10 * i
			var x := (56 - i * 7) * side
			_fill([8*side,y+1, x,y-6, x-8*side,y+4, 14*side,y+9], GOLD, 1.8)
	var left := Vector2(-19, 12)
	var right := Vector2(19, 12)
	_link_arc(left, 0, TAU)
	_link_arc(right, 0, TAU)
	_link_arc(left, 0.2, 1.36)
	_stud(Vector2(0, -39), 8)


func _link_arc(center: Vector2, from: float, to: float) -> void:
	draw_arc(center, 30, from, to, 48, INK, 16, true)
	draw_arc(center, 30, from, to, 48, GOLD, 12, true)
	draw_arc(center + Vector2(-2, -2), 30, from, to, 48, LIGHT, 4, true)
