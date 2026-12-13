extends Button

const Rocket := preload("rocket.gd")

@export var split_icon := false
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
	tooltip_text = "分裂 · 发射两枚上下分开的弹丸（2）" if split_icon else "放大 · 发射一枚更大的弹丸（1）"
	if used:
		tooltip_text += "（已用）"
	queue_redraw()

func _enlarge(c: Vector2) -> void:
	# 四支金箭向外张开，围在大弹丸四周。
	for i in 4:
		var d := Vector2.RIGHT.rotated(PI/4 + i*PI/2)
		var n := d.orthogonal()
		var tip := c + d * 27
		var base := c + d * 18
		draw_line(c + d * 14, tip, Color("ff9d39"), 4, true)
		draw_colored_polygon(PackedVector2Array([tip, base + n*7, base - n*7]), Color("ffcc58"))
		draw_polyline(PackedVector2Array([base + n*7, tip, base - n*7]), CREAM, 1.8, true)
	Rocket.draw_model(self, c, -0.15, 13.6, Rocket.LARGE)

func _split(c: Vector2) -> void:
	# 从同一条金色轨迹分出两枚小弹。
	for side in [-1,1]:
		var trail := PackedVector2Array([
			c + Vector2(-24,0), c + Vector2(-15,0),
			c + Vector2(-9,side*7), c + Vector2(5,side*12)
		])
		draw_polyline(trail, Color("ea8429"), 5, true)
		draw_polyline(trail, CREAM, 2.2, true)
		Rocket.draw_model(self, c + Vector2(9, side*12), side*0.33, 9.5, Color("42bccc"))
	draw_circle(c+Vector2(-15,0),3.0,Color("ffdb64"),true,-1,true)

func _draw() -> void:
	var hot := selected or (is_hovered() and not disabled)
	var c := Vector2(size.x/2, 42)
	var gold := Color("ffcc66") if hot else Color("deac65")
	var rim := Color("a63820") if selected else INK
	var base := Color("213949") if split_icon else Color("5a2422")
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
	if split_icon:
		_split(c)
	else:
		_enlarge(c)
	if spent:
		draw_circle(c,39,Color("867762cd"),true,-1,true)
		draw_line(c+Vector2(-25,25),c+Vector2(25,-25),CREAM,3,true)
	var key := c + Vector2(-31,-26)
	draw_circle(key,11,rim,true,-1,true)
	draw_string(C1958Fonts.body(),key+Vector2(-10,6),"2" if split_icon else "1",HORIZONTAL_ALIGNMENT_CENTER,20,17,CREAM)
	if selected:
		draw_circle(c+Vector2(29,24),12,Color("b4311e"),true,-1,true)
		draw_polyline(PackedVector2Array([c+Vector2(23,24),c+Vector2(28,29),c+Vector2(36,19)]),CREAM,3,true)
	draw_string(C1958Fonts.body(),Vector2(0,104),"分裂" if split_icon else "放大",
		HORIZONTAL_ALIGNMENT_CENTER,size.x,22,Color("826954") if spent else rim)
