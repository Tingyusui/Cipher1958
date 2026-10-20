# 《密信·1958》Godot 原型 —— 字体（美术留位）
#
# `Fonts` 是**所有绘制与控件字体的唯一出口**，分两档（G-4）：
#   1）书法体：郭沫若书法字体（assets/fonts/郭沫若书法字体-subset.ttf，
#      裁剪子集：H5 与 Godot 两端会渲染的字都在里面，含原字体缺的 16 个
#      demo 用字的拼合补字；子集进版本库，新机器开箱即有书法体）
#      —— 标题、道具标签、旁白、密信标题；
#   2）正文体：先在系统里找仿宋 / 楷体（G-4 允许「手写体或仿宋」），
#      一个都找不到时退回书法体（书法体读长句偏累，但比缺字好）。
#
# 为什么用 SystemFont 而不是导入字体资源：CJK 字体各有 6 MB 上下，
# 导入会在 .godot/ 里再存一份；而正文本来就该跟随系统（macOS 有仿宋 / 楷体，
# Windows 有仿宋 / 宋体）。SystemFont 在找不到时会回退，不会崩，也不会缺字。
#
# 子集由 h5-demo 的 npm run font:all 生成（compose 补字 → subset 裁剪），
# 本地若还放了完整版 comp/fixed/raw，会作为后置兜底；子集漏字先跑
# npm run font:audit 定位，再重建子集，不要手改二进制。
#
# 后期换字体：只改下面的候选表；控件层由 scripts/core/theme_setup.gd 统一注入，
# 绘制层直接调 Fonts.calligraphy() / Fonts.body()。
class_name C1958Fonts
extends RefCounted

## 书法体候选（按顺序取第一个存在的；subset 进库，其余为本地完整版兜底）
const CALLIGRAPHY_CANDIDATES := [
	"res://assets/fonts/郭沫若书法字体-subset.ttf",
	"res://assets/fonts/郭沫若书法字体-comp.ttf",
	"res://assets/fonts/郭沫若书法字体-fixed.ttf",
	"res://assets/fonts/郭沫若书法字体.ttf",
	"res://assets/fonts/calligraphy.ttf",
]

## 正文体候选（系统字体名，按顺序取第一个装了的）
const BODY_SYSTEM_FONTS := [
	"STFangsong", "FangSong", "FangSong_GB2312", "仿宋",
	"STKaiti", "Kaiti SC", "KaiTi", "楷体",
	"Songti SC", "SimSun", "宋体",
	"PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Noto Sans CJK SC",
]

static var _calligraphy: Font = null
static var _body: Font = null
static var _resolved := false


static func _resolve() -> void:
	if _resolved:
		return
	_resolved = true
	_calligraphy = _load_calligraphy()
	_body = _load_body()


static func _load_calligraphy() -> Font:
	for path in CALLIGRAPHY_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var loaded := ResourceLoader.load(path)
		if loaded is Font:
			return loaded
	push_warning("未找到书法字体，标题退回默认字体（G-4 未达标）")
	return null


static func _load_body() -> Font:
	var system := SystemFont.new()
	system.font_names = PackedStringArray(BODY_SYSTEM_FONTS)
	system.allow_system_fallback = true
	system.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	if system.get_face_count() > 0:
		return system
	return calligraphy()


## 书法体（标题 / 标签 / 旁白）。
static func calligraphy() -> Font:
	_resolve()
	return _calligraphy if _calligraphy != null else ThemeDB.fallback_font


## 正文体（正文 / 按钮 / 数值）。
static func body() -> Font:
	_resolve()
	return _body if _body != null else ThemeDB.fallback_font


## 按语义取字体。
static func of(is_title: bool) -> Font:
	return calligraphy() if is_title else body()


## 书法体是否真的加载成功（自检与看板据此断言 G-4）。
static func has_calligraphy() -> bool:
	_resolve()
	return _calligraphy != null


## 非空字体的可用字形宽度，用于自检字体是否真的覆盖汉字。
static func glyph_width(font: Font, codepoint: int, size: int) -> float:
	if font == null:
		return 0.0
	return font.get_char_size(codepoint, size).x
