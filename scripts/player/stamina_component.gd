class_name StaminaComponent
extends Node

signal stamina_changed(current: float, max_stamina: float)

@export var max_stamina: float = 100.0
@export var drain_rate: float = 28.0
@export var regen_rate: float = 20.0
@export var regen_delay: float = 0.8

var current_stamina: float = 100.0
var _regen_timer: float = 0.0


func _ready() -> void:
	current_stamina = max_stamina
	stamina_changed.emit(current_stamina, max_stamina)


func has_stamina() -> bool:
	return current_stamina > 0.0


func consume(delta: float, cost_multiplier: float = 1.0) -> bool:
	if current_stamina <= 0.0:
		return false

	current_stamina = maxf(0.0, current_stamina - drain_rate * cost_multiplier * delta)
	_regen_timer = regen_delay
	stamina_changed.emit(current_stamina, max_stamina)
	return current_stamina > 0.0


func regenerate(delta: float) -> void:
	if _regen_timer > 0.0:
		_regen_timer = maxf(0.0, _regen_timer - delta)
		return

	if current_stamina < max_stamina:
		current_stamina = minf(max_stamina, current_stamina + regen_rate * delta)
		stamina_changed.emit(current_stamina, max_stamina)


func reset() -> void:
	current_stamina = max_stamina
	_regen_timer = 0.0
	stamina_changed.emit(current_stamina, max_stamina)
