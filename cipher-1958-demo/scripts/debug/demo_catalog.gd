## 独立 Demo 打开书桌前装入五封演示密信，进度只保存在本次会话。
extends Node


func _ready() -> void:
	C1958Missions.use_fixture(C1958Levels.list())
	Save.use_memory_only()
