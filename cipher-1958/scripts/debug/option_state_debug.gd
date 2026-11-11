# 排查：OptionButton 在 hover / pressed / focus 状态下贴图样式盒的渲染
extends Node


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(100, 100)
	layer.add_child(box)

	var states := ["normal", "hover", "pressed", "focus"]
	for state in states:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		box.add_child(row)
		var label := Label.new()
		label.text = state
		label.custom_minimum_size = Vector2(100, 0)
		row.add_child(label)
		var option := OptionButton.new()
		option.name = state
		option.custom_minimum_size = Vector2(240, 44)
		option.add_item("适中")
		option.selected = 0
		row.add_child(option)

	var normal: OptionButton = box.get_child(0).get_child(1)
	var hover: OptionButton = box.get_child(1).get_child(1)
	var pressed: OptionButton = box.get_child(2).get_child(1)
	var focus: OptionButton = box.get_child(3).get_child(1)
	normal.add_theme_stylebox_override("normal", normal.get_theme_stylebox("normal", "OptionButton"))
	hover.add_theme_stylebox_override("normal", hover.get_theme_stylebox("hover", "OptionButton"))
	pressed.add_theme_stylebox_override("normal", pressed.get_theme_stylebox("pressed", "OptionButton"))
	focus.add_theme_stylebox_override("normal", focus.get_theme_stylebox("focus", "OptionButton"))

	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("user://screen_shots/debug_option_states.png")
	print("OPTION_DEBUG_DONE")
	get_tree().quit()
