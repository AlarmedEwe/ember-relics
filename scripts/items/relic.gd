class_name Relic
extends Area3D

signal picked_up(relic: Relic)
signal returned_to_spawn(relic: Relic)

@export var bob_amplitude: float = 0.12
@export var bob_speed: float = 2.5
@export var rotate_speed: float = 1.5

var _spawn_position: Vector3 = Vector3.ZERO
var _carrier: PlayerController = null
var _time_acc: float = 0.0

@onready var _visual_root: Node3D = $VisualRoot
@onready var _relic_light: OmniLight3D = $RelicLight
@onready var _pickup_audio: AudioStreamPlayer3D = $PickupAudio


func _ready() -> void:
	_spawn_position = global_position
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time_acc += delta
	if _carrier != null and is_instance_valid(_carrier):
		var marker: Marker3D = _carrier.get_carry_marker()
		if marker != null:
			global_position = marker.global_position
		_visual_root.rotation.y += rotate_speed * delta
	else:
		_visual_root.position.y = sin(_time_acc * bob_speed) * bob_amplitude
		_visual_root.rotation.y += rotate_speed * delta


func set_spawn_position(pos: Vector3) -> void:
	_spawn_position = pos
	global_position = pos


func return_to_spawn() -> void:
	if _carrier != null and is_instance_valid(_carrier):
		_carrier.set_carrying(false)
	_carrier = null
	global_position = _spawn_position
	_visual_root.position.y = 0.0
	monitoring = true
	if _relic_light != null:
		_relic_light.visible = true
	returned_to_spawn.emit(self)


func deliver() -> void:
	if _carrier != null and is_instance_valid(_carrier):
		_carrier.set_carrying(false)
	_carrier = null
	queue_free()


func get_carrier() -> PlayerController:
	return _carrier


func _on_body_entered(body: Node3D) -> void:
	if _carrier != null:
		return
	if body is PlayerController:
		var player: PlayerController = body as PlayerController
		if player.is_carrying():
			return
		_carrier = player
		player.set_carrying(true)
		set_deferred("monitoring", false)
		if _relic_light != null:
			_relic_light.visible = false
		if _pickup_audio != null:
			_pickup_audio.play()
		picked_up.emit(self)
