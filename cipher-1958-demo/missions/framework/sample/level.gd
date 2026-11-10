extends Control


func _ready() -> void:
	%SignButton.pressed.connect(_sign)
	%ReturnButton.pressed.connect(func() -> void: Game.leave_mission(self))
	$Result.retry_requested.connect(func() -> void: Game.restart_mission(self))
	$Result.desk_requested.connect(func() -> void: Game.leave_mission(self))
	%SignButton.grab_focus()


func _sign() -> void:
	var outcome := Game.finish_mission(self, true)
	if outcome.is_empty():
		return
	$Center.hide()
	Sfx.play("win")
	outcome.merge({"won": true, "scored": false}, true)
	$Result.show_result(outcome)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		Game.leave_mission(self)
