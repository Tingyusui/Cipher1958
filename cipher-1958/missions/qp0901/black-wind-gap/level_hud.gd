# 《密信·1958》Godot 原型 —— 关卡内界面
#
# 对应 h5-demo/js/ui/app.js 的 HUD / 暂停菜单 / 结算浮层，按 README §4.3：
#   · 计分显示、剩余投掷机会、暂停 / 重开 / 退出（合一按钮）；
#   · 点击合一按钮后进入信纸样式的子菜单；
#   · 常驻界面保持轻量，最后一发的沙尘提示在屏幕中央短暂浮现。
#
# 措辞按 README 5.2 包装：得分→战果、发射次数→投掷机会、通关→任务达成。
extends CanvasLayer

@onready var score_value: Label = %ScoreValue
@onready var target_value: Label = %TargetValue
@onready var shots_box: HBoxContainer = %ShotsBox
@onready var letter_label: Label = %LetterLabel
@onready var pause_button: Button = %PauseButton
@onready var pause_menu: Control = %PauseMenu
@onready var storm_warning: Label = %StormWarning
@onready var result_menu: Control = $ResultMenu
@onready var mission_root: Node2D = get_parent()

var paused := false
var _shake := 0.0
var _shots_icons: Array[ColorRect] = []
var _storm_warning_tween: Tween


func _ready() -> void:
	pause_button.pressed.connect(func() -> void: toggle_pause())
	%ResumeButton.pressed.connect(func() -> void: toggle_pause(false))
	%RestartButton.pressed.connect(_restart)
	%QuitButton.pressed.connect(_leave)
	result_menu.retry_requested.connect(_restart)
	result_menu.desk_requested.connect(_leave)
	pause_menu.visible = false
	result_menu.visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _shake > 0.02:
		_shake *= 0.88
		%Root.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	elif _shake != 0.0:
		_shake = 0.0
		%Root.position = Vector2.ZERO


# ============================================================ 状态刷新

func set_state(state: Dictionary) -> void:
	score_value.text = Game.format_number(float(state.get("score", 0)))
	letter_label.text = str(state.get("letter", ""))
	var targets_left := int(state.get("targets_left", 0))
	target_value.text = "待摧毁设施 %d" % targets_left
	_refresh_shots(int(state.get("shots_total", 3)), int(state.get("shots_left", 0)))


func _refresh_shots(total: int, left: int) -> void:
	if _shots_icons.size() != total:
		for icon in _shots_icons:
			icon.queue_free()
		_shots_icons.clear()
		for i in total:
			var icon := ColorRect.new()
			icon.custom_minimum_size = Vector2(12, 26)
			icon.color = Color("8b4513")
			shots_box.add_child(icon)
			_shots_icons.append(icon)
	for i in _shots_icons.size():
		_shots_icons[i].color = Color("8b4513") if i < left else Color(0.55, 0.45, 0.35, 0.28)


func shake(magnitude: float) -> void:
	_shake = maxf(_shake, magnitude)


func show_storm_warning() -> void:
	_dismiss_storm_warning()
	storm_warning.modulate.a = 0.0
	storm_warning.show()
	_storm_warning_tween = mission_root.create_tween().set_trans(Tween.TRANS_SINE)
	_storm_warning_tween.tween_property(storm_warning, "modulate:a", 1.0, 0.26)
	_storm_warning_tween.tween_interval(0.35)
	for pulse in 2:
		_storm_warning_tween.tween_property(storm_warning, "modulate:a", 0.1, 0.22)
		_storm_warning_tween.tween_property(storm_warning, "modulate:a", 1.0, 0.22)
		_storm_warning_tween.tween_interval(0.34)
	_storm_warning_tween.tween_property(storm_warning, "modulate:a", 0.0, 0.36)
	_storm_warning_tween.finished.connect(func() -> void:
		_storm_warning_tween = null
		storm_warning.hide())


func _dismiss_storm_warning() -> void:
	if _storm_warning_tween != null:
		_storm_warning_tween.kill()
		_storm_warning_tween = null
	storm_warning.hide()


func _input(event: InputEvent) -> void:
	if not storm_warning.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dismiss_storm_warning()
	elif event is InputEventScreenTouch and event.pressed:
		_dismiss_storm_warning()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart"):
		_restart()
		get_viewport().set_input_as_handled()


## HUD 在本关暂停时仍可处理继续、重开和回书桌。
func toggle_pause(force: Variant = null) -> void:
	if mission_root.phase == "won" or mission_root.phase == "lost":
		return
	paused = not paused if force == null else bool(force)
	if paused and mission_root.dragging:
		mission_root.cancel_aim()
	pause_menu.visible = paused
	mission_root.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	Sfx.open()


func _restart() -> void:
	Game.restart_mission(self)


func _leave() -> void:
	Game.leave_mission(self)


# ============================================================ 结算

func show_result(result: Dictionary) -> void:
	_dismiss_storm_warning()
	result_menu.show_result(result)
