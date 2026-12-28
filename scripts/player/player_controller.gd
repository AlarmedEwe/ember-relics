class_name PlayerController
extends CharacterBody3D

signal carry_state_changed(is_carrying: bool)

@export var base_speed: float = 6.0
@export var sprint_speed: float = 9.5
@export var carry_speed_multiplier: float = 0.82
@export var carry_stamina_cost_multiplier: float = 1.4
@export var rotation_speed: float = 12.0
@export var gravity: float = 20.0
@export var torch_min_range: float = 3.5
@export var torch_max_range: float = 11.0
@export var torch_min_energy: float = 0.6
@export var torch_max_energy: float = 2.8

@onready var _stamina: StaminaComponent = $StaminaComponent
@onready var _carry_marker: Marker3D = $CarryMarker
@onready var _torch_light: OmniLight3D = $TorchLight
@onready var _visual_root: Node3D = $VisualRoot
@onready var _footstep_audio: AudioStreamPlayer3D = $FootstepAudio

var _carrying: bool = false
var _controls_enabled: bool = true
var _anim_player: AnimationPlayer = null
var _footstep_timer: float = 0.0

# Alinhado com a câmera isométrica fixa em Y = 45°
const ISO_FORWARD: Vector3 = Vector3(-0.70710677, 0.0, -0.70710677)
const ISO_RIGHT: Vector3 = Vector3(0.70710677, 0.0, -0.70710677)


func _ready() -> void:
	_anim_player = _visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player != null and _anim_player.has_animation(&"Idle"):
		_anim_player.play(&"Idle")
	GameManager.run_finished.connect(_on_run_finished)


func _process(_delta: float) -> void:
	if _torch_light == null:
		return
	var ratio: float = GameManager.get_time_ratio()
	_torch_light.omni_range = lerpf(torch_min_range, torch_max_range, ratio)
	_torch_light.light_energy = lerpf(torch_min_energy, torch_max_energy, ratio)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if not _controls_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_backward", "move_forward")
	var move_dir: Vector3 = (ISO_RIGHT * input_dir.x + ISO_FORWARD * input_dir.y).normalized()

	var is_moving: bool = move_dir.length_squared() > 0.001
	var wants_sprint: bool = Input.is_action_pressed("sprint") and is_moving
	var is_sprinting: bool = false

	if wants_sprint and _stamina.has_stamina():
		var cost_mult: float = carry_stamina_cost_multiplier if _carrying else 1.0
		is_sprinting = _stamina.consume(delta, cost_mult)
	else:
		_stamina.regenerate(delta)

	var current_speed: float = sprint_speed if is_sprinting else base_speed
	if _carrying:
		current_speed *= carry_speed_multiplier

	velocity.x = move_dir.x * current_speed
	velocity.z = move_dir.z * current_speed
	var pre_pos: Vector3 = global_position
	move_and_slide()
	if is_moving and is_on_wall():
		_try_step_up(pre_pos, move_dir * maxf(current_speed * delta, 0.12))

	if is_moving:
		var target_angle: float = atan2(move_dir.x, move_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_angle, clampf(rotation_speed * delta, 0.0, 1.0))

	_update_animation(is_moving, is_sprinting)
	_update_footsteps(delta, is_moving, is_sprinting)


func _try_step_up(pre_pos: Vector3, step_motion: Vector3) -> void:
	const MAX_STEP_HEIGHT: float = 0.35
	var up_xform: Transform3D = Transform3D(global_transform.basis, pre_pos)
	if test_move(up_xform, Vector3.UP * MAX_STEP_HEIGHT):
		return
	up_xform.origin += Vector3.UP * MAX_STEP_HEIGHT
	if test_move(up_xform, step_motion):
		return
	up_xform.origin += step_motion
	var down_col: KinematicCollision3D = KinematicCollision3D.new()
	if test_move(up_xform, Vector3.DOWN * MAX_STEP_HEIGHT, down_col):
		if down_col.get_normal().y >= 0.7:
			global_position = up_xform.origin + down_col.get_travel()


func _update_footsteps(delta: float, is_moving: bool, is_sprinting: bool) -> void:
	if not is_moving or _footstep_audio == null:
		_footstep_timer = 0.0
		return
	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		_footstep_audio.pitch_scale = randf_range(0.92, 1.08)
		_footstep_audio.play()
		_footstep_timer = 0.26 if is_sprinting else 0.38


func _update_animation(is_moving: bool, is_sprinting: bool) -> void:
	if _anim_player == null:
		return

	var target_anim: StringName = &"Idle"
	if is_moving:
		target_anim = &"Run" if is_sprinting else &"Walk"

	if _anim_player.current_animation != target_anim and _anim_player.has_animation(target_anim):
		_anim_player.play(target_anim, 0.15)


func set_carrying(carrying: bool) -> void:
	if _carrying == carrying:
		return
	_carrying = carrying
	carry_state_changed.emit(_carrying)


func is_carrying() -> bool:
	return _carrying


func get_carry_marker() -> Marker3D:
	return _carry_marker


func get_torch_light() -> OmniLight3D:
	return _torch_light


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	_visual_root.visible = enabled


func _on_run_finished(_victory: bool, _elapsed_time: float) -> void:
	_controls_enabled = false
	velocity = Vector3.ZERO
	if _anim_player != null and _anim_player.has_animation(&"Idle"):
		_anim_player.play(&"Idle")
