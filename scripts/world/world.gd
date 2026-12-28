class_name World
extends Node3D

@export var relic_scene: PackedScene = preload("res://scenes/items/Relic.tscn")

@onready var _spawn_points_root: Node3D = $RelicSpawnPoints
@onready var _relics_container: Node3D = $Relics


func _ready() -> void:
	_spawn_relics()
	GameManager.start_run()


func _spawn_relics() -> void:
	if relic_scene == null or _spawn_points_root == null:
		return

	var markers: Array[Marker3D] = []
	for child: Node in _spawn_points_root.get_children():
		if child is Marker3D:
			markers.append(child as Marker3D)

	if markers.is_empty():
		return

	markers.shuffle()
	var count: int = mini(GameManager.target_relics, markers.size())
	for i: int in range(count):
		var marker: Marker3D = markers[i]
		var relic: Relic = relic_scene.instantiate() as Relic
		_relics_container.add_child(relic)
		relic.set_spawn_position(marker.global_position)
