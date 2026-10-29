# 《密信·1958》Godot 原型 —— 设置界面
#
# README §4.2：以**长信纸**的形式呈现，可滚动；控件风格与主题统一。
# 措辞按 T-1 包装：不出现「系统 / 设置项 / 进度条」这类工程词。
#
# 音量改变立即生效（Sfx 直接读存档里的数值），其余选项写档即可。
extends Node2D

@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var quality_option: OptionButton = %QualityOption
@onready var language_option: OptionButton = %LanguageOption
@onready var stats_label: Label = %StatsLabel
@onready var confirm_panel: Control = %ConfirmPanel

var _settings: Dictionary = {}


func _ready() -> void:
	get_tree().paused = false
	_style_controls()
	_settings = Save.settings()
	# 选项内容写在这里而不是场景里：文案属于「包装后的措辞」，集中一处便于复核（T-1）
	quality_option.clear()
	for label in ["素净", "适中", "精细"]:
		quality_option.add_item(label)
	language_option.clear()
	for label in ["中文", "English"]:
		language_option.add_item(label)
	music_slider.value = float(_settings.get("music_volume", 60))
	sfx_slider.value = float(_settings.get("sfx_volume", 80))
	quality_option.selected = int(_settings.get("quality", 1))
	language_option.selected = int(_settings.get("language", 0))
	_refresh_labels()

	music_slider.value_changed.connect(func(value: float) -> void:
		Save.set_setting("music_volume", int(value))
		_refresh_labels())
	sfx_slider.value_changed.connect(func(value: float) -> void:
		Save.set_setting("sfx_volume", int(value))
		Sfx.set_volume(int(value))
		_refresh_labels()
		Sfx.click())
	quality_option.item_selected.connect(func(index: int) -> void:
		Save.set_setting("quality", index)
		Sfx.click())
	language_option.item_selected.connect(func(index: int) -> void:
		Save.set_setting("language", index)
		Sfx.click())
	%ResetButton.pressed.connect(func() -> void:
		Sfx.click()
		confirm_panel.visible = true)
	%ConfirmNo.pressed.connect(func() -> void:
		confirm_panel.visible = false)
	%ConfirmYes.pressed.connect(_reset_progress)
	%BackButton.pressed.connect(func() -> void:
		Sfx.click()
		Game.goto(Game.return_to))
	confirm_panel.visible = false


func _refresh_labels() -> void:
	music_value.text = "%d%%" % int(music_slider.value)
	sfx_value.text = "%d%%" % int(sfx_slider.value)
	var stats: Dictionary = Save.data.get("stats", {"shots": 0, "destroyed": 0})
	stats_label.text = "已投掷 %d 次 · 已摧毁 %d 处设施" % [
		int(stats.get("shots", 0)), int(stats.get("destroyed", 0))
	]


func _reset_progress() -> void:
	confirm_panel.visible = false
	Save.reset()
	_settings = Save.settings()
	Sfx.set_volume(int(_settings.get("sfx_volume", 80)))
	_refresh_labels()
	%Toast.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(%Toast, "modulate:a", 0.0, 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if confirm_panel.visible:
		confirm_panel.visible = false
	else:
		Sfx.click()
		Game.goto(Game.return_to)


## 同一枚墨迹滑块替代铜钱 / 玉石，避免与五十年代书信主题脱节。
func _style_controls() -> void:
	var ink := Image.create(14, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 14:
			var edge := 1 + (y * 7 % 3)
			if x >= edge and x < 14 - edge and y > 1 and y < 20:
				ink.set_pixel(x, y, Color(0.24, 0.15, 0.10, 0.82 + float((x + y) % 3) * 0.06))
	var dab := ImageTexture.create_from_image(ink)
	for slider in [music_slider, sfx_slider]:
		slider.add_theme_icon_override("grabber", dab)
		slider.add_theme_icon_override("grabber_highlight", dab)
		slider.add_theme_icon_override("grabber_disabled", dab)
	var arrow := Image.create(11, 7, false, Image.FORMAT_RGBA8)
	for x in 11:
		var y := 5 - absi(x - 5)
		arrow.set_pixel(x, y, Color("59402c"))
		arrow.set_pixel(x, y + 1, Color("59402c"))
	var arrow_texture := ImageTexture.create_from_image(arrow)
	for option in [quality_option, language_option]:
		option.add_theme_icon_override("arrow", arrow_texture)
	for button in [%BackButton, %ResetButton, %ConfirmYes, %ConfirmNo]:
		button.add_theme_font_override("font", C1958Fonts.calligraphy())
	var bar := ($Ui/Paper/Scroll as ScrollContainer).get_v_scroll_bar()
	bar.custom_minimum_size.x = 5
	bar.modulate = Color(0.45, 0.28, 0.18, 0.55)
