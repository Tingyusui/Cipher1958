extends CenterContainer


func _finish() -> void:
	if not Game.finish_mission(self, true).is_empty():
		$Actions/Finish.text = "任务达成"
		$Actions/Finish.disabled = true


func _restart() -> void:
	Game.restart_mission(self)


func _leave() -> void:
	Game.leave_mission(self)
