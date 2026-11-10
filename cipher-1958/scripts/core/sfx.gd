# 《密信·1958》Godot 原型 —— 音效（autoload 名：Sfx）
#
# 与 H5 一样**不引入任何音频文件**：所有声音都用 AudioStreamWAV 现场合成。
# 这里刻意保持短小：五种基础波形（点击 / 纸声 / 拉弓 / 撞击 / 碎裂）+ 音量配置，
# 后期接真实音源时，把 `_synth()` 换成 `load(路径)` 即可，调用方不用改。
#
# 音量跟随存档设置（Save.settings().sfx_volume），静音时直接不发声。
extends Node

const MIX_RATE := 22050
const VOICES := 6

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}
var _volume := 1.0


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)
	if Save != null:
		set_volume(int(Save.settings().get("sfx_volume", 80)))
		Save.progress_changed.connect(func() -> void: set_volume(int(Save.settings().get("sfx_volume", 80))))


func set_volume(percent: int) -> void:
	_volume = clampf(percent / 100.0, 0.0, 1.0)
	for player in _players:
		player.volume_db = linear_to_db(maxf(_volume, 0.0001))


# ============================================================ 播放

## 播放一个音效。`name` 取值见下面 _spec()；`intensity` 只影响撞击类音量。
func play(sound: String, intensity: float = 1.0) -> void:
	if _volume <= 0.001:
		return
	var stream := _stream(sound)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.stream = stream
	player.volume_db = linear_to_db(clampf(_volume * clampf(intensity, 0.15, 1.0), 0.0001, 1.0))
	player.play()


func _stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	var spec := _spec(sound)
	if spec.is_empty():
		return null
	var stream := _synth(spec)
	_cache[sound] = stream
	return stream


## 每种音效的合成配方：{freq, end_freq, seconds, decay, noise, gain}
static func _spec(sound: String) -> Dictionary:
	match sound:
		"click":
			return {"freq": 900.0, "end_freq": 620.0, "seconds": 0.05, "decay": 6.0, "noise": 0.05}
		"open":
			return {"freq": 520.0, "end_freq": 880.0, "seconds": 0.16, "decay": 3.0, "noise": 0.10}
		"paper":
			return {"freq": 2400.0, "end_freq": 1400.0, "seconds": 0.22, "decay": 5.0, "noise": 0.55}
		"stretch":
			return {"freq": 180.0, "end_freq": 320.0, "seconds": 0.12, "decay": 3.5, "noise": 0.12}
		"launch":
			return {"freq": 420.0, "end_freq": 140.0, "seconds": 0.18, "decay": 4.0, "noise": 0.20}
		"impact":
			return {"freq": 160.0, "end_freq": 70.0, "seconds": 0.11, "decay": 7.0, "noise": 0.35}
		"break_glass":
			return {"freq": 3000.0, "end_freq": 5200.0, "seconds": 0.26, "decay": 6.0, "noise": 0.80}
		"break_wood":
			return {"freq": 260.0, "end_freq": 90.0, "seconds": 0.20, "decay": 6.0, "noise": 0.45}
		"break_stone":
			return {"freq": 120.0, "end_freq": 55.0, "seconds": 0.32, "decay": 4.0, "noise": 0.55}
		"target":
			return {"freq": 780.0, "end_freq": 1180.0, "seconds": 0.36, "decay": 3.0, "noise": 0.06}
		"win":
			return {"freq": 520.0, "end_freq": 1560.0, "seconds": 0.55, "decay": 2.2, "noise": 0.02}
		"lose":
			return {"freq": 300.0, "end_freq": 110.0, "seconds": 0.55, "decay": 2.2, "noise": 0.05}
	return {}


## 合成一段 16 位单声道 PCM。正弦带频率滑音 + 指数衰减，可按比例混入噪声。
static func _synth(spec: Dictionary) -> AudioStreamWAV:
	var total := int(MIX_RATE * float(spec["seconds"]))
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19581016
	var freq := float(spec["freq"])
	var end_freq := float(spec["end_freq"])
	var decay := float(spec["decay"])
	var noise := float(spec.get("noise", 0.0))
	var phase := 0.0
	for i in total:
		var t := float(i) / MIX_RATE
		var progress := float(i) / maxf(1.0, float(total - 1))
		var current := lerpf(freq, end_freq, progress)
		phase += TAU * current / MIX_RATE
		var envelope := exp(-decay * t)
		var sample := sin(phase) * envelope * 0.8
		if noise > 0.0:
			sample = lerpf(sample, rng.randf_range(-1.0, 1.0) * envelope, noise)
		var value := int(clampf(sample, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream


# ============================================================ 语义化快捷方法

func click() -> void:
	play("click")


func open() -> void:
	play("open")


func paper() -> void:
	play("paper")


func hit(speed: float) -> void:
	play("impact", clampf(speed / 700.0, 0.25, 1.0))


func destroyed(material: String) -> void:
	match material:
		"glass":
			play("break_glass")
		"stone", "steel":
			play("break_stone")
		"target":
			play("target")
		_:
			play("break_wood")
