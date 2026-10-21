# 《密信·1958》Godot 原型 —— 主界面（定稿摄影稿）
#
# 视觉以 assets/art/menu_desk_final.png 为准：左上标题「密信·1958」、右上齿轮设置、
# 左中信封、右侧公文包、下方钢笔与纸。道具已烘焙进摄影稿，不再单独绘制。
#
# 交互入口由三个贴合轮廓的 Area2D 热区承担（scripts/ui/menu_hotspot.gd）：
#   · 信封 = 开始游戏逻辑的唯一入口（M-5 全通关时只提示，不跳转）；
#   · 公文包 = 档案入口（M-6 无归档也允许进入）；
#   · 齿轮 = 设置入口。
# 指针移动时整个 World（美术 + 热区）做几像素的镜头平移，保留 M-1 的空间感；
# 点信封 / 公文包时镜头以道具为中心推近再切场景，让「伸手取物」有一次空间过渡。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)
const PARALLAX := Vector2(3.0, 2.0)
const PUSH_SCALE := 1.12
const PUSH_TIME := 0.30

@onready var world: Node2D = $World
@onready var backdrop: Node2D = $World/Backdrop
@onready var envelope: C1958MenuHotspot = $World/Envelope
@onready var briefcase: C1958MenuHotspot = $World/Briefcase
@onready var gear: C1958MenuHotspot = $World/Gear
@onready var toast: Label = %Toast

var _pointer := Vector2(0.5, 0.5)
var _toast_timer := 0.0
var _transitioning := false


func _ready() -> void:
	get_tree().paused = false
	envelope.hint = "密信已全部送达" if Save.all_delivered() else "拾起这封信"
	briefcase.hint = "翻看已归档的密信" if Save.cleared_count() > 0 else "档案尚未归档"
	envelope.activated.connect(_on_envelope)
	briefcase.activated.connect(_on_briefcase)
	gear.activated.connect(_on_gear)
	toast.modulate.a = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if not _transitioning:
		var want := (_pointer - Vector2(0.5, 0.5)) * 2.0
		world.position = world.position.lerp(want * PARALLAX, clampf(delta * 4.0, 0.0, 1.0))

	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast.modulate.a = clampf(minf(_toast_timer, 0.35) / 0.35, 0.0, 1.0)


func _draw() -> void:
	# 摄影稿边缘本身就是暗角，视差/缩放露出的缝隙用同色黑画框兜住
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("0b0704"))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pointer = Vector2(
			clampf(motion.position.x / ROOM_SIZE.x, 0.0, 1.0),
			clampf(motion.position.y / ROOM_SIZE.y, 0.0, 1.0)
		)


# ============================================================ 交互

func _on_envelope() -> void:
	if _transitioning:
		return
	if Save.all_delivered():
		show_toast("密信已全部送达")
		return
	Sfx.open()
	await _push_in(envelope.position)
	Game.open_envelope()


## 镜头向道具推近：缩放以道具为中心（World 位置按焦点反向补偿），结束后再切场景。
func _push_in(focus: Vector2) -> void:
	_transitioning = true
	for prop: C1958MenuHotspot in [envelope, briefcase, gear]:
		prop.enabled = false
		prop.hovered = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	var tween := create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(world, "scale", Vector2.ONE * PUSH_SCALE, PUSH_TIME)
	tween.tween_property(world, "position", focus * (1.0 - PUSH_SCALE), PUSH_TIME)
	await tween.finished


func _on_briefcase() -> void:
	if _transitioning:
		return
	Sfx.open()
	await _push_in(briefcase.position)
	Game.goto("archive")


func _on_gear() -> void:
	Sfx.click()
	Game.open_settings()


func show_toast(text: String) -> void:
	toast.text = text
	_toast_timer = 2.6
	toast.modulate.a = 1.0
