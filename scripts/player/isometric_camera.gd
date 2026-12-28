class_name IsometricCamera
extends Node3D

@export var target_path: NodePath
@export var follow_speed: float = 8.0
@export var min_zoom: float = 8.0
@export var max_zoom: float = 20.0
@export var zoom_step: float = 1.5
@export var zoom_speed: float = 10.0

@onready var _camera: Camera3D = $Camera3D

var _target: Node3D = null
var _target_zoom: float = 13.0


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D

	if _camera != null:
		_target_zoom = clampf(_camera.position.z, min_zoom, max_zoom)
		_camera.position.z = _target_zoom


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		_target_zoom = clampf(_target_zoom - zoom_step, min_zoom, max_zoom)
	elif event.is_action_pressed("zoom_out"):
		_target_zoom = clampf(_target_zoom + zoom_step, min_zoom, max_zoom)


func _physics_process(delta: float) -> void:
	if _target != null:
		global_position = global_position.lerp(_target.global_position, clampf(follow_speed * delta, 0.0, 1.0))

	if _camera != null:
		_camera.position.z = lerpf(_camera.position.z, _target_zoom, clampf(zoom_speed * delta, 0.0, 1.0))
