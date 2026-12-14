extends Button

@export var blast := false
var spent := false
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

func set_state(used: bool, armed: bool, locked: bool) -> void:
	spent = used
	selected = armed
	disabled = used or locked
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	tooltip_text = "爆破 · 击中后震碎范围内的木件和靶牌" if blast else "燃烧 · 火沿相接的木件和靶牌蔓延，钢梁隔火"
	if used:
		tooltip_text += "（已用）"
	queue_redraw()

static func flame(canvas: CanvasItem, center: Vector2, scale_by: Vector2, tint: Color = Color("ff5720")) -> void:
	canvas.draw_set_transform(center,0,scale_by)
	var outline := PackedVector2Array([Vector2(-17,10),Vector2(-17,3),Vector2(-10,-12),
		Vector2(-9,-2),Vector2(-4,-8),Vector2(-1,-24),Vector2(7,-16),Vector2(11,-3),
		Vector2(15,-9),Vector2(19,5),Vector2(16,14),Vector2(10,19),Vector2(0,22),Vector2(-11,18)])
	canvas.draw_colored_polygon(outline,tint)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-11,12),Vector2(-9,1),Vector2(-6,6),
		Vector2(2,-10),Vector2(5,0),Vector2(11,6),Vector2(10,14),Vector2(3,21),Vector2(-5,19)]),Color("ffc139"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-4,16),Vector2(2,4),Vector2(6,15),Vector2(1,21)]),CREAM)
	canvas.draw_set_transform(Vector2.ZERO)

func _star(center: Vector2, r: float, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in 18:
		points.append(center + Vector2.UP.rotated(TAU*i/18.0 - 0.22) * r * (1.0 if i%2==0 else 0.46))
	draw_colored_polygon(points,fill)

func _draw() -> void:
	var hot := selected or (is_hovered() and not disabled)
	var c := Vector2(size.x/2, 42)
	var gold := Color("ffcc66") if hot else Color("deac65")
	var rim := Color("a63820") if selected else INK
	var base := Color("213949") if blast else Color("5a2422")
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
	if blast:
		_star(c,28,Color("ff7343"))
		_star(c,20,Color("ffd75d"))
		_star(c,12,Color("fffade"))
		draw_arc(c+Vector2(3,-2),23,4.9,6.1,20,CREAM,1.8,true)
		draw_arc(c-Vector2(3,-2),23,1.7,2.95,20,CREAM,1.8,true)
	else:
		flame(self,c+Vector2(0,1),Vector2.ONE)
		for spark in [Vector2(-15,-16),Vector2(9,-20),Vector2(-22,0)]:
			draw_circle(c+spark,1.8,gold,true,-1,true)
	if spent:
		draw_circle(c,39,Color("867762cd"),true,-1,true)
		draw_line(c+Vector2(-25,25),c+Vector2(25,-25),CREAM,3,true)
	var key := c + Vector2(-31,-26)
	draw_circle(key,11,rim,true,-1,true)
	draw_string(C1958Fonts.body(),key+Vector2(-10,6),"2" if blast else "1",HORIZONTAL_ALIGNMENT_CENTER,20,17,CREAM)
	if selected:
		draw_circle(c+Vector2(29,24),12,Color("b4311e"),true,-1,true)
		draw_polyline(PackedVector2Array([c+Vector2(23,24),c+Vector2(28,29),c+Vector2(36,19)]),CREAM,3,true)
	draw_string(C1958Fonts.body(),Vector2(0,104),"爆破" if blast else "燃烧",
		HORIZONTAL_ALIGNMENT_CENTER,size.x,22,Color("826954") if spent else rim)
