extends Node2D
# 降温（2025）：稀释制冷机的温度推进与热噪事件。

const SIZE := Vector2(1280, 720)
const START_TEMP := 300.0
const TOTAL_DECADES := 4.4771212547
const BASE_COOLDOWN := 42.0
const WINDOW := 66.0
const HEAT_PENALTY := 0.22
const MIN_RATE := 0.12
const SPAWN_EARLY := 4.1
const SPAWN_LATE := 3.1
const ANCHORS := ["flange", "loom", "vacuum", "stage"]

var cooling := true
var progress := 0.0
var window_remaining := WINDOW
var active: Array[String] = []
var _spawn_timer := 2.8
var _events: Array[Dictionary] = []


func advance(delta: float) -> void:
	if not cooling:
		return
	window_remaining = maxf(0.0, window_remaining - delta)
	if window_remaining <= 0.0:
		cooling = false
		active.clear()
		_events.append({"time_out": true})
		return
	progress = minf(1.0, progress + delta / BASE_COOLDOWN * rate())
	if progress >= 1.0:
		cooling = false
		active.clear()
		_events.append({"cold": true})
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = lerpf(SPAWN_EARLY, SPAWN_LATE, progress)
		_spawn()


func rate() -> float:
	return maxf(MIN_RATE, 1.0 - HEAT_PENALTY * float(active.size()))


func _spawn() -> void:
	var free: Array[String] = []
	for anchor in ANCHORS:
		if not active.has(anchor):
			free.append(str(anchor))
	if free.is_empty():
		return
	active.append(free[randi() % free.size()])


func clear_event(anchor: String) -> bool:
	if not active.has(anchor):
		return false
	active.erase(anchor)
	return true


func cold() -> bool:
	return progress >= 1.0 and not cooling


func temperature() -> float:
	return START_TEMP * pow(10.0, -TOTAL_DECADES * progress)


func stage_name() -> String:
	var t := temperature()
	if t > 50.0:
		return "预冷"
	if t > 4.0:
		return "脉管冷头"
	return "稀释单元"


func take_events() -> Array[Dictionary]:
	var events := _events
	_events = []
	return events


static func format_temp(value: float) -> String:
	if value >= 10.0:
		return "%d K" % int(roundf(value))
	if value >= 1.0:
		return "%.1f K" % value
	var millis := value * 1000.0
	if millis >= 100.0:
		return "%d mK" % int(roundf(millis))
	return "%d mK" % maxi(10, int(roundf(millis / 10.0)) * 10)
