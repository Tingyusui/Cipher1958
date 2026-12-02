# 《密信·1958》Godot 原型 —— 音效（autoload 名：Sfx）
#
# 占位合成音已全部移除：真实音源接入前，所有调用都是空操作。
# 调用方保留 Sfx.* 语义，接入时在这里实现播放即可。
extends Node


func set_volume(_percent: int) -> void:
	pass


## `sound` / `intensity` 的语义保留给真实音源，当前不发声。
func play(_sound: String, _intensity: float = 1.0) -> void:
	pass


func click() -> void:
	pass


func open() -> void:
	pass


func paper() -> void:
	pass


func hit(_speed: float) -> void:
	pass


func destroyed(_material: String) -> void:
	pass
