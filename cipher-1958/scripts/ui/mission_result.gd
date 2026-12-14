## 共用纸质结算。各玩法自行上报结果并决定重开方式。
class_name C1958MissionResult
extends Control

signal retry_requested
signal desk_requested

@onready var title: Label = %ResultTitle
@onready var stars: Label = %ResultStars
@onready var score: Label = %ResultScore
@onready var note: Label = %ResultNote


func _ready() -> void:
	%RetryButton.pressed.connect(retry_requested.emit)
	%DeskButton.pressed.connect(desk_requested.emit)


func show_result(result: Dictionary) -> void:
	var won := bool(result.get("won", false))
	var scored := bool(result.get("scored", true))
	var failure_title := str(result.get("failure_title", "")).strip_edges()
	if failure_title.is_empty():
		failure_title = "任务未完成"
	title.text = "任务达成" if won else failure_title
	title.add_theme_color_override("font_color", Color("8b4513") if won else Color("5d4037"))
	stars.visible = won and scored
	score.visible = scored
	if scored:
		stars.text = Game.stars_text(int(result.get("stars", 0)))
		score.text = "战果 %s" % Game.format_number(float(result.get("score", 0)))

	var notes := PackedStringArray()
	if won:
		if scored and result.get("is_new_best", false):
			notes.append("新的最好成绩")
		var side := C1958Missions.route_for(Game.level_id) != C1958Missions.MAIN
		if side:
			if result.get("first_clear", false):
				notes.append("公文包里多了一枚勋章")
		else:
			notes.append("回信已寄出")
		var next_id := int(result.get("unlocked_level", 0))
		if next_id > 0:
			notes.append("下一封寄到了" if side else "桌上多了一封新密信（%s）" % Game.letter_label(next_id))
		elif Save.all_delivered():
			notes.append("密信已全部送达")
		elif result.get("first_clear", false):
			notes.append("这一叠信都送到了" if side else "校史密信已送达")
	else:
		var failure_note := str(result.get("failure_note", "")).strip_edges()
		if not failure_note.is_empty():
			notes.append(failure_note)
	note.text = " · ".join(notes)
	note.visible = not notes.is_empty()

	show()
	%RetryButton.grab_focus()
