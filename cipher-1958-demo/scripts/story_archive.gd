extends Control


func _ready() -> void:
	%BackBtn.pressed.connect(_on_back_pressed)
	var folders := [
		%Folder1, %Folder2, %Folder3, %Folder4,
	]
	for i in folders.size():
		var folder: Button = folders[i]
		var level := i + 1
		var data := GameManager.get_level(level)
		var unlocked: bool = level <= GameManager.max_unlocked_level
		folder.text = data["title"] + ("\n（已通关）" if unlocked else "\n（未解锁）")
		folder.disabled = not unlocked
		folder.pressed.connect(_on_folder_pressed.bind(level))


func _on_back_pressed() -> void:
	GameManager.switch_scene("main_menu")


func _on_folder_pressed(level: int) -> void:
	GameManager.current_level = level
	GameManager.switch_scene("level_select")
