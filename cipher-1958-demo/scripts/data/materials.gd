# 《密信·1958》Godot 原型 —— 材质表
#
# 由 h5-demo/js/data/materials.js 迁移而来，六种材质的密度、弹性、摩擦、
# 耐久、伤害阈值与得分逐值一致。
#
# 质量 = 面积 × density（像素单位下的相对质量，便于统一调参）。
#
# 伤害公式（见 C1958Simulation.apply_impact）：
#   damage = max(0, 撞击法向速度 - threshold) × damageScale × min(2.5, 对方质量 / 自身质量)
class_name C1958Materials
extends RefCounted

## 不可摧毁材质用的耐久值（H5 用 Infinity 表示）。
const INDESTRUCTIBLE_HP := INF

## 质量下限，避免极小构件得到零质量导致除零。
const MIN_MASS := 0.05

## 伤害公式里的质量比上限。
const MAX_MASS_FACTOR := 2.5

## 六种材质。键即材质 id；字典保持插入顺序，ids() 与 H5 `Object.keys` 同序。
const MATERIALS := {
	# 玻璃：脆、轻、一碰就碎
	"glass": {
		"id": "glass",
		"label": {"zh": "玻璃", "en": "Glass"},
		"density": 0.00040,
		"restitution": 0.10,
		"friction": 0.35,
		"hp": 260.0,
		"threshold": 90.0,
		"damageScale": 0.50,
		"score": 60,
		"destructible": true,
	},
	# 木板：中等强度，常见承重结构
	"wood": {
		"id": "wood",
		"label": {"zh": "木板", "en": "Wood"},
		"density": 0.00060,
		"restitution": 0.16,
		"friction": 0.62,
		"hp": 620.0,
		"threshold": 120.0,
		"damageScale": 0.24,
		"score": 90,
		"destructible": true,
	},
	# 石头：沉重坚硬，难以直接击碎
	"stone": {
		"id": "stone",
		"label": {"zh": "石头", "en": "Stone"},
		"density": 0.00110,
		"restitution": 0.06,
		"friction": 0.78,
		"hp": 1500.0,
		"threshold": 240.0,
		"damageScale": 0.16,
		"score": 140,
		"destructible": true,
	},
	# 钢材：不可摧毁，用作地形与机关
	"steel": {
		"id": "steel",
		"label": {"zh": "钢材", "en": "Steel"},
		"density": 0.00160,
		"restitution": 0.05,
		"friction": 0.55,
		"hp": INDESTRUCTIBLE_HP,
		"threshold": INDESTRUCTIBLE_HP,
		"damageScale": 0.0,
		"score": 0,
		"destructible": false,
	},
	# 目标物：特殊颜色的圆形 / 方形靶标
	"target": {
		"id": "target",
		"label": {"zh": "目标物", "en": "Target"},
		"density": 0.00050,
		"restitution": 0.26,
		"friction": 0.52,
		"hp": 340.0,
		"threshold": 80.0,
		"damageScale": 0.38,
		"score": 500,
		"destructible": true,
	},
	# 投掷物：科大校徽
	"projectile": {
		"id": "projectile",
		"label": {"zh": "校徽", "en": "Emblem"},
		"density": 0.00750,
		"restitution": 0.34,
		"friction": 0.50,
		"hp": INDESTRUCTIBLE_HP,
		"threshold": INDESTRUCTIBLE_HP,
		"damageScale": 0.0,
		"score": 0,
		"destructible": false,
	},
}

## 缺省材质：未知 id 回退到木板（与 H5 一致）。
const FALLBACK_ID := "wood"


## 取材质定义；未知 id 回退到 FALLBACK_ID。
static func get_material(material_id: String) -> Dictionary:
	if MATERIALS.has(material_id):
		return MATERIALS[material_id]
	return MATERIALS[FALLBACK_ID]


static func has_material(material_id: String) -> bool:
	return MATERIALS.has(material_id)


## 全部材质 id，顺序与 H5 `Materials.ids` 一致。
static func ids() -> Array[String]:
	var out: Array[String] = []
	for key: String in MATERIALS.keys():
		out.append(key)
	return out


## 计算形状面积。shape 为 {shape, r} 或 {shape, w, h}。
static func area_of(shape: Dictionary) -> float:
	if str(shape.get("shape", "box")) == "circle":
		var radius := float(shape.get("r", 0.0))
		return PI * radius * radius
	return float(shape.get("w", 0.0)) * float(shape.get("h", 0.0))


## 由材质与几何尺寸计算质量。
static func mass_of(material_id: String, shape: Dictionary) -> float:
	var material := get_material(material_id)
	return maxf(MIN_MASS, area_of(shape) * float(material["density"]))


## 该材质是否可被摧毁。
static func is_destructible(material_id: String) -> bool:
	return bool(get_material(material_id)["destructible"])


## 摧毁该材质的构件能得多少分。
static func score_of(material_id: String) -> int:
	return int(get_material(material_id)["score"])


## 计算一次碰撞对受击方造成的伤害。
##
## attacker_mass  撞击方质量
## defender_mass  受击方质量
## defender_material_id  受击方材质
## impact_speed  碰撞法向相对速度（像素 / 秒）
static func damage_of(
	attacker_mass: float,
	defender_mass: float,
	defender_material_id: String,
	impact_speed: float
) -> float:
	if not MATERIALS.has(defender_material_id):
		return 0.0
	var material: Dictionary = MATERIALS[defender_material_id]
	if not bool(material["destructible"]):
		return 0.0
	var over := impact_speed - float(material["threshold"])
	if over <= 0.0:
		return 0.0
	var mass_factor := minf(MAX_MASS_FACTOR, attacker_mass / maxf(MIN_MASS, defender_mass))
	return over * float(material["damageScale"]) * mass_factor
