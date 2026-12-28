class_name PitHazard
extends Area3D

signal player_fell(respawn_duration: float)
signal player_respawned

@export var respawn_duration: float = 5.0

var _respawning_players: Dictionary = {}

@onready var _fall_audio: AudioStreamPlayer = $FallAudio


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not (body is PlayerController):
		return
	var player: PlayerController = body as PlayerController
	var player_id: int = player.get_instance_id()
	if _respawning_players.has(player_id):
		return

	_respawning_players[player_id] = true
	if _fall_audio != null:
		_fall_audio.play(1.0)
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	player.visible = false

	if player.is_carrying():
		_return_carried_relic(player)

	player.global_position = _get_safe_respawn_position()
	await get_tree().create_timer(0.35).timeout

	var remaining_wait: float = maxf(respawn_duration - 0.35, 0.1)
	player_fell.emit(remaining_wait)
	await get_tree().create_timer(remaining_wait).timeout

	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		player.visible = true
		player.set_controls_enabled(true)
	_respawning_players.erase(player_id)
	player_respawned.emit()


func _return_carried_relic(player: PlayerController) -> void:
	var relics: Array[Node] = get_tree().get_nodes_in_group("relics")
	for node: Node in relics:
		if node is Relic:
			var relic: Relic = node as Relic
			if relic.get_carrier() == player:
				relic.return_to_spawn()
				return


func _get_safe_respawn_position() -> Vector3:
	var altars: Array[Node] = get_tree().get_nodes_in_group("altar")
	if not altars.is_empty() and altars[0] is Altar:
		return (altars[0] as Altar).get_respawn_position()
	return Vector3(0.0, 0.2, 2.8)
