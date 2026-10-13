extends Control


func _ready() -> void:
	%EnvelopeBtn.pressed.connect(_on_envelope_pressed)
	%BriefcaseBtn.pressed.connect(_on_briefcase_pressed)
	%SettingsBtn.pressed.connect(_on_settings_pressed)
	%QuitBtn.pressed.connect(_on_quit_pressed)


func _on_envelope_pressed() -> void:
	GameManager.switch_scene("level_select")


func _on_briefcase_pressed() -> void:
	GameManager.switch_scene("story_archive")


func _on_settings_pressed() -> void:
	GameManager.switch_scene("settings")


func _on_quit_pressed() -> void:
	get_tree().quit()
