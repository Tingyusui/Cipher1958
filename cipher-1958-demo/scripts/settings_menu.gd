extends Control


func _ready() -> void:
	%BackBtn.pressed.connect(_on_back_pressed)
	%MusicSlider.value = GameManager.settings["music_volume"]
	%MusicValue.text = str(int(%MusicSlider.value)) + "%"
	%MusicSlider.value_changed.connect(_on_music_changed)
	%SfxSlider.value = GameManager.settings["sfx_volume"]
	%SfxValue.text = str(int(%SfxSlider.value)) + "%"
	%SfxSlider.value_changed.connect(_on_sfx_changed)
	%QualityOption.select(GameManager.settings["graphics_quality"])
	%QualityOption.item_selected.connect(_on_quality_selected)
	%LanguageOption.select(GameManager.settings["language"])
	%LanguageOption.item_selected.connect(_on_language_selected)


func _on_back_pressed() -> void:
	GameManager.save_settings()
	GameManager.switch_scene("main_menu")


func _on_music_changed(value: float) -> void:
	GameManager.settings["music_volume"] = int(value)
	%MusicValue.text = str(int(value)) + "%"


func _on_sfx_changed(value: float) -> void:
	GameManager.settings["sfx_volume"] = int(value)
	%SfxValue.text = str(int(value)) + "%"


func _on_quality_selected(index: int) -> void:
	GameManager.settings["graphics_quality"] = index


func _on_language_selected(index: int) -> void:
	GameManager.settings["language"] = index
