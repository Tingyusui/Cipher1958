# 《密信·1958》Godot 原型 —— 刚体
#
# 由 h5-demo/js/engine/physics.js 的 `Body` 迁移而来，算法与语义保持一致。
# 纯逻辑：不继承 Node、不引用 autoload，可被 tools/godot-check.sh 单独静态检查。
#
# 坐标与速度刻意用 64 位 float 标量（x / y / vx / vy），**不用 Vector2**：
# Godot 的 Vector2 分量是 32 位浮点，而 H5 全程是 64 位 double，
# 用 Vector2 会让同一发弹道的速度在第 5 位有效数字上出现 ~1e-4 的偏差，
# 与「两工程行为一致」的目标冲突。
class_name C1958Body
extends RefCounted

enum Shape { CIRCLE, BOX }

const SHAPE_NAMES := {
	Shape.CIRCLE: "circle",
	Shape.BOX: "box",
}

## 全局自增序号，用于生成缺省 id（对应 H5 的 `Body._seq`）。
static var _seq: int = 0

var id: String
var shape: Shape
var x: float
var y: float
var vx: float
var vy: float

# 圆形
var r: float
# 矩形（中心点定位；hw / hh 为半宽半高）
var w: float
var h: float
var hw: float
var hh: float

var mass: float
var is_static: bool
var inv_mass: float
var restitution: float
var friction: float
var material: String
## 承载游戏规则所需的附加数据（如 {h p, maxHp}），引擎本身不解释它。
var data: Dictionary
var removed: bool

## 本步内参与的接触数（由 World 每步重置）
var contacts: int = 0
## 本步内受到的最大法向撞击速度
var impact_speed: float = 0.0


func _init(options: Dictionary = {}) -> void:
	_seq += 1
	id = str(options.get("id", "b%d" % _seq))
	shape = _parse_shape(options.get("shape", "box"))

	x = float(options.get("x", 0.0))
	y = float(options.get("y", 0.0))
	vx = float(options.get("vx", 0.0))
	vy = float(options.get("vy", 0.0))

	r = float(options.get("r", 0.0))
	w = float(options.get("w", 0.0))
	h = float(options.get("h", 0.0))
	hw = w / 2.0
	hh = h / 2.0

	mass = float(options.get("mass", 1.0))
	is_static = bool(options.get("isStatic", false))
	inv_mass = 0.0 if is_static else 1.0 / mass
	restitution = float(options.get("restitution", 0.15))
	friction = float(options.get("friction", 0.5))
	material = str(options.get("material", "wood"))

	var raw_data: Variant = options.get("data", null)
	data = raw_data if raw_data is Dictionary else {}

	removed = bool(options.get("removed", false))


static func _parse_shape(value: Variant) -> Shape:
	if value is Shape:
		return value
	match str(value):
		"circle":
			return Shape.CIRCLE
		_:
			return Shape.BOX


# ============================================================ 几何

func min_x() -> float:
	return x - r if shape == Shape.CIRCLE else x - hw


func max_x() -> float:
	return x + r if shape == Shape.CIRCLE else x + hw


func min_y() -> float:
	return y - r if shape == Shape.CIRCLE else y - hh


func max_y() -> float:
	return y + r if shape == Shape.CIRCLE else y + hh


func speed() -> float:
	return sqrt(vx * vx + vy * vy)


# ============================================================ 操作

func apply_impulse(ix: float, iy: float) -> void:
	if is_static:
		return
	vx += ix * inv_mass
	vy += iy * inv_mass


## 是否包含某点（可附加半径）。
func contains_point(px: float, py: float, pad: float = 0.0) -> bool:
	if shape == Shape.CIRCLE:
		var dx := px - x
		var dy := py - y
		var rr := r + pad
		return dx * dx + dy * dy <= rr * rr
	return (
		px >= x - hw - pad
		and px <= x + hw + pad
		and py >= y - hh - pad
		and py <= y + hh + pad
	)


## 位置（64 位 float，与 H5 的 double 同精度）。
func position() -> Vector2:
	return Vector2(x, y)


## 速度（64 位 float，与 H5 的 double 同精度）。
func velocity() -> Vector2:
	return Vector2(vx, vy)


## 形状名（用于事件载荷与判定，取值 "circle" / "box"）。
func shape_name() -> String:
	return SHAPE_NAMES[shape]


## HP 是否视为不可摧毁（H5 用 Infinity 表示）。
func is_indestructible() -> bool:
	var hp: Variant = data.get("hp", null)
	return hp == null or not is_finite(float(hp))


## 当前 HP（不可摧毁时为 INF）。
func hp() -> float:
	var hp_value: Variant = data.get("hp", null)
	if hp_value == null:
		return INF
	return float(hp_value)


func set_hp(value: float) -> void:
	data["hp"] = value


## 是否为投射物（由 Simulation 标记）。
func is_projectile() -> bool:
	return bool(data.get("projectile", false))
