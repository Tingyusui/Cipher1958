# 《密信·1958》Godot 原型 —— 关卡粒子（碎屑 / 尘土 / 飘分）
#
# 纯视觉、不参与物理与胜负判定，对应 h5-demo/js/engine/particles.js 里
# debris / dust / scoreText 三种。用一个节点画完，避免为几百个碎片建几百个节点。
extends Node2D

const MaterialArt := preload("material_art.gd")

const MAX_ITEMS := 420
const DEBRIS_COLORS := {
	"glass": ["d8eef4", "b7d9e4", "eef8fb"],
	"wood": ["8b5a2b", "6b4423", "a8763f"],
	"stone": ["8d8579", "6f6960", "a49b8d"],
	"steel": ["8d99a6", "6e7b8b"],
	"target": ["c0392b", "d9a441", "f2e2c4"],
	"ink": ["3e2723", "5d4037"],
}

var _items: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261013
	set_process(true)


# ============================================================ 生成

## 构件被摧毁时的碎屑。
func debris(material: String, position: Vector2, rng: RandomNumberGenerator = null) -> void:
	var source := rng if rng != null else _rng
	var palette: Array = DEBRIS_COLORS.get(material, DEBRIS_COLORS["wood"])
	var count := 18 if material == "glass" else 12
	for i in count:
		var angle := source.randf() * TAU
		var speed := source.randf_range(60.0, 380.0)
		_push({
			"type": "debris",
			"position": position + Vector2(source.randf_range(-10, 10), source.randf_range(-10, 10)),
			"velocity": Vector2(cos(angle), sin(angle)) * speed - Vector2(0, 90),
			"rotation": source.randf() * PI,
			"spin": source.randf_range(-10.0, 10.0),
			"size": source.randf_range(3.0, 9.0),
			"color": Color(palette[source.randi() % palette.size()]),
			"life": 0.0,
			"max_life": source.randf_range(0.8, 1.7),
		})


## 撞击 / 发射扬尘。
func dust(position: Vector2, strength: float) -> void:
	var count := int(clampf(8.0 * strength * 2.0, 2.0, 16.0))
	for i in count:
		var angle := _rng.randf() * TAU
		_push({
			"type": "dust",
			"position": position + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6)),
			"velocity": Vector2(cos(angle), sin(angle) * 0.6) * _rng.randf_range(30.0, 120.0) * maxf(strength, 0.3),
			"radius": _rng.randf_range(6.0, 18.0) * maxf(strength, 0.4),
			"life": 0.0,
			"max_life": _rng.randf_range(0.4, 0.9),
		})


## 飘分（+90 / +500）。
func score_text(position: Vector2, value: int, material: String) -> void:
	if value <= 0:
		return
	_texts.append({
		"position": position - Vector2(0, 10),
		"text": "+%d" % value,
		"color": Color("8d2f26") if material == "target" else Color("5d4037"),
		"life": 0.0,
		"max_life": 1.1,
	})


func _push(item: Dictionary) -> void:
	# 上限之外优先丢弃最老的「尘土」，碎屑与飘分尽量留住
	if _items.size() >= MAX_ITEMS:
		var dropped := false
		for i in _items.size():
			if _items[i]["type"] == "dust":
				_items.remove_at(i)
				dropped = true
				break
		if not dropped:
			_items.remove_at(0)
	_items.append(item)


# ============================================================ 推进与绘制

func _process(delta: float) -> void:
	if _items.is_empty() and _texts.is_empty():
		return
	var alive: Array[Dictionary] = []
	for item in _items:
		item["life"] = float(item["life"]) + delta
		if float(item["life"]) >= float(item["max_life"]):
			continue
		var velocity: Vector2 = item["velocity"]
		if item["type"] == "debris":
			velocity.y += 1200.0 * delta
			velocity *= 1.0 - 0.6 * delta
			item["rotation"] = float(item["rotation"]) + float(item["spin"]) * delta
		else:
			velocity *= 1.0 - 2.2 * delta
		item["velocity"] = velocity
		item["position"] = (item["position"] as Vector2) + velocity * delta
		alive.append(item)
	_items = alive

	var texts: Array[Dictionary] = []
	for entry in _texts:
		entry["life"] = float(entry["life"]) + delta
		if float(entry["life"]) < float(entry["max_life"]):
			texts.append(entry)
	_texts = texts
	queue_redraw()


func _draw() -> void:
	for item in _items:
		var alpha := 1.0 - float(item["life"]) / float(item["max_life"])
		var position: Vector2 = item["position"]
		if item["type"] == "debris":
			var size := float(item["size"])
			draw_set_transform(position, float(item["rotation"]), Vector2.ONE)
			draw_rect(Rect2(-size / 2.0, -size * 0.35, size, size * 0.7), Color(item["color"], alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(position, float(item["radius"]), Color(0.85, 0.76, 0.62, alpha * 0.35))

	var font := ThemeDB.get_project_theme().get_font("font", "Calligraphy")
	for entry in _texts:
		var alpha := 1.0 - float(entry["life"]) / float(entry["max_life"])
		var position: Vector2 = entry["position"] - Vector2(0, 26.0 * float(entry["life"]))
		var text := str(entry["text"])
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		MaterialArt.draw_text(
			self, font, text, position - Vector2(size.x / 2.0, 0), 26,
			Color(entry["color"], alpha), Color(0.97, 0.93, 0.86, alpha * 0.8), 4
		)
