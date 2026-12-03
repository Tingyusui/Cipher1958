## 共享拟音与书桌配乐。任务内的环境声跟随音效音量。
extends Node

const Soundscape = preload("res://scripts/core/soundscape.gd")
const DESK_MUSIC = "res://assets/audio/bgm/bgm_desk.ogg"
const SOUNDS := {
	"click": ["res://assets/audio/sfx/sfx_click.ogg", -17.0],
	"hover": ["res://assets/audio/sfx/sfx_hover.ogg", -28.0],
	"paper": ["res://assets/audio/sfx/sfx_paper.ogg", -14.0],
	"open": ["res://assets/audio/sfx/sfx_envelope.ogg", -12.0],
	"letter": ["res://assets/audio/stingers/stinger_letter.ogg", -12.0],
	"stretch": ["res://assets/audio/sfx/sfx_stretch.ogg", -15.0],
	"launch": ["res://assets/audio/sfx/sfx_launch.ogg", -10.0],
	"impact_wood": ["res://assets/audio/sfx/sfx_impact_wood.ogg", -13.0],
	"impact_stone": ["res://assets/audio/sfx/sfx_impact_stone.ogg", -13.0],
	"impact_glass": ["res://assets/audio/sfx/sfx_impact_glass.ogg", -13.0],
	"impact_steel": ["res://assets/audio/sfx/sfx_impact_steel.ogg", -14.0],
	"break_wood": ["res://assets/audio/sfx/sfx_break_wood.ogg", -10.0],
	"break_glass": ["res://assets/audio/sfx/sfx_break_glass.ogg", -11.0],
	"break_stone": ["res://assets/audio/sfx/sfx_break_stone.ogg", -10.0],
	"target": ["res://assets/audio/sfx/sfx_target.ogg", -10.0],
	"bell": ["res://assets/audio/sfx/sfx_bell.ogg", -12.0],
	"cooling_tick": ["res://assets/audio/sfx/sfx_cooling_tick.ogg", -16.0],
	"win": ["res://assets/audio/stingers/stinger_win.ogg", -6.0],
	"lose": ["res://assets/audio/stingers/stinger_fail.ogg", -6.0],
}
const UI_SOUNDS := ["click", "hover", "paper", "open"]
const IMPACT_SOUNDS := {"glass": "impact_glass", "stone": "impact_stone", "steel": "impact_steel"}
const BREAK_SOUNDS := {"glass": "break_glass", "stone": "break_stone", "steel": "impact_steel", "target": "target"}
const SCENE_PREFIX := "res://scenes/menu/"
const REPEAT_DELAY_MS := 85

var _desk := Soundscape.new()
var _ui := AudioStreamPlayer.new()
var _world := AudioStreamPlayer.new()
var _last_played := {}
var _clips := {}
var _rng := RandomNumberGenerator.new()
var _stopping := false


func _ready() -> void:
	_desk.music = load(DESK_MUSIC)
	for key: String in SOUNDS:
		_clips[key] = load(SOUNDS[key][0])
	add_child(_desk)
	for player in [_ui, _world]:
		var polyphonic := AudioStreamPolyphonic.new()
		polyphonic.polyphony = 8
		player.stream = polyphonic
		add_child(player)
	Save.setting_changed.connect(_read_settings)
	Save.progress_changed.connect(_read_settings)
	_read_settings()
	get_tree().scene_changed.connect(_sync_scene)
	_sync_scene.call_deferred()


func _exit_tree() -> void:
	for player in [_ui, _world]:
		player.stop()
		player.stream = null


func stop_all() -> void:
	_stopping = true
	_desk.stop_music()
	_ui.stop()
	_world.stop()


func attach_soundscape(level: Node, music: AudioStream, ambience: AudioStream = null) -> Soundscape:
	var soundscape := Soundscape.new()
	soundscape.name = "Soundscape"
	soundscape.music = music
	soundscape.ambience = ambience
	level.add_child(soundscape)
	soundscape.start_music()
	return soundscape


func _sync_scene() -> void:
	_world.stop()
	_last_played.clear()
	if _stopping:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path.begins_with(SCENE_PREFIX):
		_desk.start_music()
	else:
		_desk.stop_music()


func _read_settings(_key := "") -> void:
	set_volume(int(Save.settings()["sfx_volume"]))


func set_volume(percent: int) -> void:
	var gain := clampf(percent / 100.0, 0.0, 1.0)
	_ui.volume_linear = gain
	_world.volume_linear = gain


func play(sound: String, intensity: float = 1.0) -> void:
	var key := "impact_wood" if sound == "impact" else sound
	if _stopping or not SOUNDS.has(key) or intensity <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(key, -REPEAT_DELAY_MS)) < REPEAT_DELAY_MS:
		return
	var player := _ui if key in UI_SOUNDS else _world
	if not player.playing:
		player.play()
	var playback := player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	_last_played[key] = now
	var cue: Array = SOUNDS[key]
	var gain: float = cue[1] + linear_to_db(clampf(intensity, 0.01, 1.0))
	var pitch := 1.0 if key in ["win", "lose", "letter"] else _rng.randf_range(0.95, 1.05)
	playback.play_stream(_clips[key], 0.0, gain, pitch)


func click() -> void:
	play("click")


func open() -> void:
	play("open")


func paper() -> void:
	play("paper")


func hit(speed: float, material := "wood") -> void:
	if speed >= 90.0:
		play(str(IMPACT_SOUNDS.get(material, "impact_wood")), clampf(speed / 900.0, 0.22, 1.0))


func destroyed(material: String) -> void:
	play(str(BREAK_SOUNDS.get(material, "break_wood")))
