# 《密信·1958》Godot 原型 —— 主界面（定稿摄影稿）
#
# 视觉以 assets/art/menu_desk_clean.png 为准：由定稿摄影稿拆出，信封位置留空（待美术补齐）；
# 信封是独立图层 envelope_p1_crop.png，按抬升架起点姿态摆在桌面上，其余道具仍烘焙在背景里。
#
# 书桌上的大信封、包和齿轮使用贴合轮廓的热区，支线小信封随邀请信到达：
#   · 各信封只投递自己的下一封（M-5 送完只提示，不跳转）；
#   · 公文包 = 档案入口（M-6 无归档也允许进入）；
#   · 齿轮 = 设置入口。
# 指针移动时整个 World（美术 + 热区）做几像素的镜头平移，保留 M-1 的空间感；
# 点公文包时镜头以道具为中心推近再切场景；点信封时独立信封层与抬升架里的 P1 裁片
# 无缝交接、抬升成 P2 特写，抬起途中用 P2 信封裁片的不透明度完成切换，是一段连续镜头（PDF 手稿 P1 → P2）。
extends Node2D

const ROOM_SIZE := Vector2(1280, 720)
const PARALLAX := Vector2(3.0, 2.0)
const PUSH_SCALE := 1.12
const PUSH_TIME := 0.30

# 浮起起点 = P1 烘焙信封在画面里的位置；终点 = P2 摄影稿的 cover 变换。
# 起止都按美术实测反算，切换场景时两帧画面重合，看不出剪辑点。
const LIFT_START_POS := Vector2(409.703, 369.656)
const LIFT_START_SCALE := 0.40602
const LIFT_START_ROT := -0.05823
const LIFT_END_POS := Vector2(640.0, 360.0)
const LIFT_END_SCALE := 5.0 / 7.0
const LIFT_TIME := 0.66

# 抬升架内部坐标以 P2 摄影稿中心 (896,512) 为原点：两张裁片在架内已经对齐到
# 同一个信封位置，抬升架整体走 LIFT_START → P2 cover 这条路，裁片边缘全程不会错位。
# P1 裁片的摆位 = 「把 P2 信封按 LIFT_START 放到桌面」这步变换的逆变换。
const P1_CROP_POS := Vector2(38.448, 18.069)
const P1_CROP_SCALE := 1.75924
const P1_CROP_ROT := 0.05823
const P2_CROP_POS := Vector2(40.0, 17.0)

const ENVELOPE_ART := preload("res://assets/art/envelope_closeup.png")
const ENVELOPE_P1 := preload("res://assets/art/envelope_p1_crop.png")
const ENVELOPE_P2 := preload("res://assets/art/envelope_p2_crop.png")
const SideEnvelope := preload("res://scripts/ui/side_envelope.gd")
const INVITATION := preload("res://scenes/menu/invitation.tscn")

@onready var world: Node2D = $World
@onready var backdrop: Node2D = $World/Backdrop
@onready var envelope_art: Sprite2D = $World/EnvelopeArt
@onready var envelope: C1958MenuHotspot = $World/Envelope
@onready var briefcase: C1958MenuHotspot = $World/Briefcase
@onready var gear: C1958MenuHotspot = $World/Gear
@onready var toast: Label = %Toast

var _pointer := Vector2(0.5, 0.5)
var _toast_timer := 0.0
var _transitioning := false
var _invitation: Control
var _side_letters: Array[SideEnvelope] = []


func _ready() -> void:
	get_tree().paused = false
	# 静止态信封 = 抬升架起点的同一姿态，点击时两层像素级重合
	var rig_rest := Transform2D(LIFT_START_ROT, Vector2.ONE * LIFT_START_SCALE, 0.0, LIFT_START_POS)
	var crop_rest := Transform2D(P1_CROP_ROT, Vector2.ONE * P1_CROP_SCALE, 0.0, P1_CROP_POS)
	envelope_art.transform = rig_rest * crop_rest
	envelope.hint = "拾起这封信" if Save.queue_head() else "校史密信已送达"
	if not Save.queue_head():
		$World/Delivered.show()
	briefcase.hint = "翻看档案与勋章" if Save.cleared_count() > 0 else "档案尚未归档"
	envelope.activated.connect(_on_envelope)
	briefcase.activated.connect(_on_briefcase)
	gear.activated.connect(_on_gear)
	toast.modulate.a = 0.0
	for route: String in C1958Missions.SIDE_ROUTES:
		if Save.route_available(route) and route in Save.data.invitations:
			_add_side_letter(route)
	_show_invitation()
	queue_redraw()


func _add_side_letter(route: String) -> BaseButton:
	var letter := SideEnvelope.new()
	letter.setup(route, Save.queue_head(route))
	letter.pressed.connect(_on_envelope.bind(route))
	world.add_child(letter)
	_side_letters.append(letter)
	return letter


## 旧档可能同时待收两封。逐封收好后才在桌上留下相应的小信封。
func _show_invitation() -> void:
	var route := Save.pending_invitation()
	if route.is_empty():
		return
	_lock_hotspots(true)
	var info: Dictionary = SideEnvelope.LETTERS[route]
	_invitation = INVITATION.instantiate()
	_invitation.get_node("Paper/Title").text = info.title
	_invitation.get_node("Paper/Title").add_theme_color_override("font_color", info.ink)
	_invitation.get_node("Paper/Body").text = info.body
	_invitation.get_node("Paper/Signature").text = info.signature
	_invitation.get_node("Accept").pressed.connect(_accept_invitation)
	_invitation.modulate.a = 0.0
	$Ui.add_child(_invitation)
	Sfx.paper()
	create_tween().tween_property(_invitation, "modulate:a", 1.0, 0.28)


func _accept_invitation() -> void:
	if _transitioning or not _invitation:
		return
	_transitioning = true
	var route := Save.pending_invitation()
	Save.accept_invitation(route)
	Sfx.paper()
	var letter := _add_side_letter(route)
	letter.disabled = true
	var fade := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	fade.tween_property(_invitation, "modulate:a", 0.0, 0.24)
	fade.tween_property(letter, "position", letter.position, 0.4).from(letter.position + Vector2(20, -58))
	await fade.finished
	_invitation.free()
	_invitation = null
	_transitioning = false
	_lock_hotspots(false)
	_show_invitation()


func _unhandled_input(event: InputEvent) -> void:
	if _invitation and not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_accept_invitation()


func _process(delta: float) -> void:
	if not _transitioning:
		var want := (_pointer - Vector2(0.5, 0.5)) * 2.0
		world.position = world.position.lerp(want * PARALLAX, clampf(delta * 4.0, 0.0, 1.0))

	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast.modulate.a = clampf(minf(_toast_timer, 0.35) / 0.35, 0.0, 1.0)


func _draw() -> void:
	# 摄影稿边缘本身就是暗角，视差/缩放露出的缝隙用同色黑画框兜住
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("0b0704"))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pointer = Vector2(
			clampf(motion.position.x / ROOM_SIZE.x, 0.0, 1.0),
			clampf(motion.position.y / ROOM_SIZE.y, 0.0, 1.0)
		)


# ============================================================ 交互

func _on_envelope(route: String = C1958Missions.MAIN) -> void:
	if _transitioning or _invitation:
		return
	if Save.queue_head(route) == 0:
		var title: String = "校史密信" if route == C1958Missions.MAIN else SideEnvelope.LETTERS[route].title
		show_toast("密信已全部送达" if Save.all_delivered() else title + "已送达")
		return
	Sfx.open()
	Sfx.paper()
	var side := world.get_node_or_null(route) as BaseButton
	await _lift_envelope(side)
	_detach_lift_layer()
	Game.open_envelope(route)


## 信封浮起：直接抬起 P1 摄影稿里裁出来的信封，起点与桌面原位重合（轮廓按 P2 反算，
## 底部桌面残片以纸色修补）；同一段轨迹上把 P2 信封裁片的不透明度从 0 升到 1，
## 用叠化完成光源与清晰度切换；P2 背景在最后 0.16s 淡入，落定帧与 P2 场景一致。
func _lift_envelope(side: BaseButton = null) -> void:
	_transitioning = true
	_lock_hotspots(true)
	var parallax := world.position
	# 独立信封层与抬升架 P1 裁片同姿态，隐藏的一帧由裁片原样接管
	if side == null:
		envelope_art.visible = false
	var layer := CanvasLayer.new()
	layer.name = "EnvelopeLift"
	layer.layer = 90
	add_child(layer)

	# P2 整幅摄影稿垫在信封下面，只在镜头快落定时淡入
	var p2plate := Sprite2D.new()
	p2plate.name = "BackdropP2"
	p2plate.texture = ENVELOPE_ART
	p2plate.position = LIFT_END_POS
	p2plate.scale = Vector2.ONE * LIFT_END_SCALE
	p2plate.modulate.a = 0.0
	layer.add_child(p2plate)

	# 抬升架：起点对齐桌面上的独立信封层，终点对齐 P2 摄影稿
	var rig := Node2D.new()
	rig.name = "EnvelopeRig"
	rig.position = LIFT_START_POS + parallax
	rig.scale = Vector2.ONE * LIFT_START_SCALE
	rig.rotation = LIFT_START_ROT
	layer.add_child(rig)

	var p1crop: CanvasItem
	if side == null:
		var crop := Sprite2D.new()
		crop.name = "EnvelopeP1"
		crop.texture = ENVELOPE_P1
		crop.position = P1_CROP_POS
		crop.scale = Vector2.ONE * P1_CROP_SCALE
		crop.rotation = P1_CROP_ROT
		rig.add_child(crop)
		p1crop = crop
	else:
		# 小信封从自己的桌面位置翻到封口面，沿用主信封的特写与拆封。
		rig.position = side.global_position + side.pivot_offset
		rig.rotation = side.rotation
		rig.scale = side.scale * (side.size.x / ENVELOPE_P2.get_width())
		# 切场景后这层才淡出。按钮即使 disabled 且透明，仍可能拦截下一次点击。
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.reparent(rig, false)
		side.position = -side.pivot_offset
		side.rotation = 0.0
		side.scale /= rig.scale
		p1crop = side

	var p2crop := Sprite2D.new()
	p2crop.name = "EnvelopeP2"
	p2crop.texture = ENVELOPE_P2
	p2crop.position = P2_CROP_POS
	p2crop.modulate.a = 0.0
	rig.add_child(p2crop)

	var tween := create_tween().set_parallel()
	tween.tween_property(rig, "position", LIFT_END_POS, LIFT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rig, "scale", Vector2.ONE * LIFT_END_SCALE, LIFT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rig, "rotation", 0.0, LIFT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(p2crop, "modulate:a", 1.0, 0.42) \
			.set_delay(0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# P2 裁片接管后让 P1 裁片退场，避免桌面材质/暗部继续跟着信封走
	tween.tween_property(p1crop, "modulate:a", 0.0, 0.14) \
			.set_delay(0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(p2plate, "modulate:a", 1.0, 0.16) \
			.set_delay(LIFT_TIME - 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


## 切场景的那一帧旧场景已释放、新场景还没画出来，会把视口底色闪出来；
## 把落定画面交给根节点多留几帧，等 P2 画稳后再淡出，剪辑点就看不见了。
func _detach_lift_layer() -> void:
	var layer := get_node_or_null("EnvelopeLift")
	if layer == null:
		return
	layer.reparent(get_tree().root)
	var backdrop := layer.get_node("BackdropP2") as Sprite2D
	var rig := layer.get_node("EnvelopeRig") as Node2D
	var pieces: Array[CanvasItem] = [backdrop]
	for child in rig.get_children():
		var sprite := child as Sprite2D
		if sprite != null:
			pieces.append(sprite)
	var fade := layer.create_tween()
	fade.tween_interval(0.10)
	var crossfade := fade.set_parallel()
	for piece in pieces:
		crossfade.tween_property(piece, "modulate:a", 0.0, 0.18) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	crossfade.chain().tween_callback(layer.queue_free)


func _lock_hotspots(locked: bool) -> void:
	for prop: C1958MenuHotspot in [envelope, briefcase, gear]:
		prop.enabled = not locked
		prop.hovered = false
	for letter in _side_letters:
		letter.lock(locked)
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


## 镜头向道具推近：缩放以道具为中心（World 位置按焦点反向补偿），结束后再切场景。
func _push_in(focus: Vector2) -> void:
	_transitioning = true
	_lock_hotspots(true)
	var tween := create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(world, "scale", Vector2.ONE * PUSH_SCALE, PUSH_TIME)
	tween.tween_property(world, "position", focus * (1.0 - PUSH_SCALE), PUSH_TIME)
	await tween.finished


func _on_briefcase() -> void:
	if _transitioning or _invitation:
		return
	Sfx.open()
	await _push_in(briefcase.position)
	Game.goto("archive")


func _on_gear() -> void:
	if _transitioning or _invitation:
		return
	_transitioning = true
	_lock_hotspots(true)
	Sfx.click()
	Game.open_settings()


func show_toast(text: String) -> void:
	toast.text = text
	_toast_timer = 2.6
	toast.modulate.a = 1.0
