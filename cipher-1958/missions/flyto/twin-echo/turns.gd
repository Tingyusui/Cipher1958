extends Node2D

# 发射后依次划去五个印记，按前后场分别计数。
const GOLD := Color("f5c87c")
const PAPER := Color("fff1cf")
var launched := 0
var busy := false

func update_turn(count: int, flying: bool) -> void:
	launched = count
	busy = flying
	queue_redraw()

func _draw() -> void:
	draw_string(C1958Fonts.body(), Vector2(-18, 6), "发射顺序", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	for i in range(1,6):
		var p := Vector2(95+(i-1)*52, 0)
		var active := i == launched + (0 if busy else 1)
		var tint := Color(GOLD,0.44) if i <= launched and not active else GOLD
		if i > 1:
			draw_line(p-Vector2(34,0),p-Vector2(18,0),Color(tint,0.45),1.3,true)
		if active:
			draw_circle(p,15,Color("be4526"),true,-1,true)
		draw_arc(p,15,0,TAU,48,tint,2 if active else 1,true)
		draw_string(C1958Fonts.body(), p+Vector2(-12,6),str(i),HORIZONTAL_ALIGNMENT_CENTER,24,18,PAPER if active else tint)
		if i <= launched and not active:
			draw_line(p+Vector2(-11,9),p+Vector2(11,-9),tint,1.6,true)
