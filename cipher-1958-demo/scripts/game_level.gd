extends Node2D


func _ready() -> void:
	%PauseBtn.pressed.connect(_on_pause_pressed)
	%ResumeBtn.pressed.connect(_on_resume_pressed)
	%RestartBtn.pressed.connect(_on_restart_pressed)
	%QuitBtn.pressed.connect(_on_quit_pressed)
	update_hud()


func update_hud() -> void:
	%ScoreValue.text = str(GameManager.score)
	%ShotsValue.text = str(GameManager.shots)


func _on_pause_pressed() -> void:
	%PauseMenu.visible = true
	get_tree().paused = true


func _on_resume_pressed() -> void:
	%PauseMenu.visible = false
	get_tree().paused = false


func _on_restart_pressed() -> void:
	%PauseMenu.visible = false
	get_tree().paused = false
	GameManager.reset_level()
	update_hud()


func _on_quit_pressed() -> void:
	get_tree().paused = false
	GameManager.switch_scene("main_menu")
