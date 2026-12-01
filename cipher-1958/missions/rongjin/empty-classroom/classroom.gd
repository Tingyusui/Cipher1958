extends Node2D
# 空教室（2020）：时钟推进与四根线的接线状态。

const SIZE := Vector2(1280, 720)
const START_MINUTES := 7 * 60 + 46
const BELL_MINUTES := 8 * 60
const SECONDS_PER_MINUTE := 6.0
const CABLE_TYPES := ["power", "net", "usb", "audio"]

var minutes := float(START_MINUTES)
var running := true
var connected: Dictionary = {}
var _events: Array[Dictionary] = []


func advance(delta: float) -> void:
	if not running:
		return
	minutes += delta / SECONDS_PER_MINUTE
	if minutes >= float(BELL_MINUTES):
		minutes = float(BELL_MINUTES)
		running = false
		_events.append({"time_up": true})


func connect_cable(cable: String) -> bool:
	if not CABLE_TYPES.has(cable) or connected.has(cable):
		return false
	connected[cable] = true
	return true


func cable_connected(cable: String) -> bool:
	return connected.has(cable)


func all_connected() -> bool:
	return connected.size() == CABLE_TYPES.size()


func missing() -> Array[String]:
	var result: Array[String] = []
	for cable in CABLE_TYPES:
		if not connected.has(cable):
			result.append(str(cable))
	return result


func snap_to_bell() -> void:
	minutes = float(BELL_MINUTES)
	running = false


func take_events() -> Array[Dictionary]:
	var events := _events
	_events = []
	return events


static func clock_text(value: float) -> String:
	var total := int(roundf(value))
	return "%02d:%02d" % [total / 60, total % 60]
