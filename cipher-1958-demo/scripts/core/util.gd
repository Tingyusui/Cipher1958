# 《密信·1958》Godot 原型 —— 通用工具层
#
# 由 h5-demo/js/core/util.js 迁移而来，与 H5 保持同一套算法与常量。
# 本文件是纯逻辑层：不继承 Node、不引用 autoload、不依赖场景树，
# 因此可以被 tools/godot-check.sh 单独静态检查，也可在无渲染环境下跑确定性测试。
#
# 与 H5 的差异（有意为之）：
#   - canvasFont() 属于 DOM 取样式，Godot 端由主题（ui/theme.tres）承担，不迁移；
#   - now() 由 Godot 的 Time / 帧时间提供，不迁移；
#   - 事件总线改用 Godot 原生 Signal：载荷类型在信号声明处集中标注，替代 H5 的字符串事件名。
class_name C1958Util
extends RefCounted

## 物理与语义上视为「零」的阈值，与 H5 `Physics.EPS` 同值。
const EPS := 1e-6

## 2³² 。GDScript 的 int 是 64 位，必须显式回绕才能与 H5 的 32 位整数运算逐位一致。
##
## 注意：**不要**用 `& 0xffffffff` 当掩码 —— GDScript 里 `0xffffffff` 是 64 位字面量
## （值 4294967295，按位取反为 0），与它做 `&` 等于原样返回，状态会无界增长。
## 统一改用 `% U32_MOD`，它对正数就是 32 位回绕。
const U32_MOD := 0x100000000


# ============================================================ 数学

static func clampf_math(value: float, min_value: float, max_value: float) -> float:
	return min_value if value < min_value else (max_value if value > max_value else value)


static func lerp_math(from_value: float, to_value: float, weight: float) -> float:
	return from_value + (to_value - from_value) * weight


## 经典 smoothstep：输入先夹到 0~1，再做 3t² - 2t³ 缓动。
static func smoothstep(weight: float) -> float:
	var t := clampf_math(weight, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## 平方距离（省一次开方，用于比较）。
static func dist2(ax: float, ay: float, bx: float, by: float) -> float:
	var dx := bx - ax
	var dy := by - ay
	return dx * dx + dy * dy


static func dist(ax: float, ay: float, bx: float, by: float) -> float:
	return sqrt(dist2(ax, ay, bx, by))


static func to_rad(deg: float) -> float:
	return deg * PI / 180.0


static func to_deg(rad: float) -> float:
	return rad * 180.0 / PI


## 把向量限制在最大长度内。返回 Vector2，语义同 H5 的 {x, y}。
static func clamp_length(x: float, y: float, max_len: float) -> Vector2:
	var length := sqrt(x * x + y * y)
	if length <= max_len or length == 0.0:
		return Vector2(x, y)
	var k := max_len / length
	return Vector2(x * k, y * k)


# ============================================================ 矩形

## 两个以左上角 + 宽高描述的矩形是否重叠（半开区间，贴合不算重叠）。
static func rects_overlap(a: Rect2, b: Rect2) -> bool:
	return (
		a.position.x < b.position.x + b.size.x
		and a.position.x + a.size.x > b.position.x
		and a.position.y < b.position.y + b.size.y
		and a.position.y + a.size.y > b.position.y
	)


static func point_in_rect(px: float, py: float, rect: Rect2) -> bool:
	return (
		px >= rect.position.x
		and px <= rect.position.x + rect.size.x
		and py >= rect.position.y
		and py <= rect.position.y + rect.size.y
	)


# ============================================================ 确定性随机（mulberry32）

## 与 H5 `Util.createRng` 逐位一致的确定性伪随机源，便于回放与离线测试。
## 已用同一组种子在 Node 与 Godot 下逐值比对：19581016 / 7 两组序列完全相同。
##
## H5 用的是有符号 32 位整数运算（`| 0`）加 `>>> 0` 取无符号；GDScript 的 int 是 64 位，
## 因此每次乘法之后的中间积都可能超过 32 位，必须回绕。这里统一用 `_wrap`：
## 先把两个操作数都归到 32 位无符号域，再对 2³² 取模 —— 对正数而言，
## 结果与 JavaScript 的 `Math.imul(...) >>> 0` 等价。
class Mulberry32:
	extends RefCounted

	var _state: int

	func _init(seed_value: int = 0) -> void:
		reseed(seed_value)

	## 回绕到 32 位无符号域。
	static func _wrap(value: int) -> int:
		return value % C1958Util.U32_MOD

	## 32 位无符号乘法：等价于 JavaScript 的 `Math.imul(x, y) >>> 0`。
	static func _mul32(x: int, y: int) -> int:
		return _wrap(_wrap(x) * _wrap(y))

	## 返回 [0, 1) 区间的下一个随机数。
	func next_float() -> float:
		_state = _wrap(_state + 0x6D2B79F5)
		var t: int = _state
		t = _mul32(t ^ (t >> 15), t | 1)
		t = _wrap(t + _mul32(t ^ (t >> 7), t | 61))
		t = t ^ (t >> 14)
		return float(t) / 4294967296.0

	## 重置为新的种子。
	func reseed(seed_value: int) -> void:
		_state = _wrap(seed_value)
		if _state == 0:
			_state = 0x9e3779b9


## 在 [min_value, max_value) 区间取值。
static func rand_range(rng: Mulberry32, min_value: float, max_value: float) -> float:
	return min_value + rng.next_float() * (max_value - min_value)


## 从数组里等概率取一个元素；空数组返回 null。
static func pick(rng: Mulberry32, values: Array) -> Variant:
	if values.is_empty():
		return null
	var index := int(floor(rng.next_float() * float(values.size()))) % values.size()
	return values[index]


# ============================================================ 其他

## 0 -> "0"，12345 -> "12,345"（与 H5 的 formatNumber 一致）。
static func format_number(value: float) -> String:
	var digits := str(int(round(value)))
	var negative := digits.begins_with("-")
	if negative:
		digits = digits.substr(1)

	var groups := PackedStringArray()
	var end := digits.length()
	while end > 0:
		var start := maxi(0, end - 3)
		groups.append(digits.substr(start, end - start))
		end = start
	groups.reverse()
	return ("-" if negative else "") + ",".join(groups)


## 深拷贝纯数据（字典 / 数组 / 标量）。关卡定义等静态数据在装载时复制一份，
## 避免运行时被就地改写后污染关卡表 —— 对应 H5 的 Util.clone。
static func deep_copy(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in (value as Dictionary).keys():
			out[key] = deep_copy((value as Dictionary)[key])
		return out
	if value is Array:
		var arr := []
		for item: Variant in (value as Array):
			arr.append(deep_copy(item))
		return arr
	return value


# ============================================================ 事件总线

## H5 的 `Util.EventBus` 在 Godot 侧换成原生 Signal：类型明确、可被编辑器识别，
## 也不需要自己维护回调表。
##
## 用法：
##   var sim := C1958Simulation.new(level)
##   sim.launched.connect(_on_launched)
class EventBus:
	extends RefCounted

	## 关卡装载完成、状态已归零。
	signal reset(owner: Variant)
	## 成功发射一发。payload = {vx, vy, power, angle}
	signal launched(payload: Dictionary)
	## 命中达到播报阈值。payload = {speed, x, y, a, b, hasProjectile}
	signal impacted(payload: Dictionary)
	## 构件被摧毁。payload 见 C1958Simulation._emit_destroyed
	signal destroyed(payload: Dictionary)
	## 得分变化。payload = {score, delta}
	signal score_changed(payload: Dictionary)
	## 投射物飞出边界被回收。
	signal projectile_gone(payload: Dictionary)
	## 一发结算完成。payload 见 C1958Simulation.end_shot
	signal shot_ended(payload: Dictionary)
	## 胜负结算。payload = result 快照
	signal won(result: Dictionary)
	signal lost(result: Dictionary)
