# 《密信·1958》—— 黑风口镜头导演
extends Camera2D

const Constants := preload("constants.gd")

enum Mode { OVERVIEW, PANNING, FOLLOWING, AT_SLING }

var mode := Mode.OVERVIEW

var _follow: Node2D = null
var _transition: Tween = null


func _ready() -> void:
	limit_left = 0
	limit_top = 0
	limit_right = roundi(Constants.WORLD_WIDTH)
	limit_bottom = roundi(Constants.WORLD.y)
	position = Constants.OVERVIEW_CAMERA
	make_current()


func play_intro() -> void:
	_follow = null
	mode = Mode.OVERVIEW
	position = Constants.OVERVIEW_CAMERA
	await get_tree().create_timer(Constants.INTRO_HOLD, false).timeout
	await _pan_to(Constants.SLING_CAMERA, Constants.INTRO_PAN_TIME)
	mode = Mode.AT_SLING


func follow_projectile(projectile: Node2D) -> void:
	if not is_instance_valid(projectile):
		return
	_kill_transition()
	_follow = projectile
	mode = Mode.FOLLOWING


func return_to_sling() -> void:
	_follow = null
	await _pan_to(Constants.SLING_CAMERA, Constants.CAMERA_RETURN_TIME)
	mode = Mode.AT_SLING


func _process(delta: float) -> void:
	if mode != Mode.FOLLOWING:
		return
	if not is_instance_valid(_follow):
		_follow = null
		return
	var half_width := Constants.WORLD.x * 0.5
	var look_ahead := 0.0
	if _follow is RigidBody2D:
		look_ahead = (_follow as RigidBody2D).linear_velocity.x * 0.08
	var desired := clampf(
		_follow.global_position.x + look_ahead,
		half_width,
		Constants.WORLD_WIDTH - half_width
	)
	position.x = lerpf(position.x, desired, 1.0 - exp(-Constants.CAMERA_FOLLOW_SPEED * delta))
	position.y = Constants.SLING_CAMERA.y


func _pan_to(target: Vector2, seconds: float) -> void:
	_kill_transition()
	mode = Mode.PANNING
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(self, "position", target, seconds)
	await _transition.finished


func _kill_transition() -> void:
	if is_instance_valid(_transition):
		_transition.kill()
	_transition = null