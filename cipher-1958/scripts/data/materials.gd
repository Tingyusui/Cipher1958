# 《密信·1958》Godot 原型 —— 材质表（纯数据）
#
# 与 h5-demo/js/data/materials.js 逐值一致；六种材质的密度 / 弹性 / 摩擦 / 耐久 /
# 伤害阈值 / 得分决定了「什么样的撞击能砸碎什么」。
#
# 质量 = 面积 × density（像素单位下的相对质量，便于统一调参）。
#
# 伤害公式（见 scripts/game/block.gd、projectile.gd）：
#   damage = max(0, 撞击法向速度 - threshold) × damageScale × min(2.5, 对方质量 / 自身质量)
#
# 物理交给 Godot 内建求解器：density 直接写进 PhysicsMaterial，restitution / friction
# 也直接写进 PhysicsMaterial（Godot 的 bounce / friction 与 H5 同名同义）。
class_name C1958Materials
extends RefCounted

## 质量下限，避免极小构件得到零质量导致除零。
const MIN_MASS := 0.05
## 伤害公式里的质量比上限。
const MAX_MASS_FACTOR := 2.5
## 缺省材质：未知 id 回退到木板（与 H5 一致）。
const FALLBACK_ID := "wood"

## 六种材质。键即材质 id；字典保持插入顺序，ids() 与 H5 `Object.keys` 同序。
##
## `texture` 是**美术留位**：留空表示由 scripts/art/material_art.gd 程序化绘制；
## 后期接入位图时只在这里填路径（如 "res://assets/blocks/wood.png"），绘制层会自动改用贴图。
const MATERIALS := {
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
		"texture": "",
	},
	"wood": {
		"id": "wood",
		"label": {"zh": "木板", "en": "Wood"},
		"density": 0.00060,
		"restitution": 0.16,
		"friction": 0.62,
		# 低耐久 + 低阈值：木头是「常见承重结构」，直接命中应能打断、坍塌余波也应能压断
		"hp": 400.0,
		"threshold": 100.0,
		"damageScale": 0.30,
		"score": 90,
		"destructible": true,
		"texture": "",
	},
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
		"texture": "",
	},
	"steel": {
		"id": "steel",
		"label": {"zh": "钢材", "en": "Steel"},
		# 密度对齐现实钢木比（≈13×）：钢材是「地形与机关」，钢板不该被一发掀翻
		"density": 0.00780,
		"restitution": 0.05,
		"friction": 0.55,
		"hp": INF,
		"threshold": INF,
		"damageScale": 0.0,
		"score": 0,
		"destructible": false,
		"texture": "",
	},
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
		"texture": "",
	},
	"projectile": {
		"id": "projectile",
		"label": {"zh": "校徽", "en": "Emblem"},
		# 减重（0.0075 → 0.0050）：远投命中木结构时的手感更利落；仍重于木件、远轻于钢板
		"density": 0.00500,
		"restitution": 0.34,
		"friction": 0.50,
		"hp": INF,
		"threshold": INF,
		"damageScale": 0.0,
		"score": 0,
		"destructible": false,
		"texture": "",
	},
}


## 取材质定义；未知 id 回退到 FALLBACK_ID。
static func get_material(material_id: String) -> Dictionary:
	return MATERIALS.get(material_id, MATERIALS[FALLBACK_ID])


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
		return PI * float(shape.get("r", 0.0)) ** 2
	return float(shape.get("w", 0.0)) * float(shape.get("h", 0.0))


## 由材质与几何尺寸计算质量。
static func mass_of(material_id: String, shape: Dictionary) -> float:
	return maxf(MIN_MASS, area_of(shape) * float(get_material(material_id)["density"]))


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


## 该材质若接入了位图，返回其路径；否则返回空串（表示走程序化绘制）。
static func texture_of(material_id: String) -> String:
	return str(get_material(material_id).get("texture", ""))
