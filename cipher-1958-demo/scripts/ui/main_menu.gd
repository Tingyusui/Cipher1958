# 《密信·1958》Godot 原型 —— 主界面（书桌的局部特写）
#
# 对应 README M-1 ~ M-9：
#   · 画面是书桌的一个**裁剪区域**（桌面从四边伸出画框、带透视与视差，见 scripts/art/desk.gd）；
#   · 前景只有两件道具：左信封（开始游戏逻辑的唯一入口）、右公文包（档案的唯一入口）；
#   · 顶部居中标题「密信·1958」（书法体）；右下角「设置 / 退出」（毛边纸条样式）；
#   · 悬停时道具微微抬起、投影变长，并在道具下方画一笔毛笔下划线（M-9）。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)

@onready var desk: Node2D = $Desk
@onready var envelope: C1958Prop = $Envelope
@onready var briefcase: C1958Prop = $Briefcase
@onready var toast: Label = %Toast

var _pointer := Vector2(0.5, 0.5)
var _parallax := Vector2.ZERO
var _toast_timer := 0.0


func _ready() -> void:
	get_tree().paused = false
	envelope.call("setup", Save.all_delivered())
	briefcase.call("setup", Save.cleared_count() > 0)
	envelope.activated.connect(_on_envelope)
	briefcase.activated.connect(_on_briefcase)
	%SettingsButton.pressed.connect(func() -> void:
		Sfx.click()
		Game.open_settings())
	%QuitButton.pressed.connect(func() -> void:
		Sfx.click()
		get_tree().quit())
	toast.modulate.a = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var want := (_pointer - Vector2(0.5, 0.5)) * 2.0        # -1 ~ 1
	_parallax = _parallax.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	desk.call("set_parallax", _parallax)
	var prop_offset := _parallax * Vector2(-6, -4)
	envelope.position = envelope.base_position + prop_offset
	briefcase.position = briefcase.base_position + prop_offset
	queue_redraw()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast.modulate.a = clampf(minf(_toast_timer, 0.4) / 0.4, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pointer = Vector2(
			clampf(motion.position.x / ROOM_SIZE.x, 0.0, 1.0),
			clampf(motion.position.y / ROOM_SIZE.y, 0.0, 1.0)
		)


## M-9：文字类控件悬停时显示毛笔下划线
func _draw() -> void:
	for prop in [envelope, briefcase]:
		if not prop.hovered:
			continue
		var font: Font = C1958Fonts.calligraphy()
		var text: String = prop.hint
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var origin: Vector2 = prop.base_position + Vector2(-size.x / 2.0, 112)
		for i in 3:
			draw_line(
				Vector2(origin.x - 6, origin.y + i * 3.0),
				Vector2(origin.x + size.x + 6, origin.y + i * 3.0 + (i - 1) * 2.0),
				Color(0.16, 0.10, 0.06, 0.75 - i * 0.15), 3.0 - i * 0.6
			)
		MaterialArt.draw_text(self, font, text, origin, 22, C1958Theme.INK, Color(0.97, 0.93, 0.86, 0.8), 4)


# ============================================================ 交互

func _on_envelope() -> void:
	if Save.all_delivered():
		show_toast("密信已全部送达")
		return
	Sfx.open()
	envelope.play_pickup(ROOM_SIZE / 2.0, func() -> void: Game.open_envelope())


func _on_briefcase() -> void:
	Sfx.open()
	briefcase.play_pickup(ROOM_SIZE / 2.0, func() -> void: Game.goto("archive"))


func show_toast(text: String) -> void:
	toast.text = text
	_toast_timer = 2.6
	toast.modulate.a = 1.0
