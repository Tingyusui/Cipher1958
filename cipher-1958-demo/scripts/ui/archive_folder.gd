# 《密信·1958》Godot 原型 —— 公文包内的一枚档案夹
#
# PDF 手稿 P4：档案夹插在打开的公文包里斜向层叠，每一枚代表一关；悬停时沿真实轮廓亮起暖光并呼吸，
# 选中后由档案界面把信纸从夹中抽出（转场见 archive_screen.gd）。
# 呼吸与辉光的频率、层数、透明度沿用信封道具（menu_prop.gd），保证两个入口同款。
class_name C1958ArchiveFolder
extends Button

const HOVER_RATE := 5.0
const BREATH_RATE := 1.76
const FOLDER_ART := preload("res://assets/art/archive_folder.png")

# 文件夹轮廓（归一化）：横版夹面 + 顶边中央偏右的窄标签，贴着位图剪影走
# 位图四周留了投影像素（左/上 10px，右/下 42px），轮廓按 692×572 换算
const CONTOUR: Array[Vector2] = [
	Vector2(0.0200, 0.1705), Vector2(0.4880, 0.1705), Vector2(0.4880, 0.0266),
	Vector2(0.6332, 0.0266), Vector2(0.6332, 0.1705), Vector2(0.9319, 0.1705),
	Vector2(0.9319, 0.8646), Vector2(0.8931, 0.9147), Vector2(0.0422, 0.9147),
	Vector2(0.0200, 0.8646),
]

@export var glow_color := Color(1.0, 0.76, 0.42)
@export var glow_strength := 1.15
@export_range(0.0, 1.0) var idle_strength := 0.12
@export var glow_scale := 0.7

var level_id := 0
var interactive := true
var rest_position := Vector2.ZERO
var rest_rotation := 0.0

var _mouse_inside := false
var _focused := false
var _hover := 0.0
var _time := 0.0
var _base_z := 0
var _lift_tween: Tween
var _pull_tween: Tween
var _glow: GlowLayer


# 辉光必须画在纸张位图之上：Button 自己的 _draw 会被子节点盖住，
# 所以单开一层加色 Control，排在 Art 之后、文字之前。
class GlowLayer extends Control:
	var host: C1958ArchiveFolder


	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


	func _draw() -> void:
		if host == null or size.x <= 1.0:
			return
		var active := maxf(host._hover, host.idle_strength)
		if active <= 0.001:
			return
		var breath := 0.5 + 0.5 * sin(host._time * C1958ArchiveFolder.BREATH_RATE - PI * 0.5)
		var swell := 0.60 + 0.40 * breath
		var points := PackedVector2Array()
		var center := Vector2.ZERO
		for p in C1958ArchiveFolder.CONTOUR:
			var point := Vector2(p.x * size.x, p.y * size.y)
			points.append(point)
			center += point
		center /= float(points.size())
		for i in 4:
			var inset := 1.0 - 0.02 * float(i)
			var shape := PackedVector2Array()
			for point in points:
				shape.append(center + (point - center) * inset)
			var alpha := (0.012 + 0.028 * breath) * (1.0 - 0.22 * float(i))
			draw_colored_polygon(shape, Color(host.glow_color, alpha * host.glow_strength * active))
		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, Color(host.glow_color, 0.060 * host.glow_strength * active * swell), 18.0 * host.glow_scale, true)
		draw_polyline(outline, Color(host.glow_color, 0.115 * host.glow_strength * active * swell), 7.0 * host.glow_scale, true)
		draw_polyline(outline, Color(host.glow_color, 0.175 * host.glow_strength * active * swell), 2.1 * host.glow_scale, true)


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)

	var art := TextureRect.new()
	art.name = "Art"
	art.texture = FOLDER_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	move_child(art, 0)

	_glow = GlowLayer.new()
	_glow.host = self
	add_child(_glow)
	move_child(_glow, 1)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	set_process(true)


func set_rest(pos: Vector2, rot: float, z: int) -> void:
	rest_position = pos
	rest_rotation = rot
	_base_z = z
	pivot_offset = size * 0.5
	position = pos
	rotation = rot
	z_index = z


## 锁住但不归位：转场开始时除被选中的夹子外都停在原处
func lock() -> void:
	interactive = false
	disabled = true
	_mouse_inside = false
	_focused = false


## 完全归位并恢复可点；合上重读页时给没被抽出的夹子用
func reset_pose() -> void:
	_kill_tweens()
	interactive = true
	disabled = false
	_mouse_inside = false
	_focused = false
	_hover = 0.0
	position = rest_position
	rotation = rest_rotation
	scale = Vector2.ONE
	z_index = _base_z


## 选中后从斜叠的档案里被抽出：转正、抬起、压过同排其他夹子
func play_pull() -> void:
	interactive = false
	disabled = true
	_mouse_inside = false
	_focused = false
	_kill_tweens()
	z_index = _base_z + 30
	_pull_tween = create_tween().set_parallel(true)
	_pull_tween.tween_property(self, "position", rest_position + Vector2(-36, -68), 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "rotation", -0.06, 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## 合上重读页后推回原位（B-5 的「推入」）
func play_push() -> void:
	interactive = false
	disabled = true
	_kill_tweens()
	z_index = _base_z + 12
	_pull_tween = create_tween().set_parallel(true)
	_pull_tween.tween_property(self, "position", rest_position, 0.42) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "rotation", rest_rotation, 0.42) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "scale", Vector2.ONE, 0.42) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.finished.connect(func() -> void:
		if not is_instance_valid(self):
			return
		position = rest_position
		rotation = rest_rotation
		scale = Vector2.ONE
		z_index = _base_z
		interactive = true
		disabled = false)


func _process(delta: float) -> void:
	_time += delta
	var target := 1.0 if (_mouse_inside or _focused) else 0.0
	_hover = move_toward(_hover, target, delta * HOVER_RATE)
	if _glow != null:
		_glow.queue_redraw()


func _on_mouse_entered() -> void:
	_mouse_inside = true
	_refresh_pose()


func _on_mouse_exited() -> void:
	_mouse_inside = false
	_refresh_pose()


func _on_focus_entered() -> void:
	_focused = true
	_refresh_pose()


func _on_focus_exited() -> void:
	_focused = false
	_refresh_pose()


func _refresh_pose() -> void:
	if not interactive:
		return
	if _mouse_inside or _focused:
		_lift()
	else:
		_drop()


func _lift() -> void:
	_kill_lift()
	_lift_tween = create_tween().set_parallel(true)
	_lift_tween.tween_property(self, "position", rest_position + Vector2(-8, -14), 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "scale", Vector2(1.02, 1.02), 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	z_index = _base_z + 12


func _drop() -> void:
	_kill_lift()
	_lift_tween = create_tween().set_parallel(true)
	_lift_tween.tween_property(self, "position", rest_position, 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "scale", Vector2.ONE, 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.finished.connect(func() -> void:
		if interactive and not _mouse_inside and not _focused:
			z_index = _base_z)


func _kill_lift() -> void:
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()


func _kill_tweens() -> void:
	_kill_lift()
	if _pull_tween != null and _pull_tween.is_valid():
		_pull_tween.kill()
