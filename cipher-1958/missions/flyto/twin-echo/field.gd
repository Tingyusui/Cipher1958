extends Node2D

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720), Color("ecdfc1"))
	draw_circle(Vector2(1015,202), 46, Color("d89974"), true, -1, true)
	var far := PackedVector2Array([Vector2(0,405),Vector2(150,337),Vector2(275,368),Vector2(460,287),Vector2(535,312),Vector2(712,246),Vector2(829,304),Vector2(950,272),Vector2(1108,335),Vector2(1280,283),Vector2(1280,625),Vector2(0,625)])
	draw_colored_polygon(far, Color("d9c7a7"))
	var near := PackedVector2Array([Vector2(0,427),Vector2(173,449),Vector2(370,397),Vector2(467,410),Vector2(650,369),Vector2(809,422),Vector2(970,379),Vector2(1125,403),Vector2(1280,365),Vector2(1280,625),Vector2(0,625)])
	draw_colored_polygon(near, Color("cbb394"))
	var grain := RandomNumberGenerator.new()
	grain.seed = 1958
	for i in 180:
		var p := Vector2(grain.randf_range(0,1280),grain.randf_range(458,621))
		draw_line(p,p+Vector2(grain.randf_range(2,15),-1),Color(0.41,0.29,0.18,0.15),1)
	draw_rect(Rect2(0,620,1280,100),Color("ab8761"))
	draw_line(Vector2(0,620),Vector2(1280,620),Color("725642"),3)
	for i in 65:
		var x := 20.0*i
		draw_line(Vector2(x,622),Vector2(x,634 if i % 5 == 0 else 628), Color("725642"),1)
	draw_rect(Rect2(0,646,1280,74),Color("eaddbf"))
	draw_line(Vector2(20,651),Vector2(1260,651),Color("976e4c"),1)
