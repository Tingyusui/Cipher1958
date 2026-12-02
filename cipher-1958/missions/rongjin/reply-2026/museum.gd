# 《密信·1958》2026 回信 —— 校史馆临时展的数据与状态
extends Node2D

const SIZE := Vector2(1280, 720)
const BOARD_RECT := Rect2(292, 116, 688, 300)
const BOARD_INNER := Rect2(300, 124, 672, 286)
const PIN_POINTS: Array[Vector2] = [
	Vector2(356, 238),
	Vector2(462, 238),
	Vector2(568, 238),
	Vector2(674, 238),
	Vector2(780, 238),
	Vector2(886, 238),
]
const FINAL_PIN := Vector2(944, 238)
const PIN_YEARS: Array[int] = [1958, 1978, 1989, 2016, 2020, 2025]
const SLOT_SIZE := Vector2(96, 132)
const TABLE_RECTS: Array[Rect2] = [
	Rect2(224, 548, 116, 146),
	Rect2(364, 548, 116, 146),
	Rect2(504, 548, 116, 146),
	Rect2(644, 548, 116, 146),
	Rect2(784, 548, 116, 146),
]
const TABLE_ORDER: Array[String] = [
	"micius",
	"cooling",
	"first_class",
	"empty_classroom",
	"first_light",
]
const CASE_RECT := Rect2(1004, 292, 216, 316)
const CASE_LETTER := Rect2(1048, 372, 128, 96)
const LETTER_PICK := Rect2(1036, 352, 152, 136)
const LETTER_RECT := Rect2(340, 132, 600, 468)
const SEAL_CENTER := Vector2(640, 556)
const SEAL_PICK := 44.0
const BELL_CENTER := Vector2(936, 566)
const BELL_PICK := 48.0
const DRAG_PICK := 62.0
const PIN_DROP := 78.0
const SEGMENT_IDS: Array[String] = [
	"first_class",
	"first_light",
	"micius",
	"empty_classroom",
	"cooling",
]

const CARDS := [
	{
		"id": "first_class",
		"year": 1978,
		"title": "第一课",
		"sub": "少年班",
		"icon": "chalk",
		"color": "b08a58",
		"line": "一九七八年三月八日，二十一个孩子走进教室，第一课开始了。",
	},
	{
		"id": "first_light",
		"year": 1989,
		"title": "第一束光",
		"sub": "同步辐射",
		"icon": "light",
		"color": "4f8f96",
		"line": "一九八九年四月二十六日凌晨，合肥的光第一次亮起来。",
	},
	{
		"id": "micius",
		"year": 2016,
		"title": "墨子号",
		"sub": "量子卫星",
		"icon": "satellite",
		"color": "5f8f6a",
		"line": "二〇一六年八月十六日，墨子号从酒泉升空，星地链路把密钥送下来。",
	},
	{
		"id": "empty_classroom",
		"year": 2020,
		"title": "空教室",
		"sub": "线上开学",
		"icon": "laptop",
		"color": "567fa8",
		"line": "二〇二〇年二月十七日，空教室里的一根网线，把课送到各地。",
	},
	{
		"id": "cooling",
		"year": 2025,
		"title": "降温",
		"sub": "祖冲之三号",
		"icon": "chip",
		"color": "b08a3e",
		"line": "二〇二五年三月三日，十毫开尔文，祖冲之三号的数据上了封面。",
	},
]

var placed: Dictionary = {}


func reset() -> void:
	placed.clear()


func card_by_id(id: String) -> Dictionary:
	for card in CARDS:
		var data: Dictionary = card
		if str(data["id"]) == id:
			return data
	return {}


func year_for(id: String) -> int:
	return int(card_by_id(id).get("year", 0))


func line_for(id: String) -> String:
	return str(card_by_id(id).get("line", ""))


func card_at_table(point: Vector2) -> String:
	for i in TABLE_RECTS.size():
		var rect: Rect2 = TABLE_RECTS[i]
		if not rect.has_point(point):
			continue
		var id := TABLE_ORDER[i]
		if not placed.has(id):
			return id
	return ""


func place(id: String) -> bool:
	if id.is_empty() or placed.has(id):
		return false
	placed[id] = true
	return true


func all_placed() -> bool:
	return placed.size() == CARDS.size()


func placed_count() -> int:
	return placed.size()


func pin_index_for_year(year: int) -> int:
	return PIN_YEARS.find(year)


func card_rect_for(id: String) -> Rect2:
	var year := year_for(id)
	var index := pin_index_for_year(year)
	if index < 0:
		return Rect2()
	var pin: Vector2 = PIN_POINTS[index]
	return Rect2(pin.x - SLOT_SIZE.x * 0.5, pin.y, SLOT_SIZE.x, SLOT_SIZE.y)


func table_rect_for(id: String) -> Rect2:
	var index := TABLE_ORDER.find(id)
	if index < 0:
		return Rect2()
	var rect: Rect2 = TABLE_RECTS[index]
	return rect


func segment_lit(index: int) -> bool:
	if index >= SEGMENT_IDS.size():
		return all_placed()
	return placed.has(SEGMENT_IDS[index])
