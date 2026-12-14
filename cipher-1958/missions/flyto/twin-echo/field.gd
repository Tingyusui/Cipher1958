extends Node2D

const DARK := Color("482b26")
const GOLD := Color("e5ad63")
const SEAL := Color("a73722")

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
	draw_rect(Rect2(0,645,1280,75),DARK)
	draw_line(Vector2(0,650),Vector2(1280,650),GOLD,1)
	draw_line(Vector2(0,714),Vector2(1280,714),Color(GOLD,0.46),1)
	draw_line(Vector2(21,669),Vector2(21,695),GOLD,3)
	_title_seal()

func _title_seal() -> void:
	# 双弦印章与前、后场标记。
	draw_set_transform(Vector2(54,48), -0.06)
	draw_rect(Rect2(-21,-25,42,50), SEAL)
	draw_rect(Rect2(-18,-22,36,44), Color("ffda91"), false, 1)
	var amber := Color("ffc057")
	var paper := Color("fff0c7")
	for side in [-1, 1]:
		var tip := Vector2(12*side,-13)
		draw_line(Vector2(0,5), tip, amber, 4.2, true)
		draw_circle(tip, 2.8, paper, true, -1, true)
		draw_line(tip, Vector2(0,-6), paper, 1.5, true)
	draw_line(Vector2(0,3), Vector2(0,16), amber, 4.5, true)
	draw_circle(Vector2(0,-9), 4, paper, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(34,78), Vector2(276,78), Color(SEAL,0.56), 1.4, true)
	draw_rect(Rect2(290,31,66,33), Color(SEAL,0.78), false, 1.4, true)
