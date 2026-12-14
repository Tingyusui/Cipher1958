# 档案界面的校准投影：X=包内横向，Y=离底高度，Z=包内深度（单位 mm）。
# 四个底角约束同一投影；纸张、支撑面和阴影由同一模型计算，禁止各调一套透视。
class_name C1958ArchiveSpace
extends RefCounted

const FLOOR_WIDTH := 420.0
const FLOOR_DEPTH := 250.0
const PAPER_SIZE := Vector2(255, 167)
const PAPER_THICKNESS := 0.9
const ART_SCALE := 1.17
const ART_OFFSET := Vector2(-350, -56)
const FLOOR_CORNERS: Array[Vector2] = [
	Vector2(800, 387), Vector2(1160, 505), Vector2(1005, 627), Vector2(609, 481),
]
# 后盖内衬四角，顺序为左上、右上、右下、左下。与包底使用同一摄影稿坐标。
const LID_CORNERS: Array[Vector2] = [
	Vector2(757, 106), Vector2(1186, 207), Vector2(1149, 451), Vector2(789, 350),
]
const LID_SIZE := Vector2(420, 250)
const MEDAL_SIZE := Vector2(73, 93)
# 沿摄影稿真实内沿逐段标定：右前角是 (1005,596)，不能用外侧桌面点 (1042,601)。
# 同一轮廓同时控制前景合成和遮挡区域命中。
const FRONT_OCCLUSION: Array[Vector2] = [
	Vector2(0, 720), Vector2(1280, 720), Vector2(1280, 400), Vector2(1210, 440),
	Vector2(1186, 458), Vector2(1175, 478), Vector2(1156, 495), Vector2(1127, 516),
	Vector2(1090, 541), Vector2(1054, 564), Vector2(1024, 585), Vector2(1005, 596),
	Vector2(991, 591), Vector2(965, 581), Vector2(920, 564), Vector2(870, 545),
	Vector2(819, 525), Vector2(768, 505), Vector2(716, 485), Vector2(666, 466),
	Vector2(621, 449), Vector2(594, 441), Vector2(0, 441),
]


static func homography(quad: Array[Vector2]) -> Basis:
	var p0 := quad[0]
	var p1 := quad[1]
	var p2 := quad[2]
	var p3 := quad[3]
	var d1 := p1 - p2
	var d2 := p3 - p2
	var sum := p0 - p1 + p2 - p3
	var denominator := d1.x * d2.y - d2.x * d1.y
	var g := (sum.x * d2.y - d2.x * sum.y) / denominator
	var h := (d1.x * sum.y - sum.x * d1.y) / denominator
	return Basis(Vector3(p1.x - p0.x + g * p1.x, p1.y - p0.y + g * p1.y, g),
		Vector3(p3.x - p0.x + h * p3.x, p3.y - p0.y + h * p3.y, h),
		Vector3(p0.x, p0.y, 1.0))


static func project(point: Vector3) -> Vector2:
	var mapped := homography(FLOOR_CORNERS) * Vector3(point.x / FLOOR_WIDTH, point.z / FLOOR_DEPTH, 1.0)
	return Vector2(mapped.x, mapped.y - point.y * 0.95) / mapped.z


## 在后盖平面布置两排挂钉，再统一投到摄影稿。下排绕开右侧文件袋的铜扣。
static func medal_quad(row: int, index: int) -> Array[Vector2]:
	var hook := Vector2(65 + 94 * index, 24)
	if row == 1:
		hook = Vector2(87 + 99 * index + (49 if index >= 2 else 0), 133)
	var origin := hook - Vector2(MEDAL_SIZE.x * 0.5, 0)
	var projection := homography(LID_CORNERS)
	var corners: Array[Vector2] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var uv := (origin + corner * MEDAL_SIZE) / LID_SIZE
		var point := projection * Vector3(uv.x, uv.y, 1.0)
		corners.append(Vector2(point.x, point.y) / point.z)
	return corners


static func paper_quad(origin: Vector3) -> Array[Vector2]:
	return [project(origin), project(origin + Vector3(PAPER_SIZE.x, 0, 0)),
		project(origin + Vector3(PAPER_SIZE.x, 0, PAPER_SIZE.y)),
		project(origin + Vector3(0, 0, PAPER_SIZE.y))]


static func paper_origin(index: int, count: int) -> Vector3:
	# 每枚纸在同一块包底内错开；厚度逐层累加，不凭空抬高整叠。
	var spacing := minf(36.0, (FLOOR_WIDTH - PAPER_SIZE.x) / maxf(1, count - 1))
	var total_width := PAPER_SIZE.x + spacing * float(count - 1)
	return Vector3((FLOOR_WIDTH - total_width) * 0.5 + spacing * index,
		PAPER_THICKNESS * float(index + 1), 71.0)
