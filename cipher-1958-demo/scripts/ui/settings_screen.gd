## 正式版设置只提供实际生效的音效音量和读信记录清理。
extends Node2D

@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var confirm_panel: Control = %ConfirmPanel



func _ready() -> void:
	get_tree().paused = false
	_style_controls()
	sfx_slider.value = float(Save.settings().get("sfx_volume", 80))
	_refresh_labels()

	sfx_slider.value_changed.connect(func(value: float) -> void:
		Save.set_setting("sfx_volume", int(value))
		Sfx.set_volume(int(value))
		_refresh_labels()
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
	sfx_value.text = "%d%%" % int(sfx_slider.value)


func _reset_progress() -> void:
	confirm_panel.visible = false
	Save.reset()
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
	sfx_slider.add_theme_icon_override("grabber", dab)
	sfx_slider.add_theme_icon_override("grabber_highlight", dab)
	sfx_slider.add_theme_icon_override("grabber_disabled", dab)
	for button in [%BackButton, %ResetButton, %ConfirmYes, %ConfirmNo]:
		button.add_theme_font_override("font", C1958Fonts.calligraphy())
	var bar := ($Ui/Paper/Scroll as ScrollContainer).get_v_scroll_bar()
	bar.custom_minimum_size.x = 5
	bar.modulate = Color(0.45, 0.28, 0.18, 0.55)
