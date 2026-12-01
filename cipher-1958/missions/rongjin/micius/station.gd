extends Node2D

# 2016 兴隆站：卫星过境、红/绿信标对准与链路锁定。
# 和 1989 的确定性光线不同，这一关的难点是移动目标：星沿固定弧线过境，
# 红信标本帧指向与星方向的夹角在容差内，对准度才累积。

const SIZE := Vector2(1280, 720)
const PIVOT := Vector2(640, 560)
const PASSES := 5
const PASS_TIME := 16.0
const LOCK_TIME := 5.0
const TOLERANCE := 0.055
const PATH_START := Vector2(900, 150)
const PATH_C1 := Vector2(700, 110)
const PATH_C2 := Vector2(520, 260)
const PATH_END := Vector2(400, 312)

var passes_left := PASSES
var pass_active := false
var pass_timer := 0.0
var satellite_visible := false
var satellite_position := Vector2.ZERO
var lock := 0.0
var beam_on := false
var beam_direction := Vector2.UP
var aligned := false
var link_established := false

var _events: Array[Dictionary] = []


func start_pass() -> void:
	pass_active = true
	pass_timer = 0.0
	satellite_visible = true
	satellite_position = PATH_START
	_events.append({"pass_start": true})


func aim(direction: Vector2) -> void:
	if direction.length() < 0.001:
		return
	beam_on = true
	beam_direction = direction.normalized()


func stop_beam() -> void:
	beam_on = false
	aligned = false


func advance(delta: float) -> void:
	if not pass_active or link_established:
		return
	pass_timer += delta
	var t := clampf(pass_timer / PASS_TIME, 0.0, 1.0)
	satellite_position = path_point(t)
	if t >= 1.0:
		pass_active = false
		satellite_visible = false
		_events.append({"pass_missed": true})
		return
	aligned = false
	if beam_on:
		var to_satellite := (satellite_position - PIVOT).normalized()
		aligned = absf(beam_direction.angle_to(to_satellite)) <= TOLERANCE
		if aligned:
			lock = minf(1.0, lock + delta / LOCK_TIME)
			if lock >= 1.0:
				link_established = true
				pass_active = false
				_events.append({"locked": true})
		else:
			lock = maxf(0.0, lock - delta * 0.35 / LOCK_TIME)


func take_events() -> Array[Dictionary]:
	var events := _events
	_events = []
	return events


func path_point(t: float) -> Vector2:
	var u := 1.0 - t
	return PATH_START * (u * u * u) + PATH_C1 * (3.0 * u * u * t) \
		+ PATH_C2 * (3.0 * u * t * t) + PATH_END * (t * t * t)
