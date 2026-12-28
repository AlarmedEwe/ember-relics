extends Camera3D

@export var move_speed: float = 18.0
@export var sprint_multiplier: float = 2.5
@export var look_sensitivity: float = 0.003
@export var vertical_speed: float = 12.0

var _is_looking: bool = false
var _yaw: float = 0.0
var _pitch: float = -0.6


func _ready() -> void:
	_yaw = rotation.y
	_pitch = rotation.x


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_btn: InputEventMouseButton = event as InputEventMouseButton
		if mouse_btn.button_index == MOUSE_BUTTON_RIGHT:
			_is_looking = mouse_btn.pressed
		elif mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_WHEEL_UP:
			position += -global_transform.basis.z * 2.5
		elif mouse_btn.pressed and mouse_btn.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			position += global_transform.basis.z * 2.5
	elif event is InputEventMouseMotion and _is_looking:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * look_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * look_sensitivity, -1.5, 1.5)
		rotation = Vector3(_pitch, _yaw, 0.0)


func _process(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var speed: float = move_speed
	if Input.is_action_pressed("sprint"):
		speed *= sprint_multiplier

	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var move_vec: Vector3 = (right * input_dir.x - forward * input_dir.y) * speed * delta
	position += move_vec

	if Input.is_key_pressed(KEY_E):
		position.y += vertical_speed * delta
	if Input.is_key_pressed(KEY_Q):
		position.y = maxf(1.0, position.y - vertical_speed * delta)
