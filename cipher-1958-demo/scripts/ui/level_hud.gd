# 《密信·1958》Godot 原型 —— 关卡内界面
#
# 对应 h5-demo/js/ui/app.js 的 HUD / 暂停菜单 / 结算浮层，按 README §4.3：
#   · 计分显示、剩余投掷机会、暂停 / 重开 / 退出（合一按钮）；
#   · 点击合一按钮后进入信纸样式的子菜单；
#   · UI 不得过于显眼、不得遮挡游戏画面（所以只在四角，且用半透明纸片）。
#
# 措辞按 README 5.2 包装：得分→战果、发射次数→投掷机会、通关→任务达成。
extends CanvasLayer

signal pause_changed(paused: bool)
signal quit_requested

@onready var score_value: Label = %ScoreValue
@onready var target_value: Label = %TargetValue
@onready var shots_box: HBoxContainer = %ShotsBox
@onready var letter_label: Label = %LetterLabel
@onready var pause_button: Button = %PauseButton
@onready var pause_menu: Control = %PauseMenu
@onready var result_menu: Control = %ResultMenu
@onready var result_title: Label = %ResultTitle
@onready var result_stars: Label = %ResultStars
@onready var result_note: Label = %ResultNote
@onready var result_score: Label = %ResultScore
@onready var toast: Label = %Toast

var paused := false
var _shake := 0.0
var _shots_icons: Array[ColorRect] = []
var _toast_timer := 0.0


func _ready() -> void:
	pause_button.pressed.connect(func() -> void: toggle_pause())
	%ResumeButton.pressed.connect(func() -> void: toggle_pause(false))
	%RestartButton.pressed.connect(func() -> void:
		toggle_pause(false)
		get_parent().call("restart"))
	%QuitButton.pressed.connect(func() -> void:
		toggle_pause(false)
		quit_requested.emit())
	%RetryButton.pressed.connect(func() -> void:
		hide_result()
		get_parent().call("restart"))
	%DeskButton.pressed.connect(func() -> void:
		hide_result()
		quit_requested.emit())
	pause_menu.visible = false
	result_menu.visible = false
	toast.modulate.a = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _shake > 0.02:
		_shake *= 0.88
		%Root.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	elif _shake != 0.0:
		_shake = 0.0
		%Root.position = Vector2.ZERO
	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast.modulate.a = clampf(minf(_toast_timer, 0.4) / 0.4, 0.0, 1.0)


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
			icon.color = C1958Theme.LEATHER
			shots_box.add_child(icon)
			_shots_icons.append(icon)
	for i in _shots_icons.size():
		_shots_icons[i].color = C1958Theme.LEATHER if i < left else Color(0.55, 0.45, 0.35, 0.28)


func shake(magnitude: float) -> void:
	_shake = maxf(_shake, magnitude)


func show_toast(text: String) -> void:
	toast.text = text
	_toast_timer = 2.6
	toast.modulate.a = 1.0


# ============================================================ 暂停

## 不带参数切换；显式 true / false 设置目标状态。结算页不能被暂停入口撤掉。
func toggle_pause(force: Variant = null) -> void:
	if result_menu.visible:
		return
	paused = not paused if force == null else bool(force)
	pause_menu.visible = paused
	if paused:
		result_menu.visible = false
	get_tree().paused = paused
	Sfx.open()
	pause_changed.emit(paused)


func hide_result() -> void:
	result_menu.visible = false
	paused = false
	pause_menu.visible = false
	get_tree().paused = false


# ============================================================ 结算

func show_result(result: Dictionary, level_id: int) -> void:
	var won := bool(result.get("won", false))
	result_title.text = "任务达成" if won else "机会用尽"
	result_title.add_theme_color_override("font_color", C1958Theme.LEATHER if won else C1958Theme.SHADOW)
	result_stars.text = Game.stars_text(int(result.get("stars", 0))) if won else ""
	result_score.text = "战果 %s" % Game.format_number(float(result.get("score", 0)))

	var notes := PackedStringArray()
	if not won:
		notes.append("还有 %d 处设施未摧毁" % int(result.get("targets_left", 0)))
	elif bool(result.get("is_new_best", false)):
		notes.append("新的最好成绩")
	if won:
		notes.append("回信已寄出")
	if int(result.get("unlocked_level", 0)) > 0:
		var next_id := int(result["unlocked_level"])
		notes.append("桌上多了一封新密信（%s）" % Game.letter_label(next_id))
	elif won and level_id >= C1958Levels.count():
		notes.append("五封密信已全部送达")
	result_note.text = " · ".join(notes)

	result_menu.visible = true
	%RetryButton.grab_focus()
