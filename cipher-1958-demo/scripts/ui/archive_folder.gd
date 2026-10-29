# 《密信·1958》Godot 原型 —— 公文包内的一枚档案夹
#
# PDF 手稿 P4：档案夹插在打开的公文包里斜向层叠，每一枚代表一关；悬停时沿真实轮廓亮起暖光并呼吸，
# 选中后由档案界面把信纸从夹中抽出（转场见 archive_screen.gd）。
# 呼吸与辉光的频率、层数、透明度沿用信封道具（menu_prop.gd），保证两个入口同款。
class_name C1958ArchiveFolder
extends Button

signal preview_started(level_id: int)
signal preview_ended(level_id: int)

const HOVER_RATE := 5.0
const BREATH_RATE := 1.76
const FOLDER_ART := preload("res://assets/art/archive_folder_v2.png")

const FRONT_OCCLUSION := C1958ArchiveSpace.FRONT_OCCLUSION
const PROJECTIVE_SHADER := preload("res://ui/archive_projective.gdshader")

# 与 v2 位图的真实纸边一致：左上无孔索引签，右边露出薄纸叠。
const CONTOUR: Array[Vector2] = [
	Vector2(0.025, 0.10), Vector2(0.095, 0.10), Vector2(0.10, 0.032),
	Vector2(0.244, 0.032), Vector2(0.253, 0.10), Vector2(0.946, 0.10),
	Vector2(0.978, 0.13), Vector2(0.978, 0.94), Vector2(0.955, 0.965),
	Vector2(0.04, 0.965), Vector2(0.025, 0.94),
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
var _face: Node2D
var _glow: GlowLayer
var _surface: Polygon2D
var _paper_origin := Vector3(80, 0.9, 71)
var _inverse_map := Basis.IDENTITY
var _projected_quad: Array[Vector2] = []


# 辉光必须画在纸张位图之上：Button 自己的 _draw 会被子节点盖住，
# 所以单开一层加色 Control，排在 Art 之后、文字之前。
class GlowLayer extends Control:
	var host: C1958ArchiveFolder


	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
		size = host.size


	func _draw() -> void:
		if host == null:
			return
		var active := maxf(host._hover, host.idle_strength)
		var breath := 0.5 + 0.5 * sin(host._time * C1958ArchiveFolder.BREATH_RATE - PI * 0.5)
		var points := PackedVector2Array()
		for p in C1958ArchiveFolder.CONTOUR:
			points.append(p * size)
		points.append(points[0])
		draw_polyline(points, Color(host.glow_color, 0.08 * active * (0.6 + 0.4 * breath)), 6.0, true)
		draw_polyline(points, Color(host.glow_color, 0.18 * active * (0.6 + 0.4 * breath)), 1.5, true)


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var viewport := SubViewport.new()
	viewport.name = "PaperTexture"
	viewport.size = Vector2i(720, 540)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_face = Node2D.new()
	_face.name = "Face"
	_face.scale = Vector2(3, 3)
	viewport.add_child(_face)
	for child in get_children():
		if child is Control:
			child.reparent(_face, false)
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = FOLDER_ART
	art.modulate = Color(0.84, 0.78, 0.68, 1.0)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = size
	_face.add_child(art)
	_face.move_child(art, 0)
	_glow = GlowLayer.new()
	_glow.host = self
	_face.add_child(_glow)
	_face.move_child(_glow, 1)
	_surface = Polygon2D.new()
	_surface.texture = viewport.get_texture()
	var projection := ShaderMaterial.new()
	projection.shader = PROJECTIVE_SHADER
	_surface.material = projection
	_surface.antialiased = true
	add_child(_surface)
	set_on_floor(_paper_origin, 10)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)


func set_on_floor(origin: Vector3, z: int) -> void:
	_paper_origin = origin
	var corners := C1958ArchiveSpace.paper_quad(origin)
	var local_quad: Array[Vector2] = []
	for corner in corners:
		local_quad.append(corner - corners[0])
	_projected_quad = local_quad
	_inverse_map = C1958ArchiveSpace.homography(local_quad).inverse()
	if _surface != null:
		_surface.polygon = PackedVector2Array(local_quad)
		(_surface.material as ShaderMaterial).set_shader_parameter("inverse_map", _inverse_map)
	set_rest(corners[0], 0.0, z)
	queue_redraw()


func project_uv(uv: Vector2) -> Vector2:
	var projected := C1958ArchiveSpace.homography(_projected_quad) * Vector3(uv.x, uv.y, 1)
	return Vector2(projected.x, projected.y) / projected.z


func _draw() -> void:
	# 每层纸的阴影贴在紧邻的下层纸上，底层才落在包底；按真实毛边而非贴图矩形投影。
	var support_height := maxf(0.0, _paper_origin.y - C1958ArchiveSpace.PAPER_THICKNESS)
	var inverse_pose := get_transform().affine_inverse()
	for i in range(3, 0, -1):
		var shadow := PackedVector2Array()
		for uv in CONTOUR:
			var contact := Vector3(_paper_origin.x + uv.x * C1958ArchiveSpace.PAPER_SIZE.x,
				support_height, _paper_origin.z + uv.y * C1958ArchiveSpace.PAPER_SIZE.y)
			shadow.append(inverse_pose * (C1958ArchiveSpace.project(contact) + Vector2(0.15, 0.20) * i))
		draw_colored_polygon(shadow, Color(0.025, 0.015, 0.008, 0.09))


func _has_point(point: Vector2) -> bool:
	var source_point: Vector2 = (get_parent() as CanvasItem).get_global_transform().affine_inverse() * get_global_transform() * point
	if Geometry2D.is_point_in_polygon(source_point, PackedVector2Array(FRONT_OCCLUSION)):
		return false
	var mapped := _inverse_map * Vector3(point.x, point.y, 1.0)
	var uv := Vector2(mapped.x, mapped.y) / mapped.z
	return Geometry2D.is_point_in_polygon(uv, PackedVector2Array(CONTOUR))


func set_rest(pos: Vector2, rot: float, z: int) -> void:
	rest_position = pos
	rest_rotation = rot
	_base_z = z
	pivot_offset = Vector2.ZERO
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
	preview_ended.emit(level_id)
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
	get_parent().move_child(self, -1)
	_pull_tween = create_tween().set_parallel(true)
	_pull_tween.tween_property(self, "position", rest_position + Vector2(-36, -68), 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "rotation", -0.06, 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pull_tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.34) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## 合上重读页后推回原位（B-5 的「推入」）
func play_push() -> Tween:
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
		_sort_input_order()
		interactive = true
		disabled = false)
	return _pull_tween


func _process(delta: float) -> void:
	queue_redraw()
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
	preview_started.emit(level_id)
	get_parent().move_child(self, -1)
	_kill_lift()
	_lift_tween = create_tween().set_parallel(true)
	_lift_tween.tween_property(self, "position", rest_position + Vector2(-28, -30), 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "scale", Vector2(1.02, 1.02), 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	z_index = _base_z + 12


func _drop() -> void:
	preview_ended.emit(level_id)
	_kill_lift()
	_lift_tween = create_tween().set_parallel(true)
	_lift_tween.tween_property(self, "position", rest_position, 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "scale", Vector2.ONE, 0.18) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_lift_tween.finished.connect(func() -> void:
		if interactive and not _mouse_inside and not _focused:
			z_index = _base_z
			_sort_input_order())


## Control 的鼠标命中按兄弟顺序，不能只升 z_index，否则抽起的纸仍会被下层抢点。
func _sort_input_order() -> void:
	var siblings := get_parent().get_children()
	siblings.sort_custom(func(a: Node, b: Node) -> bool: return (a as CanvasItem).z_index < (b as CanvasItem).z_index)
	for i in siblings.size():
		get_parent().move_child(siblings[i], i)


func _kill_lift() -> void:
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()


func _kill_tweens() -> void:
	_kill_lift()
	if _pull_tween != null and _pull_tween.is_valid():
		_pull_tween.kill()
