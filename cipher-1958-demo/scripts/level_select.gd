extends Control


func _ready() -> void:
	%BackBtn.pressed.connect(_on_back_pressed)
	%StartBtn.pressed.connect(_on_start_pressed)
	%PrevBtn.pressed.connect(_on_prev_pressed)
	%NextBtn.pressed.connect(_on_next_pressed)
	refresh()


func refresh() -> void:
	var level := GameManager.get_level(GameManager.current_level)
	%TitleLabel.text = level["title"]
	%StoryLabel.text = level["story"]
	%MechanicLabel.text = level["mechanic"]
	%PageLabel.text = "%d / %d" % [GameManager.current_level, GameManager.LEVELS.size()]
	%PrevBtn.disabled = GameManager.current_level <= 1
	%NextBtn.disabled = GameManager.current_level >= GameManager.LEVELS.size()


func _on_back_pressed() -> void:
	GameManager.switch_scene("main_menu")


func _on_start_pressed() -> void:
	GameManager.start_level(GameManager.current_level)


func _on_prev_pressed() -> void:
	GameManager.current_level = maxi(1, GameManager.current_level - 1)
	refresh()


func _on_next_pressed() -> void:
	GameManager.current_level = mini(GameManager.LEVELS.size(), GameManager.current_level + 1)
	refresh()
