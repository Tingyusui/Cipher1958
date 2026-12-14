## 两封支线信平放在钢笔旁。信封正面写来处，邮票颜色与包内绶带相应。
extends BaseButton

const PAPER := preload("res://assets/art/scrap_button.png")
const PAPER_SIZE := Vector2(216, 124)
const LETTERS := {
	"qp0901": {
		"title": "戈壁来信", "ink": Color("923526"),
		"center": Vector2(808, 594), "angle": -0.092,
		"body": "同志：\n\n　　听说屋顶的天线立住了。咱们这儿的风也厉害，昨晚有人抱着仪器，在风口站了半宿。\n\n　　站里缺个肯出门的人。钢笔旁边那封「戈壁来信」，拆开就知道第一趟往哪儿去了。",
		"signature": "风口值班员",
	},
	"flyto": {
		"title": "同窗来信", "ink": Color("284b56"),
		"center": Vector2(1044, 616), "angle": 0.086,
		"body": "老同学：\n\n　　收拾南迁的箱子，翻出了一九五八年冬天的两张草图。还记得活动室里那几排木架吗？那回一声弦响，落了两面靶。\n\n　　我照图又搭了一遍，等你来试。钢笔旁的「同窗来信」里，夹着头一场的布置图。",
		"signature": "你的同窗　小陆",
	},
}

var _route := ""
var _next_title := ""
var _hover_tween: Tween


func setup(route: String, head: int) -> void:
	_route = route
	name = route
	size = PAPER_SIZE
	pivot_offset = size * 0.5
	position = LETTERS[route].center - pivot_offset
	rotation = LETTERS[route].angle
	if head > 0:
		_next_title = Game.letter(head).title.zh
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	focus_entered.connect(_hover.bind(true))
	focus_exited.connect(_hover.bind(false))


func lock(locked: bool) -> void:
	disabled = locked
	if locked and _hover_tween:
		_hover_tween.kill()


func _hover(active: bool) -> void:
	if disabled:
		return
	if active:
		Sfx.play("hover")
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_hover_tween.tween_property(self, "scale", Vector2.ONE * (1.055 if active else 1.0), 0.16)
	_hover_tween.tween_property(self, "self_modulate", Color(1.16, 1.12, 1.02) if active else Color.WHITE, 0.16)


func _draw() -> void:
	var info: Dictionary = LETTERS[_route]
	var ink: Color = info.ink
	var face := Rect2(Vector2.ZERO, size)
	for i in 5:
		draw_texture_rect(PAPER, Rect2(Vector2(3, 6) + Vector2.ONE * i, size), false, Color(0.04, 0.02, 0.01, 0.32))
	draw_texture_rect(PAPER, face, false, Color("edc88c") if not _next_title.is_empty() else Color("bda681"))
	# 邮票、销印和封边印线
	for i in 2:
		var y := 14 + 96 * i
		draw_line(Vector2(16, y), Vector2(199, y), Color(ink, 0.68), 1.2, true)
	for i in 5:
		draw_rect(Rect2(22 + 13 * i, 23, 10, 11), Color(ink, 0.66), false, 1.1)
	draw_rect(Rect2(162, 20, 32, 36), ink)
	draw_rect(Rect2(165, 23, 26, 30), Color("efd59f"), false, 1)
	draw_string(C1958Fonts.calligraphy(), Vector2(165, 46), "风" if _route == "qp0901" else "友",
		HORIZONTAL_ALIGNMENT_CENTER, 26, 21, Color("f6dda4"))
	for radius in [15, 18]:
		draw_arc(Vector2(155, 34), radius, 0, TAU, 40, Color("3d211681"), 1.2, true)
	for y in [31, 35, 39]:
		draw_line(Vector2(112, y), Vector2(169, y - 3), Color("42291980"), 1.0, true)
	draw_string(C1958Fonts.calligraphy(), Vector2(23, 69), info.title, HORIZONTAL_ALIGNMENT_LEFT,
		150, 31, Color("3c2114"))
	draw_line(Vector2(23, 78), Vector2(192, 78), Color(ink, 0.6), 1.0, true)
	draw_string(C1958Fonts.body(), Vector2(20, 100), "已送达" if _next_title.is_empty() else _next_title,
		HORIZONTAL_ALIGNMENT_RIGHT, 171, 18, ink)
