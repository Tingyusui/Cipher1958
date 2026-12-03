extends Node

const MUSIC = preload("./audio/eternal_east_wind_piano.ogg")
const MUSIC_GAIN := 0.5
const MUSIC_FADE_SECONDS := 0.65
const DAWN = preload("res://assets/audio/ambience/amb_classroom_dawn_1978.ogg")
const CUES := {
	&"stretch": [preload("res://assets/audio/sfx/first-class/stretch.wav"), -12.0],
	&"launch": [preload("res://assets/audio/sfx/first-class/launch.wav"), -10.0],
	&"chalk": [preload("res://assets/audio/sfx/first-class/chalk.wav"), -13.0],
	&"locked": [preload("res://assets/audio/sfx/first-class/locked.wav"), -9.0],
	&"window": [preload("res://assets/audio/sfx/first-class/window.wav"), -8.0],
	&"wind_clock": [preload("res://assets/audio/sfx/first-class/wind_clock.wav"), -10.0],
	&"tick": [preload("res://assets/audio/sfx/first-class/tick.wav"), -22.0],
	&"ruler": [preload("res://assets/audio/sfx/first-class/ruler.wav"), -8.0],
	&"ink": [preload("res://assets/audio/sfx/first-class/ink.wav"), -8.0],
	&"bell": [preload("res://assets/audio/sfx/first-class/bell_and_door.wav"), -8.0],
	&"win": [preload("res://assets/audio/stingers/first-class/stinger_win.wav"), -5.0],
	&"fail": [preload("res://assets/audio/stingers/first-class/stinger_fail.wav"), -5.0],
}

var _music := AudioStreamPlayer.new()
var _dawn := AudioStreamPlayer.new()
var _effects := AudioStreamPlayer.new()
var _playback: AudioStreamPlaybackPolyphonic
var _music_volume := 1.0
var _music_fade := 1.0
var _sfx_volume := 1.0
var _dawn_db := -13.0
var _window_open := false
var _resolved := false
var _last_tick := 0
var _last_impact_ms := -200


func _ready() -> void:
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = 6
	_music.stream = MUSIC
	_dawn.stream = DAWN
	_effects.stream = polyphonic
	for player in [_music, _dawn, _effects]:
		add_child(player)
	Save.setting_changed.connect(_read_settings)
	_read_settings()
	_music.play()
	_dawn.play()
	_effects.play()
	_playback = _effects.get_stream_playback() as AudioStreamPlaybackPolyphonic


func _exit_tree() -> void:
	_playback = null
	for player in [_effects, _dawn, _music]:
		player.stop()
		player.stream = null


func _process(delta: float) -> void:
	var target_dawn := -4.0 if _window_open else -13.0
	if _resolved:
		target_dawn -= 6.0
	_dawn_db = move_toward(_dawn_db, target_dawn, delta * 10.0)
	_dawn.volume_linear = _sfx_volume * db_to_linear(_dawn_db)
	if _resolved and _music.playing:
		_music_fade = move_toward(_music_fade, 0.0, delta / MUSIC_FADE_SECONDS)
		_music.volume_linear = _music_volume * _music_fade
		if _music_fade == 0.0:
			_music.stop()


func cue(sound: StringName, pitch := 1.0) -> void:
	var clip: Array = CUES[sound]
	_playback.play_stream(clip[0], 0.0, clip[1], pitch)


func impact() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_impact_ms < 145:
		return
	_last_impact_ms = now
	cue(&"chalk", randf_range(0.94, 1.06))


func open_window() -> void:
	_window_open = true
	cue(&"window")


func tick(clock_time: float) -> void:
	var second := floori(clock_time)
	if second > _last_tick:
		_last_tick = second
		cue(&"tick")


func finish(won: bool) -> void:
	_resolved = true
	cue(&"win" if won else &"fail")


func _read_settings(_key := "") -> void:
	var settings := Save.settings()
	_music_volume = MUSIC_GAIN * float(settings.get("music_volume", 60)) / 100.0
	_sfx_volume = float(settings.get("sfx_volume", 80)) / 100.0
	_music.volume_linear = _music_volume * _music_fade
	_dawn.volume_linear = _sfx_volume * db_to_linear(_dawn_db)
	_effects.volume_linear = _sfx_volume
