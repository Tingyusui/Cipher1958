extends Node2D

const ChainField := preload("chain_field.gd")

enum Phase { READY, CASCADE, EPILOGUE, RESULT }

@onready var _field: ChainField = $Field
@onready var _hud: Control = $Overlay/Hud
@onready var _pause_menu: Control = _hud.get_node("%PauseMenu")
@onready var _inject: Button = $Overlay/Hud/Inject
@onready var _cloud: TextureRect = $Overlay/MushroomCloud
@onready var _flash: ColorRect = $Overlay/Flash
@onready var _result: C1958MissionResult = $Overlay/Result

var _phase := Phase.READY
var _paused := false
var _epilogue: Tween


func _ready() -> void:
	_inject.pressed.connect(_launch)
	_inject.grab_focus()
	_hud.get_node("%PauseButton").pressed.connect(_toggle_pause)
	_hud.get_node("%ResumeButton").pressed.connect(_toggle_pause)
	_hud.get_node("%RestartButton").pressed.connect(_restart)
	_hud.get_node("%QuitButton").pressed.connect(_leave)
	_result.retry_requested.connect(_restart)
	_result.desk_requested.connect(_leave)
	_field.nucleus_split.connect(_on_nucleus_split)
	_field.climax_reached.connect(_begin_epilogue)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.RESULT or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		_restart()
		get_viewport().set_input_as_handled()
	elif _phase == Phase.READY and not _paused:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_try_source(event.position)
		elif event is InputEventScreenTouch and event.pressed:
			_try_source(event.position)


func _try_source(screen_point: Vector2) -> void:
	if _field.source_contains(screen_point):
		_launch()
		get_viewport().set_input_as_handled()


func _launch() -> void:
	if _phase != Phase.READY or _paused:
		return
	_phase = Phase.CASCADE
	_inject.hide()
	_hud.get_node("%MissionTitle").hide()
	_field.inject()
	Sfx.play("launch")


func _on_nucleus_split(total: int) -> void:
	if total <= 3 or total % 3 == 0:
		Sfx.hit(160.0 + total * 28.0)


func _begin_epilogue() -> void:
	_phase = Phase.EPILOGUE
	_flash.show()
	_epilogue = create_tween()
	_epilogue.tween_interval(0.32)
	_epilogue.tween_property(_flash, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	_epilogue.tween_callback(_show_cloud)
	_epilogue.tween_interval(0.10)
	_epilogue.tween_property(_flash, "modulate:a", 0.0, 0.54)
	_epilogue.tween_callback(_flash.hide)
	_epilogue.tween_interval(2.0)
	_epilogue.tween_callback(_finish)


func _show_cloud() -> void:
	_field.hide()
	_field.set_physics_process(false)
	_cloud.show()


func _finish() -> void:
	_phase = Phase.RESULT
	_epilogue = null
	_hud.hide()
	var outcome := Game.finish_mission(self, true)
	outcome.merge({"won": true, "scored": false}, true)
	Sfx.play("win")
	_result.show_result(outcome)


func _toggle_pause() -> void:
	if _phase == Phase.RESULT:
		return
	_paused = not _paused
	_pause_menu.visible = _paused
	_inject.visible = _phase == Phase.READY and not _paused
	_field.set_physics_process(not _paused and not _cloud.visible)
	if _paused:
		_hud.get_node("%ResumeButton").grab_focus()
		if _epilogue != null:
			_epilogue.pause()
	else:
		if _epilogue != null:
			_epilogue.play()
		if _inject.visible:
			_inject.grab_focus()


func _restart() -> void:
	Game.restart_mission(self)


func _leave() -> void:
	Game.leave_mission(self)
