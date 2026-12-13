extends Button

@export var frost := false
var remaining := 0
var selected := false
const CREAM := Color("fff0be")
const INK := Color("422923")

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	for style in ["normal", "pressed", "hover", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func set_state(count: int, armed: bool, locked: bool) -> void:
	remaining = count
	selected = armed
	disabled = remaining == 0 or locked
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	tooltip_text = "冻结 · 击中飞靶，使全部飞靶停住十秒并扣一格" if frost else "电击 · 击中飞靶，全体恶魔扣一格、圆靶清空"
	if remaining == 0:
		tooltip_text += "（已用）"
	queue_redraw()

static func bolt(canvas: CanvasItem, at: Vector2, factor: float) -> void:
	canvas.draw_set_transform(at,0,Vector2.ONE*factor)
	var path := PackedVector2Array([Vector2(0,-24),Vector2(16,-24),Vector2(4,-4),
		Vector2(17,-4),Vector2(-10,25),Vector2(-4,5),Vector2(-17,5)])
	canvas.draw_colored_polygon(path,Color("ffb222"))
	canvas.draw_polyline(path,Color("fff29c"),2,true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(3,-21),Vector2(10,-21),
		Vector2(-2,0),Vector2(9,0),Vector2(-6,16),Vector2(0,2),Vector2(-10,2)]),CREAM)
	canvas.draw_set_transform(Vector2.ZERO)

static func crystal(canvas: CanvasItem, c: Vector2, r: float) -> void:
	for i in 6:
		var d := Vector2.UP.rotated(i*TAU/6)
		canvas.draw_line(c,c+d*r,Color("6bdbff"),r*0.16,true)
		for side in [-1,1]:
			var v := d.rotated(side*0.79)
			canvas.draw_line(c+d*r*0.52,c+d*r*0.52+v*r*0.38,Color("b0f7ff"),r*0.12,true)
		canvas.draw_circle(c+d*r,0.085*r,Color("e6ffff"),true,-1,true)
	canvas.draw_arc(c,r*0.32,0,TAU,6,Color("ffffff"),r*0.085,true)
	canvas.draw_circle(c,r*0.15,Color("ffffff"),true,-1,true)

func _draw() -> void:
	var hot := selected or (is_hovered() and not disabled)
	var c := Vector2(size.x/2, 42)
	var gold := Color("ffcc66") if hot else Color("deac65")
	var rim := Color("a63820") if selected else INK
	var base := Color("213949") if frost else Color("5a2422")
	draw_circle(c + Vector2(1,4),39,Color("64381f44"),true,-1,true)
	if hot:
		draw_circle(c,44,Color("ffbb3777"),true,-1,true)
	draw_circle(c,40,rim,true,-1,true)
	draw_circle(c,36.5,gold,true,-1,true)
	draw_circle(c,34,base.lightened(0.11 if hot else 0.0),true,-1,true)
	draw_arc(c,30,0,TAU,64,Color(gold,0.44),1.2,true)
	for i in 8:
		var p := Vector2.UP.rotated(i*PI/4)
		draw_line(c+p*31,c+p*35,gold,1.7,true)
	if frost:
		crystal(self,c,24)
	else:
		bolt(self,c,0.96)
		for side in [-1,1]:
			draw_line(c+Vector2(15,6)*side,c+Vector2(22,9)*side,gold,2.5,true)
			draw_line(c+Vector2(13,11)*side,c+Vector2(17,16)*side,gold,1.8,true)
	var spent := remaining == 0
	if spent:
		draw_circle(c,39,Color("867762cd"),true,-1,true)
		draw_line(c+Vector2(-25,25),c+Vector2(25,-25),CREAM,3,true)
	var key := c + Vector2(-31,-26)
	draw_circle(key,11,rim,true,-1,true)
	draw_string(C1958Fonts.body(),key+Vector2(-10,6),"2" if frost else "1",HORIZONTAL_ALIGNMENT_CENTER,20,17,CREAM)
	if selected:
		draw_circle(c+Vector2(29,24),12,Color("b4311e"),true,-1,true)
		draw_polyline(PackedVector2Array([c+Vector2(23,24),c+Vector2(28,29),c+Vector2(36,19)]),CREAM,3,true)
	var charges := 1 if frost else 2
	for i in charges:
		var p := c + Vector2((i-(charges-1)*0.5)*12,34)
		draw_circle(p,5.4,INK,true,-1,true)
		draw_circle(p,3.7,Color("ffef9b") if i < remaining else Color("897064"),true,-1,true)
	draw_string(C1958Fonts.body(),Vector2(0,104),"冻结" if frost else "电击",
		HORIZONTAL_ALIGNMENT_CENTER,size.x,22,Color("826954") if spent else rim)
