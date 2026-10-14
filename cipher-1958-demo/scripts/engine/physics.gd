# 《密信·1958》Godot 原型 —— 轻量 2D 物理引擎
#
# 由 h5-demo/js/engine/physics.js 迁移而来。特性与 H5 完全一致：
#   - 圆形与轴对齐矩形（AABB）刚体，无旋转（以「破坏判定」表现坍塌）
#   - 顺序冲量求解：法向冲量 + 库仑摩擦 + 位置修正（Baumgarte + slop）
#   - 静止体（static）与动态体混用，支持质量比悬殊的撞击
#   - 每步产出 impact 事件（供伤害计算、音效与粒子使用），引擎本身不含游戏规则
#
# 单位：像素 / 秒。重力为正表示向下。
# 这是自研物理，**不接管** Godot 的 PhysicsServer2D：关卡构件由模拟器自己积分，
# 与 H5 共用同一套数值，才能保证两端行为一致。
class_name C1958Physics
extends RefCounted

## 碰撞检测的零阈值，与 H5 `Physics.EPS` 同值。
const EPS := 1e-6

## 由 A 指向 B 的接触信息。
class Contact:
	extends RefCounted

	var a: C1958Body
	var b: C1958Body
	var nx: float
	var ny: float
	var depth: float
	## 沿法向的接近速度（仅在接近时为正）
	var impact: float
	var restitution: float
	var friction: float

	func _init(
		body_a: C1958Body,
		body_b: C1958Body,
		normal_x: float,
		normal_y: float,
		penetration: float,
		impact_speed: float,
		contact_restitution: float,
		contact_friction: float
	) -> void:
		a = body_a
		b = body_b
		nx = normal_x
		ny = normal_y
		depth = penetration
		impact = impact_speed
		restitution = contact_restitution
		friction = contact_friction


## 一步内产生的撞击事件。
class Impact:
	extends RefCounted

	var a: C1958Body
	var b: C1958Body
	var speed: float
	var x: float
	var y: float
	var nx: float
	var ny: float

	func _init(body_a: C1958Body, body_b: C1958Body, impact_speed: float, hx: float, hy: float, normal_x: float, normal_y: float) -> void:
		a = body_a
		b = body_b
		speed = impact_speed
		x = hx
		y = hy
		nx = normal_x
		ny = normal_y


# ============================================================ 碰撞检测
# 约定：返回的 (nx, ny) 为由 A 指向 B 的单位法向，depth 为穿透深度。
# 返回空字典表示未碰撞。

static func _normal(x: float, y: float, depth: float) -> Dictionary:
	return {"nx": x, "ny": y, "depth": depth}


static func collide_circle_circle(a: C1958Body, b: C1958Body) -> Dictionary:
	var dx := b.x - a.x
	var dy := b.y - a.y
	var rsum := a.r + b.r
	var d2 := dx * dx + dy * dy
	if d2 > rsum * rsum:
		return {}
	var d := sqrt(d2)
	if d < EPS:
		return _normal(0.0, -1.0, rsum)
	return _normal(dx / d, dy / d, rsum - d)


static func collide_box_box(a: C1958Body, b: C1958Body) -> Dictionary:
	var dx := b.x - a.x
	var dy := b.y - a.y
	var ox := (a.hw + b.hw) - absf(dx)
	if ox <= 0.0:
		return {}
	var oy := (a.hh + b.hh) - absf(dy)
	if oy <= 0.0:
		return {}
	if ox < oy:
		return _normal(-1.0 if dx < 0.0 else 1.0, 0.0, ox)
	return _normal(0.0, -1.0 if dy < 0.0 else 1.0, oy)


## 由「圆 -> 矩形」的法向。
static func collide_circle_box_raw(circle: C1958Body, box: C1958Body) -> Dictionary:
	var cx := maxf(box.x - box.hw, minf(circle.x, box.x + box.hw))
	var cy := maxf(box.y - box.hh, minf(circle.y, box.y + box.hh))
	var dx := circle.x - cx
	var dy := circle.y - cy
	var d2 := dx * dx + dy * dy
	if d2 > EPS:
		if d2 > circle.r * circle.r:
			return {}
		var d := sqrt(d2)
		return _normal(-dx / d, -dy / d, circle.r - d)
	# 圆心落在矩形内部：沿最小穿透轴推出
	var left := circle.x - (box.x - box.hw)
	var right := (box.x + box.hw) - circle.x
	var top := circle.y - (box.y - box.hh)
	var bottom := (box.y + box.hh) - circle.y
	var m := minf(minf(left, right), minf(top, bottom))
	if m == left:
		return _normal(1.0, 0.0, circle.r + left)
	if m == right:
		return _normal(-1.0, 0.0, circle.r + right)
	if m == top:
		return _normal(0.0, 1.0, circle.r + top)
	return _normal(0.0, -1.0, circle.r + bottom)


static func collide(a: C1958Body, b: C1958Body) -> Dictionary:
	if a.shape == C1958Body.Shape.CIRCLE and b.shape == C1958Body.Shape.CIRCLE:
		return collide_circle_circle(a, b)
	if a.shape == C1958Body.Shape.BOX and b.shape == C1958Body.Shape.BOX:
		return collide_box_box(a, b)
	if a.shape == C1958Body.Shape.CIRCLE:
		return collide_circle_box_raw(a, b)
	var m := collide_circle_box_raw(b, a)
	if m.is_empty():
		return {}
	return _normal(-float(m["nx"]), -float(m["ny"]), float(m["depth"]))


# ============================================================ 物理世界

## 本步的统计量。
class Stats:
	extends RefCounted

	var pairs: int = 0
	var solved: int = 0


var gravity: float
var iterations: int
var slop: float
var correction: float
var restitution_threshold: float

var bodies: Array[C1958Body] = []
var contacts: Array[Contact] = []
## 本步产生的撞击事件（由上层在 step 后处理）
var impacts: Array[Impact] = []
var stats: Stats = Stats.new()


func _init(options: Dictionary = {}) -> void:
	gravity = float(options.get("gravity", 1560.0))
	iterations = int(options.get("iterations", 8))
	slop = float(options.get("slop", 0.35))
	correction = float(options.get("correction", 0.7))
	restitution_threshold = float(options.get("restitutionThreshold", 70.0))


func add(body: C1958Body) -> C1958Body:
	bodies.append(body)
	return body


func remove(body: C1958Body) -> void:
	body.removed = true


func clear() -> void:
	bodies.clear()
	contacts.clear()
	impacts.clear()


## 清理被标记移除的刚体（每步末尾调用）。
func sweep() -> void:
	var has_removed := false
	for body in bodies:
		if body.removed:
			has_removed = true
			break
	if not has_removed:
		return
	var kept: Array[C1958Body] = []
	for body in bodies:
		if not body.removed:
			kept.append(body)
	bodies = kept


## 宽相：X 轴排序扫描，返回候选对。对应 H5 的 `World.broadphase`。
func broadphase() -> Array:
	var sorted_bodies := bodies.duplicate()
	sorted_bodies.sort_custom(func(a: C1958Body, b: C1958Body) -> bool: return a.min_x() < b.min_x())

	var pairs: Array = []
	for i in sorted_bodies.size():
		var a: C1958Body = sorted_bodies[i]
		for j in range(i + 1, sorted_bodies.size()):
			var b: C1958Body = sorted_bodies[j]
			if b.min_x() > a.max_x():
				break
			if a.is_static and b.is_static:
				continue
			if a.min_y() > b.max_y() or b.min_y() > a.max_y():
				continue
			pairs.append([a, b])
	return pairs


## 窄相：生成接触点。
func detect() -> Array[Contact]:
	var pairs := broadphase()
	contacts = []
	for pair: Array in pairs:
		var a: C1958Body = pair[0]
		var b: C1958Body = pair[1]
		var m := collide(a, b)
		if m.is_empty():
			continue
		# 沿法向的相对速度（由 A 指向 B 为正表示分离）
		var rvx := b.vx - a.vx
		var rvy := b.vy - a.vy
		var vn := rvx * float(m["nx"]) + rvy * float(m["ny"])
		contacts.append(
			Contact.new(
				a,
				b,
				float(m["nx"]),
				float(m["ny"]),
				float(m["depth"]),
				-vn if vn < 0.0 else 0.0,
				minf(a.restitution, b.restitution),
				sqrt(a.friction * b.friction)
			)
		)
	stats.pairs = pairs.size()
	stats.solved = contacts.size()
	return contacts


## 速度求解 + 位置修正 + 撞击事件收集。
func solve() -> void:
	# --- 速度求解 ---
	for _iteration in iterations:
		for contact in contacts:
			var a := contact.a
			var b := contact.b
			var inv_sum := a.inv_mass + b.inv_mass
			if inv_sum == 0.0:
				continue

			var rvx := b.vx - a.vx
			var rvy := b.vy - a.vy
			var vn := rvx * contact.nx + rvy * contact.ny
			if vn > 0.0:
				continue  # 正在分离

			# 低速接触不反弹，避免抖动
			var e := contact.restitution if contact.impact > restitution_threshold else 0.0
			var jn := -(1.0 + e) * vn / inv_sum
			if jn < 0.0:
				jn = 0.0

			a.vx -= jn * contact.nx * a.inv_mass
			a.vy -= jn * contact.ny * a.inv_mass
			b.vx += jn * contact.nx * b.inv_mass
			b.vy += jn * contact.ny * b.inv_mass

			# 摩擦
			rvx = b.vx - a.vx
			rvy = b.vy - a.vy
			var vn_after := rvx * contact.nx + rvy * contact.ny
			var tx := rvx - vn_after * contact.nx
			var ty := rvy - vn_after * contact.ny
			var tlen := sqrt(tx * tx + ty * ty)
			if tlen > EPS:
				tx /= tlen
				ty /= tlen
				var jt := -(rvx * tx + rvy * ty) / inv_sum
				var max_f := contact.friction * jn
				jt = clampf(jt, -max_f, max_f)
				a.vx -= jt * tx * a.inv_mass
				a.vy -= jt * ty * a.inv_mass
				b.vx += jt * tx * b.inv_mass
				b.vy += jt * ty * b.inv_mass

	# --- 位置修正：消除穿透，保留 slop 以稳定堆叠 ---
	for contact in contacts:
		var inv_sum := contact.a.inv_mass + contact.b.inv_mass
		if inv_sum == 0.0:
			continue
		var pen := contact.depth - slop
		if pen <= 0.0:
			continue
		var corr := pen / inv_sum * correction
		contact.a.x -= corr * contact.nx * contact.a.inv_mass
		contact.a.y -= corr * contact.ny * contact.a.inv_mass
		contact.b.x += corr * contact.nx * contact.b.inv_mass
		contact.b.y += corr * contact.ny * contact.b.inv_mass

	# --- 记录撞击事件与接触计数 ---
	impacts = []
	for contact in contacts:
		contact.a.contacts += 1
		contact.b.contacts += 1
		if contact.impact > 0.0:
			if contact.impact > contact.a.impact_speed:
				contact.a.impact_speed = contact.impact
			if contact.impact > contact.b.impact_speed:
				contact.b.impact_speed = contact.impact
			impacts.append(
				Impact.new(
					contact.a,
					contact.b,
					contact.impact,
					(contact.a.x + contact.b.x) / 2.0,
					(contact.a.y + contact.b.y) / 2.0,
					contact.nx,
					contact.ny
				)
			)


## 静息阻尼：让堆叠体尽快稳定下来，避免永久抖动。
func settle() -> void:
	for body in bodies:
		if body.is_static:
			continue
		if body.contacts > 0:
			var sp := body.speed()
			if sp < 26.0:
				body.vx *= 0.55
				body.vy *= 0.55
			if sp < 3.2:
				body.vx = 0.0
				body.vy = 0.0


## 推进一个固定步长（秒）。
func step(dt: float) -> void:
	# 重置每步统计
	for body in bodies:
		body.contacts = 0
		body.impact_speed = 0.0

	# 1. 积分速度
	for body in bodies:
		if body.is_static:
			continue
		body.vy += gravity * dt

	# 2. 积分位置
	for body in bodies:
		if body.is_static:
			continue
		body.x += body.vx * dt
		body.y += body.vy * dt

	# 3. 碰撞检测与求解
	detect()
	solve()
	settle()

	# 4. 清理被移除的刚体
	sweep()


# ============================================================ 查询辅助

## 判断某点（含半径）是否与任何刚体重叠 —— 用于轨迹预测。
func overlaps_point(px: float, py: float, pad: float, ignore: C1958Body = null) -> C1958Body:
	for body in bodies:
		if body == ignore or body.removed:
			continue
		if body.contains_point(px, py, pad):
			return body
	return null


## 找出一段线段上最先命中的刚体（简单等距采样）。
## 返回 {body, x, y, t}，未命中返回空字典。
func sample_hit(
	x0: float,
	y0: float,
	x1: float,
	y1: float,
	pad: float,
	ignore: C1958Body = null,
	steps: int = 24
) -> Dictionary:
	var safe_steps := maxi(1, steps)
	for s in range(1, safe_steps + 1):
		var t := float(s) / float(safe_steps)
		var px := x0 + (x1 - x0) * t
		var py := y0 + (y1 - y0) * t
		var hit := overlaps_point(px, py, pad, ignore)
		if hit != null:
			return {"body": hit, "x": px, "y": py, "t": t}
	return {}
