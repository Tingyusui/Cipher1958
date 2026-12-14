## 场景拥有自己的配乐和环境声；书桌的配乐由 Sfx 在书桌界面间续播。
extends Node

var music: AudioStream
var ambience: AudioStream

var _music := AudioStreamPlayer.new()
var _ambience := AudioStreamPlayer.new()
var _mix := 1.0


func _ready() -> void:
	add_child(_music)
	add_child(_ambience)
	_music.stream = music
	_ambience.stream = ambience
	Save.setting_changed.connect(_read_settings)
	Save.progress_changed.connect(_read_settings)
	_read_settings()
	if _ambience.stream != null:
		_ambience.play()


func start_music() -> void:
	if _music.stream != null and not _music.playing:
		_music.play()


func stop_music() -> void:
	_music.stop()


func settle() -> void:
	var fade := create_tween()
	fade.tween_method(_set_mix, 1.0, 0.0, 0.65)
	fade.tween_callback(stop_music)


func _set_mix(value: float) -> void:
	_mix = value
	_read_settings()


func _read_settings(_key := "") -> void:
	var settings := Save.settings()
	_music.volume_linear = 0.55 * _mix * float(settings["music_volume"]) / 100.0
	_ambience.volume_linear = lerpf(0.32, 1.0, _mix) * float(settings["sfx_volume"]) / 100.0


func _exit_tree() -> void:
	for player in [_music, _ambience]:
		player.stop()
		player.stream = null
