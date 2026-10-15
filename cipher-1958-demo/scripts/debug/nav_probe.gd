# 《密信·1958》Godot 原型 —— 端到端导航自检（真实走 Game.goto 切场景）
#
# test_runner / screen_smoke 都把场景**实例化成子节点**来验，验不到「切场景」本身 ——
# 「关卡退出后回不了书桌」「信封界面打开后什么也看不见」这类根场景链路问题，
# 只有真的从 A 场景切到 B 场景才暴露。本脚本补这一层：
#
#   关卡 ──HUD 退出信号──▶ 书桌 ──打开信封──▶ 信封界面（必须可见）──「回书桌」──▶ 书桌
#
# 用法：godot --headless --path . res://scenes/debug/nav_probe.tscn
# 输出：NAV_OK n / NAV_FAIL f/n（+ 逐条 ✗），退出码 0 / 1。
extends Node


func _ready() -> void:
	# 驱动器必须挂到 SceneTree 根、与本场景平级：Game.goto 切场景会释放 current_scene，
	# 挂在场景内的节点会跟着死掉，后面的验证就做不完了。
	var driver := _Driver.new()
	driver.name = "NavDriver"
	get_tree().root.add_child.call_deferred(driver)


class _Driver extends Node:
	var _failures: PackedStringArray = []
	var _checks := 0


	func _ready() -> void:
		_run.call_deferred()


	func _expect(condition: bool, what: String) -> void:
		_checks += 1
		if not condition:
			_failures.append(what)


	## 轮询直到当前场景换成 path（切场景是延迟执行，中间会有 current_scene 为空的帧）
	func _wait_scene(path: String, max_frames: int = 300) -> Node:
		for i in max_frames:
			var scene := get_tree().current_scene
			if scene != null and scene.scene_file_path == path:
				return scene
			await get_tree().process_frame
		return null


	func _run() -> void:
		print("======== 《密信·1958》Godot 原型 · 端到端导航 ========")
		# 不依赖磁盘存档：内存里清空，保证队首是第一封
		Save.data["levels"] = {}
		Game.letter_id = 0
		Game.level_id = 0

		# ① 关卡 → 书桌：HUD 的退出信号要真的把关卡切回主界面
		Game.goto("level")
		var level := await _wait_scene("res://scenes/game/level.tscn")
		_expect(level != null, "Game.goto(\"level\") 没有切到关卡场景")
		if level != null:
			for i in 3:
				await get_tree().process_frame
			_expect(str(level.get("phase")) == "ready", "关卡初始应为 ready")
			(level.get_node("Hud") as Node).emit_signal("quit_requested")
			var desk := await _wait_scene("res://scenes/menu/main_menu.tscn")
			_expect(desk != null, "关卡内触发退出后应回到书桌")

		# ② 书桌 → 信封界面：打开后整个界面（含信封道具）必须真的可见
		Game.open_envelope()
		var envelope := await _wait_scene("res://scenes/menu/envelope.tscn")
		_expect(envelope != null, "书桌打开信封界面失败（队首密信缺失？）")
		if envelope != null:
			_expect((envelope as Node2D).visible, "信封界面根节点不可见（打开后看不到信封与桌面）")
			_expect((envelope.get_node("Envelope") as Node2D).visible, "信封界面里的信封道具不可见")
			# ③ 「回书桌」按钮走真实 pressed 信号回主界面
			(envelope.get_node("%BackButton") as Button).pressed.emit()
			var back := await _wait_scene("res://scenes/menu/main_menu.tscn")
			_expect(back != null, "信封界面「回书桌」应返回主界面")

		print("--------------------------------------------------")
		if _failures.is_empty():
			print("NAV_OK %d 项端到端导航检查全部通过" % _checks)
			get_tree().quit(0)
			return
		print("NAV_FAIL %d/%d 项未通过：" % [_failures.size(), _checks])
		for failure in _failures:
			print("  ✗ %s" % failure)
		get_tree().quit(1)
