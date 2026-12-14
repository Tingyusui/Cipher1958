extends "res://scripts/mission_stage/throw_stage.gd"

const YARD := preload("res://assets/art/qp0901/brickworks_yard.webp")
const GOALS := ["lower_crate", "high_crate", "far_crate"]
const SUPPLIES := ["near_supply", "supply"]
const GRAIN := 2
const TABLE_TOP := 550.0
const TABLE_BODY := {
	"table_top": Rect2(1218, TABLE_TOP, 527, 13),
	"table_left": Rect2(1229, 563, 17, GROUND - 563.0),
	"table_right": Rect2(1716, 563, 17, GROUND - 563.0),
}
const BREAKABLE := {
	"high_shelf": Rect2(1494, 385, 87, 10),
	"high_leg": Rect2(1501, 395, 13, 155),
	"far_shelf": Rect2(1633, 509, 84, 10),
	"far_leg": Rect2(1690, 519, 13, 31),
	"near_shelf": Rect2(628, 539, 84, 12),
	"near_left": Rect2(639, 551, 12, GROUND - 551.0),
	"near_right": Rect2(689, 551, 12, GROUND - 551.0),
	"hanger_top": Rect2(1910, 173, 275, 14),
	"hanger_left": Rect2(2079, 187, 13, GROUND - 187.0),
	"hanger_right": Rect2(2160, 187, 13, GROUND - 187.0),
	"hanger_rope": Rect2(2038, 187, 4, 81),
}
const SUPPORTED_BY := {
	"high_leg": ["high_shelf", "high_crate"],
	"high_shelf": ["high_leg", "high_crate"],
	"far_leg": ["far_shelf", "far_crate"],
	"far_shelf": ["far_leg", "far_crate"],
	"near_left": ["near_shelf", "near_supply"],
	"near_right": ["near_shelf", "near_supply"],
	"near_shelf": ["near_supply"],
	"hanger_left": ["hanger_top", "hanger_rope", "supply"],
	"hanger_right": ["hanger_top", "hanger_rope", "supply"],
	"hanger_top": ["hanger_rope", "supply"],
	"hanger_rope": ["supply"],
}
const TABLE_DROPS := ["high_shelf", "high_leg", "far_shelf", "far_leg", "high_crate", "far_crate"]
var _remaining := 3
var _falling: Dictionary[String, float] = {}
var _splinters: Array[Vector3] = []


func _configure() -> void:
	mission_title = "口粮"
	throws_left = 1
	notice = "先取近处的口粮"
	add_piece("lower_crate", Rect2(1250, 488, 65, 63), "target")
	add_piece("high_crate", Rect2(1500, 326, 68, 59), "target")
	add_piece("far_crate", Rect2(1640, 446, 68, 63), "target")
	add_piece("rack", Rect2(1780, 236, 49, 343), "steel")
	add_piece("near_supply", Rect2(640, 474, 60, 65), "ration")
	add_piece("supply", Rect2(2010, 268, 60, 65), "ration")
	for key: String in TABLE_BODY:
		add_piece(key, TABLE_BODY[key], "table_body")
	for key: String in BREAKABLE:
		add_piece(key, BREAKABLE[key], "rope" if key == "hanger_rope" else "wood")


func _status() -> String:
	return "口粮 %d 份  ·  待清 %d 处" % [throws_left, _remaining]


func empty_title() -> String:
	return "口粮用尽"


func _hit_piece(key: String) -> void:
	if key == "rack":
		notice = "弹丸打在高架上"
	elif TABLE_BODY.has(key):
		notice = "交接台主体很牢固"
	elif key in SUPPLIES:
		_falling.erase(key)
		pieces.erase(key)
		throws_left += GRAIN
		notice = "补到 %d 份口粮" % GRAIN
		Sfx.open()
	elif key in GOALS:
		_clear_crate(key, "清出一处")
	elif BREAKABLE.has(key):
		var at := piece_rect(key).get_center()
		_splinters.append(Vector3(at.x, at.y, 0.0))
		_falling.erase(key)
		pieces.erase(key)
		for supported: String in SUPPORTED_BY[key]:
			if pieces.has(supported) and not _falling.has(supported):
				_falling[supported] = 0.0
		notice = "木板已断"


func _clear_crate(key: String, message: String) -> void:
	var at := piece_rect(key).get_center()
	_splinters.append(Vector3(at.x, at.y, 0.0))
	_falling.erase(key)
	pieces.erase(key)
	_remaining -= 1
	notice = "%s，余粮 %d 份" % [message, throws_left]
	if _remaining == 0 and _falling.is_empty():
		finish(true)


func _has_pending_action() -> bool:
	return not _falling.is_empty()


func _rule_tick(delta: float) -> void:
	if _falling.is_empty() and _splinters.is_empty():
		return
	for key: String in _falling.keys():
		var bounds := piece_rect(key)
		var floor_y := TABLE_TOP if key in TABLE_DROPS else GROUND
		_falling[key] += GRAVITY * delta
		bounds.position.y = minf(bounds.position.y + _falling[key] * delta, floor_y - bounds.size.y)
		pieces[key].bounds = bounds
		if bounds.end.y >= floor_y:
			_falling.erase(key)
			if key in SUPPLIES:
				finish(false, "粮袋落地")
				return
			if key in GOALS:
				Sfx.hit(520.0)
				_clear_crate(key, "木箱坠碎")
			else:
				pieces.erase(key)
	if _remaining == 0 and _falling.is_empty():
		finish(true)
	for i in range(_splinters.size() - 1, -1, -1):
		_splinters[i].z += delta
		if _splinters[i].z >= 0.38:
			_splinters.remove_at(i)
	queue_redraw()


func _draw_distance(landscape: CanvasItem) -> void:
	StageArt.draw_distance(landscape, FIELD_SIZE, YARD)


func draw_piece(bounds: Rect2, kind: String) -> void:
	match kind:
		"table_body":
			StageArt.draw_wood(self, bounds, Color("775146"))
		"rope":
			draw_rect(bounds, Color("614333"))
		_:
			super.draw_piece(bounds, kind)


func _draw_details() -> void:
	for burst in _splinters:
		var t := burst.z
		for i in 6:
			var velocity := Vector2.from_angle(i * TAU / 6.0) * (76.0 + i * 8.0)
			var at := Vector2(burst.x, burst.y) + velocity * t + Vector2(0, 240.0 * t * t)
			draw_line(at, at + velocity.normalized() * 7.0, Color(WOOD, 1.0 - t / 0.38), 3.0, true)


func _draw_piece_details(key: String, rect: Rect2) -> void:
	if key == "rack":
		draw_line(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8), Color(PAPER, 0.5), 2.0)
		draw_line(Vector2(rect.end.x - 8, rect.position.y + 8), Vector2(rect.position.x + 8, rect.end.y - 8), Color(PAPER, 0.5), 2.0)
	elif key in SUPPLIES:
		_label("粮", rect.get_center() + Vector2(0, 9), 24)
