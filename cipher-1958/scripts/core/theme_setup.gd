# 《密信·1958》Godot 原型 —— 主题字体注入（autoload 名：ThemeSetup）
#
# ui/theme.tres 只描述颜色与样式盒；字体在这里按「书法体 / 正文体」两档注入：
#   · `ThemeDB.fallback_font` = 正文体 —— 所有没显式指定字体的控件都用它兜底；
#   · 项目主题（ui/theme.tres）里登记两个类型变体 "Title" / "Calligraphy"，
#     控件写 `theme_type_variation = &"Calligraphy"` 即可拿到书法体。
#
# 为什么要这一层：CJK 字体各有 6 MB 上下，写进 .tres 就得跟着资源一起导入；
# 放在代码里注入，换字体只改 scripts/core/fonts.gd 的候选表。
extends Node


func _ready() -> void:
	apply()


func apply() -> void:
	var calligraphy := C1958Fonts.calligraphy()
	var body := C1958Fonts.body()

	# 兜底字体：影响「没有 theme / 没指定字体」的控件
	ThemeDB.fallback_font = body

	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	theme.default_font = body
	# 类型变体必须先登记基类型，控件上的 theme_type_variation 才会真正命中；
	# 只 set_font 而不 set_type_variation 时，Godot 4.7 会静默回退到 Label 正文字体。
	theme.set_type_variation("Title", "Label")
	theme.set_type_variation("Calligraphy", "Label")
	theme.set_font("font", "Title", calligraphy)
	theme.set_font("font", "Calligraphy", calligraphy)
	# 两档字号也一起登记，免得散落在各个场景文件里
	theme.set_font_size("font_size", "Title", 62)
	theme.set_font_size("font_size", "Calligraphy", 26)
