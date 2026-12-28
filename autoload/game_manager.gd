extends Node

signal run_started
signal relic_delivered(current_count: int, target_count: int)
signal time_updated(remaining_time: float, max_time: float)
signal run_finished(victory: bool, elapsed_time: float)

enum RunState {
	MENU,
	PLAYING,
	VICTORY,
	DEFEAT,
}

@export var target_relics: int = 5
@export var initial_time: float = 20.0
@export var max_time: float = 120.0
@export var relic_time_bonus: float = 15.0

var current_state: RunState = RunState.MENU
var relics_delivered: int = 0
var remaining_time: float = 20.0
var elapsed_time: float = 0.0

var _sfx_player: AudioStreamPlayer = null
const VICTORY_SFX: AudioStream = preload("res://assets/audio/victory.ogg")
const DEFEAT_SFX: AudioStream = preload("res://assets/audio/defeat.ogg")


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)


func _process(delta: float) -> void:
	if current_state != RunState.PLAYING:
		return

	elapsed_time += delta
	remaining_time = maxf(0.0, remaining_time - delta)
	time_updated.emit(remaining_time, max_time)

	if remaining_time <= 0.0:
		_finish_run(false)


func start_run() -> void:
	relics_delivered = 0
	remaining_time = minf(initial_time, max_time)
	elapsed_time = 0.0
	current_state = RunState.PLAYING
	run_started.emit()
	time_updated.emit(remaining_time, max_time)
	relic_delivered.emit(relics_delivered, target_relics)


func deliver_relic() -> void:
	if current_state != RunState.PLAYING:
		return

	relics_delivered += 1
	remaining_time = minf(max_time, remaining_time + relic_time_bonus)
	relic_delivered.emit(relics_delivered, target_relics)
	time_updated.emit(remaining_time, max_time)

	if relics_delivered >= target_relics:
		_finish_run(true)


func restart_run() -> void:
	get_tree().reload_current_scene()


func get_time_ratio() -> float:
	if max_time <= 0.0:
		return 0.0
	return clampf(remaining_time / max_time, 0.0, 1.0)


func _finish_run(victory: bool) -> void:
	current_state = RunState.VICTORY if victory else RunState.DEFEAT
	if _sfx_player != null:
		_sfx_player.stream = VICTORY_SFX if victory else DEFEAT_SFX
		_sfx_player.play()
	run_finished.emit(victory, elapsed_time)
