## 微观连锁演出的碰撞与画面。
extends Node2D

signal nucleus_split(total: int)
signal climax_reached

const BACKDROP := preload("atomic-interior.png")
const COPPER_BEAD := preload("res://assets/art/qp0901/copper_bead.png")
const SLATE_BEAD := preload("res://assets/art/qp0901/slate_bead.png")
const FIELD_SIZE := Vector2(1280, 720)
const SOURCE := Vector2(148, 356)
const FLASH_AT := 16
const HIT_RADIUS := 23.0
const FLIGHT_SPEED := 255.0
const BURST_TIME := 0.83
const NEUTRON_LIGHT := Color("ffe0a2")
const SEED_LIGHT := Color("ffeccf")
const NUCLEUS_SITES := [
	Vector2(326, 358), Vector2(383, 207), Vector2(370, 500), Vector2(509, 393),
	Vector2(515, 266), Vector2(506, 563), Vector2(592, 151), Vector2(627, 485),
	Vector2(668, 222), Vector2(657, 607), Vector2(664, 348), Vector2(789, 272),
	Vector2(765, 543), Vector2(789, 408), Vector2(834, 158), Vector2(861, 482),
	Vector2(917, 329), Vector2(931, 595), Vector2(975, 212), Vector2(1023, 407),
	Vector2(1059, 543), Vector2(1083, 294), Vector2(1146, 165), Vector2(1159, 454),
]
const CLUSTER := [
	Vector2(-9, -10), Vector2(4, -11), Vector2(13, -1), Vector2(9, 11),
	Vector2(-4, 12), Vector2(-14, 3), Vector2.ZERO,
]


class Nucleus:
	var anchor: Vector2
	var position: Vector2
	var phase: float
	var split := false
	var claimed := false

	func _init(site: Vector2, index: int) -> void:
		anchor = site
		position = site
		phase = float(index) * 2.39996


class Neutron:
	var position: Vector2
	var direction: Vector2
	var target: Nucleus
	var is_seed: bool
	var free_time := 0.0

	func _init(at: Vector2, heading: Vector2, destination: Nucleus, seed: bool) -> void:
		position = at
		direction = heading
		target = destination
		is_seed = seed


class Burst:
	var position: Vector2
	var axis: Vector2
	var elapsed := 0.0

	func _init(at: Vector2, heading: Vector2) -> void:
		position = at
		axis = heading.orthogonal()


var split_total := 0
var _injected := false
var _age := 0.0
var _nuclei: Array[Nucleus] = []
var _neutrons: Array[Neutron] = []
var _bursts: Array[Burst] = []
var _glow_texture: GradientTexture2D


func _ready() -> void:
	for i in NUCLEUS_SITES.size():
		_nuclei.append(Nucleus.new(NUCLEUS_SITES[i], i))
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	_glow_texture = GradientTexture2D.new()
	_glow_texture.fill = GradientTexture2D.FILL_RADIAL
	_glow_texture.fill_from = Vector2(0.5, 0.5)
	_glow_texture.fill_to = Vector2(1.0, 0.5)
	_glow_texture.gradient = falloff
	get_viewport().size_changed.connect(_fit_field)
	_fit_field()


func _fit_field() -> void:
	var viewport_size := get_viewport_rect().size
	var factor := minf(viewport_size.x / FIELD_SIZE.x, viewport_size.y / FIELD_SIZE.y)
	scale = Vector2.ONE * factor
	position = (viewport_size - FIELD_SIZE * factor) * 0.5
	queue_redraw()


func source_contains(screen_point: Vector2) -> bool:
	var field_point := get_global_transform_with_canvas().affine_inverse() * screen_point
	return field_point.distance_squared_to(SOURCE) <= 52.0 * 52.0


func inject() -> void:
	if _injected:
		return
	_injected = true
	_neutrons.append(_new_neutron(SOURCE, Vector2.RIGHT, true))


func _physics_process(delta: float) -> void:
	_age += delta
	for nucleus in _nuclei:
		if nucleus.split:
			continue
		var wave := _age * 0.91 + nucleus.phase
		nucleus.position = nucleus.anchor + Vector2(sin(wave) * 19.0, cos(wave * 0.82) * 18.0)
	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i].elapsed += delta
		if _bursts[i].elapsed >= BURST_TIME:
			_bursts.remove_at(i)
	if not _neutrons.is_empty():
		_advance_neutrons(delta)
	queue_redraw()


func _new_neutron(at: Vector2, heading: Vector2, seed := false) -> Neutron:
	var target := _claim_target(at, heading)
	return Neutron.new(at, heading, target, seed)


func _claim_target(at: Vector2, heading: Vector2) -> Nucleus:
	var nearest: Nucleus
	var best := INF
	for nucleus in _nuclei:
		if nucleus.split or nucleus.claimed:
			continue
		var offset := nucleus.position - at
		var score := offset.length() + (1.0 - heading.dot(offset.normalized())) * 28.0
		if score < best:
			nearest = nucleus
			best = score
	if nearest != null:
		nearest.claimed = true
	return nearest


func _advance_neutrons(delta: float) -> void:
	var next: Array[Neutron] = []
	for neutron in _neutrons:
		if neutron.target != null and neutron.target.split:
			neutron.target = _claim_target(neutron.position, neutron.direction)
		if neutron.target != null:
			neutron.direction = neutron.position.direction_to(neutron.target.position)
		else:
			neutron.free_time += delta
		var destination := neutron.position + neutron.direction * FLIGHT_SPEED * delta
		var hit := _first_collision(neutron.position, destination)
		if hit != null:
			if neutron.target != null:
				neutron.target.claimed = false
			_split_nucleus(hit, neutron.direction, next)
		elif neutron.free_time < 0.65:
			neutron.position = destination
			next.append(neutron)
	_neutrons = next


func _first_collision(from: Vector2, to: Vector2) -> Nucleus:
	var first: Nucleus
	var earliest := INF
	for nucleus in _nuclei:
		if nucleus.split:
			continue
		if from.distance_squared_to(nucleus.position) <= HIT_RADIUS * HIT_RADIUS:
			return nucleus
		var fraction := Geometry2D.segment_intersects_circle(from, to, nucleus.position, HIT_RADIUS)
		if fraction >= 0.0 and fraction < earliest:
			first = nucleus
			earliest = fraction
	return first


func _split_nucleus(nucleus: Nucleus, heading: Vector2, next: Array[Neutron]) -> void:
	nucleus.split = true
	_bursts.append(Burst.new(nucleus.position, heading))
	next.append(_new_neutron(nucleus.position, heading.rotated(-0.92)))
	next.append(_new_neutron(nucleus.position, heading.rotated(0.92)))
	split_total += 1
	nucleus_split.emit(split_total)
	if split_total == FLASH_AT:
		climax_reached.emit()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size / scale.x
	var factor := maxf(viewport_size.x / BACKDROP.get_width(), viewport_size.y / BACKDROP.get_height())
	var backdrop_size := BACKDROP.get_size() * factor
	draw_texture_rect(BACKDROP, Rect2((FIELD_SIZE - backdrop_size) * 0.5, backdrop_size), false, Color("896c5f"))
	_draw_source()
	for nucleus in _nuclei:
		if not nucleus.split:
			_draw_nucleus(nucleus)
	for burst in _bursts:
		_draw_burst(burst)
	for neutron in _neutrons:
		_draw_neutron(neutron)


func _glow(at: Vector2, radius: float, color: Color) -> void:
	var size := Vector2.ONE * radius
	draw_texture_rect(_glow_texture, Rect2(at - size, size * 2.0), false, color)


func _draw_source() -> void:
	var pulse := 0.8 + sin(_age * 3.2) * 0.2
	var intensity := 0.32 if _injected else pulse
	_glow(SOURCE, 82.0, Color(NEUTRON_LIGHT, intensity * 0.48))
	draw_arc(SOURCE, 45.0, 0.56, TAU - 0.56, 55, Color("a38461"), 2.0, true)
	draw_arc(SOURCE, 33.0, 0.33, TAU - 0.33, 46, Color(NEUTRON_LIGHT, intensity * 0.85), 1.5, true)
	draw_arc(SOURCE, 24.0, 0.48, TAU - 0.48, 38, Color(SEED_LIGHT, intensity * 0.69), 2.0, true)
	if not _injected:
		_glow(SOURCE, 30.0, Color(SEED_LIGHT, pulse * 0.83))
		draw_circle(SOURCE, 6.0, SEED_LIGHT, true, -1.0, true)
		draw_circle(SOURCE, 2.5, Color.WHITE, true, -1.0, true)


func _draw_nucleus(nucleus: Nucleus) -> void:
	var center := nucleus.position
	var strength := 1.0 if nucleus.claimed else 0.52
	_glow(center, 50.0, Color(0.94, 0.47, 0.21, 0.35 * strength))
	draw_circle(center, 22.4, Color("392524"), true, -1.0, true)
	var rotation := nucleus.phase + _age * 0.27
	for i in CLUSTER.size():
		var offset: Vector2 = CLUSTER[i]
		_draw_nucleon(center + offset.rotated(rotation), 8.4, i % 2 == 0)
	draw_arc(center, 23.5, rotation, rotation + 2.5, 20, Color(NEUTRON_LIGHT, strength * 0.57), 1.2, true)


func _draw_nucleon(at: Vector2, radius: float, warm: bool, opacity := 1.0) -> void:
	var texture := COPPER_BEAD if warm else SLATE_BEAD
	var size := Vector2.ONE * radius
	draw_texture_rect(texture, Rect2(at - size, size * 2.0), false, Color(Color.WHITE, opacity))


func _draw_neutron(neutron: Neutron) -> void:
	var at := neutron.position
	var color := SEED_LIGHT if neutron.is_seed else NEUTRON_LIGHT
	var opacity := 1.0 - neutron.free_time / 0.65
	for i in 6:
		var step := float(i)
		var head := at - neutron.direction * step * 9.0
		var tail := head - neutron.direction * 10.0
		draw_line(head, tail, Color(color, opacity * (0.64 - step * 0.10)), 4.2 - step * 0.52, true)
	_glow(at, 22.0 if neutron.is_seed else 17.0, Color(color, 0.81 * opacity))
	draw_circle(at, 5.0 if neutron.is_seed else 3.4, Color(color, opacity), true, -1.0, true)
	draw_circle(at, 2.0, Color(Color.WHITE, opacity), true, -1.0, true)


func _draw_burst(burst: Burst) -> void:
	var t := burst.elapsed / BURST_TIME
	var opacity := 1.0 - t
	_glow(burst.position, 38.0 + t * 112.0, Color(1.0, 0.57, 0.22, opacity * opacity * 0.84))
	draw_arc(burst.position, 20.0 + t * 90.0, 0.0, TAU, 46, Color(NEUTRON_LIGHT, opacity * 0.66), 1.7, true)
	for side in [-1.0, 1.0]:
		var direction := burst.axis * float(side)
		var fragment := burst.position + direction * (10.0 + t * 69.0)
		for i in 3:
			var offset: Vector2 = CLUSTER[i]
			_draw_nucleon(fragment + offset.rotated(t * 2.0 * side) * 0.55, 6.1, i != 1, opacity)
	for i in 8:
		var direction := burst.axis.rotated(i * TAU / 8.0)
		var head := burst.position + direction * (21.0 + t * (63.0 + i * 4.0))
		draw_line(head, head + direction * (9.0 * opacity), Color(NEUTRON_LIGHT, opacity * 0.85), 1.6, true)
