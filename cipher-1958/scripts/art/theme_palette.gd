# 《密信·1958》Godot 原型 —— 主题配色表（纯数据）
#
# 与 h5-demo/js/engine/renderer.js 的 THEMES 一一对应：
# 五个主题（戈壁 / 校园 / 实验室 / 核试验场 / 破晓）各有天空渐变、光源、三层剪影与地面。
#
# **美术留位**：scripts/art/backdrop.gd 在绘制前会先问 `bitmap` 字段——
# 非空则整张背景改用位图（`assets/backgrounds/<theme>.png`），程序化绘制自动让位。
# 因此后期换美术资源只改这张表，不动绘制代码。
class_name C1958Theme
extends RefCounted

## 纸与墨（UI_DESIGN_BOARD.md 色彩规范）
const PAPER := Color("f5e6d3")
const INK := Color("3e2723")
const LEATHER := Color("8b4513")
const HOVER := Color("d4a574")
const SHADOW := Color("5d4037")

const THEMES := {
	"gobi": {
		"sky": ["f4dfae", "eec97f", "e0ae62"],
		"sun": "ffecbe", "sun_alpha": 0.95, "sun_pos": Vector2(1010, 190), "sun_radius": 46.0,
		"ridge": ["c9a06a", "b58753", "9d7043"],
		"ground": ["c79a5f", "a97c44"],
		"haze": "f4dfae", "haze_alpha": 0.55,
		"feature": "tents",
		"bitmap": "",
	},
	"campus": {
		"sky": ["cfe0ea", "a9c4d6", "8fadc2"],
		"sun": "fffff0", "sun_alpha": 0.7, "sun_pos": Vector2(200, 120), "sun_radius": 46.0,
		"ridge": ["7d94a5", "6b8294", "556b7c"],
		"ground": ["b9b09a", "968c76"],
		"haze": "cfe0ea", "haze_alpha": 0.5,
		"feature": "campus",
		"bitmap": "",
	},
	"lab": {
		"sky": ["4a4f57", "3b4048", "2c3037"],
		"sun": "ffe6aa", "sun_alpha": 0.28, "sun_pos": Vector2(640, 60), "sun_radius": 46.0,
		"ridge": ["3a4048", "31363d", "272b31"],
		"ground": ["5c5f63", "42454a"],
		"haze": "788291", "haze_alpha": 0.25,
		"feature": "lab",
		"bitmap": "",
	},
	"nuclear": {
		"sky": ["e7c79a", "c98f63", "8f5b45"],
		"sun": "ffd696", "sun_alpha": 0.9, "sun_pos": Vector2(1010, 190), "sun_radius": 46.0,
		"ridge": ["8a6552", "6f4e40", "543a30"],
		"ground": ["b08355", "8c6640"],
		"haze": "e7c79a", "haze_alpha": 0.45,
		"feature": "mushroom",
		"bitmap": "",
	},
	"sunrise": {
		"sky": ["f6d08a", "e8a05f", "b9633f"],
		"sun": "fff4d6", "sun_alpha": 0.98, "sun_pos": Vector2(320, 300), "sun_radius": 46.0,
		"ridge": ["8f5a45", "734437", "552f28"],
		"ground": ["c08a55", "8f6039"],
		"haze": "f6d08a", "haze_alpha": 0.42,
		"feature": "tents",
		"bitmap": "",
	},
}

const DEFAULT_THEME := "gobi"


static func of(theme_name: String) -> Dictionary:
	return THEMES.get(theme_name, THEMES[DEFAULT_THEME])


## 该主题是否接了背景位图（美术留位的开关）。
static func bitmap_of(theme_name: String) -> String:
	return str(of(theme_name).get("bitmap", ""))


static func sky_colors(theme_name: String) -> Array:
	var colors: Array = []
	for hex in of(theme_name)["sky"]:
		colors.append(Color(hex))
	return colors


static func ridge_color(theme_name: String, index: int) -> Color:
	var ridge: Array = of(theme_name)["ridge"]
	return Color(ridge[clampi(index, 0, ridge.size() - 1)])


static func ground_colors(theme_name: String) -> Array:
	var colors: Array = []
	for hex in of(theme_name)["ground"]:
		colors.append(Color(hex))
	return colors
