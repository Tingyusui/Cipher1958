## 后盖上的勋章。近看和挂放共用一张透明纹理，摘取时只移动四个角。
extends TextureButton

const Medal := preload("res://scripts/ui/mission_medal.gd")
const PROJECTION := preload("res://ui/archive_projective.gdshader")
const FACE_SIZE := Vector2(252, 320)

var mission_id: int
var face := Polygon2D.new()
var _corners: Array[Vector2] = []


func setup(id: int, corners: Array[Vector2]) -> void:
	mission_id = id
	name = "Medal%d" % id
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bounds := Rect2(corners[0], Vector2.ZERO)
	for p in corners:
		bounds = bounds.expand(p)
	position = bounds.position
	size = bounds.size
	for p in corners:
		_corners.append(p - position)

	# 静态釉面只绘制一次。章面、接触阴影以及点击范围用同一个四边形。
	var viewport := SubViewport.new()
	viewport.size = Vector2i(FACE_SIZE)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var medal := Medal.new()
	medal.size = FACE_SIZE
	medal.mission_id = id
	viewport.add_child(medal)
	face.texture = viewport.get_texture()
	project(face, _corners)
	var shadow := Polygon2D.new()
	shadow.polygon = face.polygon
	shadow.material = face.material
	shadow.texture = face.texture
	shadow.modulate = Color(0.052, 0.021, 0.009, 0.58)
	shadow.position = Vector2(3, 5)
	add_child(shadow)
	face.modulate = Color("e6d3be")
	add_child(face)


static func project(surface: Polygon2D, corners: Array[Vector2]) -> void:
	if not surface.material:
		var projection := ShaderMaterial.new()
		projection.shader = PROJECTION
		surface.material = projection
	surface.polygon = PackedVector2Array(corners)
	var inverse_map := C1958ArchiveSpace.homography(corners).inverse()
	(surface.material as ShaderMaterial).set_shader_parameter("inverse_map", inverse_map)


func screen_corners() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point in _corners:
		result.append(get_global_transform() * point)
	return result


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, face.polygon)
