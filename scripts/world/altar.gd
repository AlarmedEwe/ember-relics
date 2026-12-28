class_name Altar
extends Area3D

signal relic_accepted(player: PlayerController)

@onready var _respawn_point: Marker3D = $RespawnPoint
@onready var _deliver_audio: AudioStreamPlayer3D = $DeliverAudio


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func get_respawn_position() -> Vector3:
	if _respawn_point != null:
		return _respawn_point.global_position
	return global_position + Vector3(0.0, 0.2, 2.5)


func _on_body_entered(body: Node3D) -> void:
	if not (body is PlayerController):
		return
	var player: PlayerController = body as PlayerController
	if not player.is_carrying():
		return

	var relics: Array[Node] = get_tree().get_nodes_in_group("relics")
	for node: Node in relics:
		if node is Relic:
			var relic: Relic = node as Relic
			if relic.get_carrier() == player:
				relic.deliver()
				if _deliver_audio != null:
					_deliver_audio.play()
				GameManager.deliver_relic()
				relic_accepted.emit(player)
				return
