# 《密信·1958》Godot 原型 —— 主界面（定稿摄影稿）
#
# 视觉以 assets/art/menu_desk_clean.png 为准：由定稿摄影稿拆出，信封位置留空（待美术补齐）；
# 信封是独立图层 envelope_p1_crop.png，按抬升架起点姿态摆在桌面上，其余道具仍烘焙在背景里。
#
# 交互入口由三个贴合轮廓的 Area2D 热区承担（scripts/ui/menu_hotspot.gd）：
#   · 信封 = 开始游戏逻辑的唯一入口（M-5 全通关时只提示，不跳转）；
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


func _ready() -> void:
	get_tree().paused = false
	# 静止态信封 = 抬升架起点的同一姿态，点击时两层像素级重合
	var rig_rest := Transform2D(LIFT_START_ROT, Vector2.ONE * LIFT_START_SCALE, 0.0, LIFT_START_POS)
	var crop_rest := Transform2D(P1_CROP_ROT, Vector2.ONE * P1_CROP_SCALE, 0.0, P1_CROP_POS)
	envelope_art.transform = rig_rest * crop_rest
	envelope.hint = "密信已全部送达" if Save.all_delivered() else "拾起这封信"
	briefcase.hint = "翻看已归档的密信" if Save.cleared_count() > 0 else "档案尚未归档"
	envelope.activated.connect(_on_envelope)
	briefcase.activated.connect(_on_briefcase)
	gear.activated.connect(_on_gear)
	toast.modulate.a = 0.0
	queue_redraw()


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

func _on_envelope() -> void:
	if _transitioning:
		return
	if Save.all_delivered():
		show_toast("密信已全部送达")
		return
	Sfx.open()
	Sfx.paper()
	await _lift_envelope()
	_detach_lift_layer()
	Game.open_envelope()


## 信封浮起：直接抬起 P1 摄影稿里裁出来的信封，起点与桌面原位重合（轮廓按 P2 反算，
## 底部桌面残片以纸色修补）；同一段轨迹上把 P2 信封裁片的不透明度从 0 升到 1，
## 用叠化完成光源与清晰度切换；P2 背景在最后 0.16s 淡入，落定帧与 P2 场景一致。
func _lift_envelope() -> void:
	_transitioning = true
	_lock_hotspots()
	var parallax := world.position
	# 独立信封层与抬升架 P1 裁片同姿态，隐藏的一帧由裁片原样接管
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

	var p1crop := Sprite2D.new()
	p1crop.name = "EnvelopeP1"
	p1crop.texture = ENVELOPE_P1
	p1crop.position = P1_CROP_POS
	p1crop.scale = Vector2.ONE * P1_CROP_SCALE
	p1crop.rotation = P1_CROP_ROT
	rig.add_child(p1crop)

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


func _lock_hotspots() -> void:
	for prop: C1958MenuHotspot in [envelope, briefcase, gear]:
		prop.enabled = false
		prop.hovered = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


## 镜头向道具推近：缩放以道具为中心（World 位置按焦点反向补偿），结束后再切场景。
func _push_in(focus: Vector2) -> void:
	_transitioning = true
	_lock_hotspots()
	var tween := create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(world, "scale", Vector2.ONE * PUSH_SCALE, PUSH_TIME)
	tween.tween_property(world, "position", focus * (1.0 - PUSH_SCALE), PUSH_TIME)
	await tween.finished


func _on_briefcase() -> void:
	if _transitioning:
		return
	Sfx.open()
	await _push_in(briefcase.position)
	Game.goto("archive")


func _on_gear() -> void:
	if _transitioning:
		return
	_transitioning = true
	_lock_hotspots()
	Sfx.click()
	Game.open_settings()


func show_toast(text: String) -> void:
	toast.text = text
	_toast_timer = 2.6
	toast.modulate.a = 1.0
