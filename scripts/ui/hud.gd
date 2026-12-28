class_name HUD
extends CanvasLayer

const EMBER_COLOR: Color = Color(0.91, 0.596, 0.22, 1.0)
const GOLD_COLOR: Color = Color(0.949, 0.757, 0.353, 1.0)
const DANGER_COLOR: Color = Color(0.851, 0.282, 0.231, 1.0)
const TEXT_PRIMARY: Color = Color(0.918, 0.894, 0.843, 1.0)
const BRASS_DIM: Color = Color(0.478, 0.384, 0.263, 0.55)
const SLOT_EMPTY_BG: Color = Color(0.051, 0.055, 0.071, 0.75)

@onready var _gameplay_hud: Control = $GameplayHUD
@onready var _relic_slots_container: HBoxContainer = $GameplayHUD/TopBar/RelicsPlate/HBox/RelicSlots
@onready var _relics_label: Label = $GameplayHUD/TopBar/RelicsPlate/HBox/RelicsLabel
@onready var _timer_icon: Label = $GameplayHUD/TopBar/TorchPlate/VBox/TorchHeader/TimerIcon
@onready var _timer_label: Label = $GameplayHUD/TopBar/TorchPlate/VBox/TorchHeader/TimerLabel
@onready var _torch_bar: ProgressBar = $GameplayHUD/TopBar/TorchPlate/VBox/TorchBar
@onready var _bottom_bar: VBoxContainer = $GameplayHUD/BottomBar
@onready var _stamina_bar: ProgressBar = $GameplayHUD/BottomBar/StaminaBar
@onready var _respawn_panel: PanelContainer = $GameplayHUD/RespawnPanel
@onready var _respawn_label: Label = $GameplayHUD/RespawnPanel/VBox/RespawnLabel
@onready var _respawn_bar: ProgressBar = $GameplayHUD/RespawnPanel/VBox/RespawnBar

@onready var _menu_backdrop: ColorRect = $MenuBackdrop
@onready var _start_panel: CenterContainer = $StartPanel
@onready var _play_button: Button = $StartPanel/VBoxContainer/PlayButton
@onready var _start_credits_button: Button = $StartPanel/VBoxContainer/CreditsButton
@onready var _start_quit_button: Button = $StartPanel/VBoxContainer/QuitButton

@onready var _credits_panel: CenterContainer = $CreditsPanel
@onready var _credits_back_button: Button = $CreditsPanel/VBoxContainer/BackButton

@onready var _end_panel: CenterContainer = $EndPanel
@onready var _end_title_label: Label = $EndPanel/Card/VBoxContainer/TitleLabel
@onready var _end_time_label: Label = $EndPanel/Card/VBoxContainer/TimeLabel
@onready var _restart_button: Button = $EndPanel/Card/VBoxContainer/RestartButton
@onready var _end_quit_button: Button = $EndPanel/Card/VBoxContainer/QuitButton

@onready var _pause_panel: CenterContainer = $PausePanel
@onready var _pause_resume_button: Button = $PausePanel/Card/VBoxContainer/ResumeButton
@onready var _pause_restart_button: Button = $PausePanel/Card/VBoxContainer/RestartButton
@onready var _pause_quit_button: Button = $PausePanel/Card/VBoxContainer/QuitButton
@onready var _fullscreen_button: Button = $FullscreenButton

var _respawn_timer: float = 0.0
var _respawn_duration_total: float = 5.0
var _is_respawning: bool = false
var _stamina_fade_tween: Tween = null
var _stamina_visible: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	GameManager.run_started.connect(_on_run_started)
	GameManager.relic_delivered.connect(_on_relic_delivered)
	GameManager.time_updated.connect(_on_time_updated)
	GameManager.run_finished.connect(_on_run_finished)

	_play_button.pressed.connect(_on_play_pressed)
	_start_credits_button.pressed.connect(_on_credits_pressed)
	_start_quit_button.pressed.connect(_on_quit_pressed)
	_credits_back_button.pressed.connect(_on_credits_back_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_end_quit_button.pressed.connect(_on_quit_pressed)
	_pause_resume_button.pressed.connect(_toggle_pause)
	_pause_restart_button.pressed.connect(_on_restart_pressed)
	_pause_quit_button.pressed.connect(_on_quit_pressed)
	_fullscreen_button.pressed.connect(_on_fullscreen_pressed)

	_setup_all_button_feedback()
	_update_fullscreen_buttons()
	call_deferred("_connect_player_stamina")
	_connect_pit_hazards()

	_respawn_panel.visible = false
	_credits_panel.visible = false
	_end_panel.visible = false
	_pause_panel.visible = false
	_update_relics_label(0, GameManager.target_relics)
	_update_timer_display(GameManager.max_time, GameManager.max_time)

	# Show Start Screen only on initial launch, not after instant restart
	if not GameManager.has_meta("started_once"):
		_menu_backdrop.visible = true
		_start_panel.visible = true
		_gameplay_hud.visible = false
		get_tree().paused = true
	else:
		_menu_backdrop.visible = false
		_start_panel.visible = false
		_gameplay_hud.visible = true
		get_tree().paused = false


func _process(delta: float) -> void:
	_fullscreen_button.visible = _start_panel.visible or _pause_panel.visible
	if _is_respawning:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		_respawn_label.text = "Você caiu! Renascendo em %.1fs..." % _respawn_timer
		_respawn_bar.value = _respawn_timer


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and _end_panel.visible:
		_on_restart_pressed()
	elif event.is_action_pressed("ui_cancel") and _can_toggle_pause():
		_toggle_pause()


func _can_toggle_pause() -> bool:
	return (
		GameManager.current_state == GameManager.RunState.PLAYING
		and not _start_panel.visible
		and not _end_panel.visible
	)


func _toggle_pause() -> void:
	var should_pause: bool = not get_tree().paused
	get_tree().paused = should_pause
	_pause_panel.visible = should_pause


func _setup_all_button_feedback() -> void:
	var buttons: Array[Button] = [
		_play_button,
		_start_credits_button,
		_start_quit_button,
		_credits_back_button,
		_restart_button,
		_end_quit_button,
		_pause_resume_button,
		_pause_restart_button,
		_pause_quit_button,
		_fullscreen_button,
	]
	for btn: Button in buttons:
		btn.pivot_offset = btn.custom_minimum_size * 0.5
		btn.mouse_entered.connect(_animate_button.bind(btn, true))
		btn.mouse_exited.connect(_animate_button.bind(btn, false))
		btn.focus_entered.connect(_animate_button.bind(btn, true))
		btn.focus_exited.connect(_animate_button.bind(btn, false))


func _animate_button(btn: Button, active: bool) -> void:
	var target_scale: Vector2 = Vector2(1.03, 1.03) if active else Vector2.ONE
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(btn, "scale", target_scale, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _connect_player_stamina() -> void:
	var player: Node = null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		player = players[0]
	elif get_tree().current_scene != null:
		player = get_tree().current_scene.find_child("Player", true, false)
	if player == null:
		return
	var stamina: StaminaComponent = player.get_node_or_null("StaminaComponent") as StaminaComponent
	if stamina != null and not stamina.stamina_changed.is_connected(_on_stamina_changed):
		stamina.stamina_changed.connect(_on_stamina_changed)
		_on_stamina_changed(stamina.current_stamina, stamina.max_stamina)


func _connect_pit_hazards() -> void:
	var world: Node = get_tree().current_scene
	if world == null:
		return
	for child: Node in world.get_children():
		if child is PitHazard:
			var pit: PitHazard = child as PitHazard
			pit.player_fell.connect(_on_player_fell)
			pit.player_respawned.connect(_on_player_respawned)


func _on_play_pressed() -> void:
	GameManager.set_meta("started_once", true)
	_menu_backdrop.visible = false
	_start_panel.visible = false
	_gameplay_hud.visible = true
	get_tree().paused = false
	GameManager.start_run()


func _on_credits_pressed() -> void:
	_start_panel.visible = false
	_credits_panel.visible = true


func _on_credits_back_pressed() -> void:
	_credits_panel.visible = false
	_start_panel.visible = true


func _on_restart_pressed() -> void:
	get_tree().paused = false
	GameManager.restart_run()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_fullscreen_pressed() -> void:
	var win: Window = get_window()
	var is_fullscreen: bool = win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	win.mode = Window.MODE_WINDOWED if is_fullscreen else Window.MODE_FULLSCREEN
	_update_fullscreen_buttons()


func _update_fullscreen_buttons() -> void:
	var win: Window = get_window()
	var is_fullscreen: bool = win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	_fullscreen_button.text = "\uf78c" if is_fullscreen else "\uf065"


func _on_run_started() -> void:
	_end_panel.visible = false
	_respawn_panel.visible = false
	_is_respawning = false
	_update_relics_label(0, GameManager.target_relics)
	_update_timer_display(GameManager.max_time, GameManager.max_time)


func _on_relic_delivered(current_count: int, target_count: int) -> void:
	_update_relics_label(current_count, target_count)


func _on_time_updated(remaining_time: float, max_time: float) -> void:
	_update_timer_display(remaining_time, max_time)


func _on_stamina_changed(current: float, max_stamina: float) -> void:
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = current
	var is_full: bool = current >= max_stamina - 0.01
	if is_full and _stamina_visible:
		_stamina_visible = false
		_fade_stamina_bar(0.0, 0.45)
	elif not is_full and not _stamina_visible:
		_stamina_visible = true
		_fade_stamina_bar(1.0, 0.15)


func _fade_stamina_bar(target_alpha: float, duration: float) -> void:
	if _stamina_fade_tween != null and _stamina_fade_tween.is_valid():
		_stamina_fade_tween.kill()
	_stamina_fade_tween = create_tween()
	_stamina_fade_tween.tween_property(_bottom_bar, "modulate:a", target_alpha, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_player_fell(respawn_duration: float) -> void:
	_is_respawning = true
	_respawn_duration_total = maxf(0.1, respawn_duration)
	_respawn_timer = respawn_duration
	_respawn_bar.max_value = _respawn_duration_total
	_respawn_bar.value = _respawn_timer
	_respawn_panel.visible = true
	_respawn_label.text = "Você caiu! Renascendo em %.1fs..." % _respawn_timer


func _on_player_respawned() -> void:
	_is_respawning = false
	_respawn_panel.visible = false


func _on_run_finished(victory: bool, elapsed_time: float) -> void:
	_is_respawning = false
	_respawn_panel.visible = false
	_gameplay_hud.visible = false
	_menu_backdrop.visible = true
	_end_panel.visible = true
	if victory:
		_end_title_label.text = "VITÓRIA!"
		_end_title_label.modulate = GOLD_COLOR
	else:
		_end_title_label.text = "A TOCHA SE APAGOU"
		_end_title_label.modulate = DANGER_COLOR
	_end_time_label.text = "Tempo final: %s" % _format_time(elapsed_time)


func _update_relics_label(current_count: int, target_count: int) -> void:
	_relics_label.text = "%d / %d" % [current_count, target_count]
	var slot_count: int = _relic_slots_container.get_child_count()
	for i: int in range(slot_count):
		var slot: Panel = _relic_slots_container.get_child(i) as Panel
		if slot == null:
			continue
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.corner_radius_top_left = 2
		style.corner_radius_top_right = 2
		style.corner_radius_bottom_right = 2
		style.corner_radius_bottom_left = 2
		style.border_width_left = 1
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		if i < current_count:
			style.bg_color = EMBER_COLOR
			style.border_color = GOLD_COLOR
		else:
			style.bg_color = SLOT_EMPTY_BG
			style.border_color = BRASS_DIM
		slot.add_theme_stylebox_override("panel", style)


func _update_timer_display(remaining_time: float, max_time: float) -> void:
	_timer_label.text = _format_time(remaining_time)
	_torch_bar.max_value = max_time
	_torch_bar.value = remaining_time
	var ratio: float = remaining_time / maxf(0.01, max_time)
	if ratio < 0.25:
		var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
		var danger_pulse: Color = Color(DANGER_COLOR.r, DANGER_COLOR.g, DANGER_COLOR.b, pulse)
		_timer_label.modulate = danger_pulse
		_timer_icon.modulate = danger_pulse
		_torch_bar.modulate = DANGER_COLOR
	else:
		_timer_label.modulate = TEXT_PRIMARY
		_timer_icon.modulate = EMBER_COLOR
		_torch_bar.modulate = Color.WHITE


func _format_time(seconds: float) -> String:
	var total_secs: int = maxi(0, ceili(seconds))
	var mins: int = total_secs / 60
	var secs: int = total_secs % 60
	return "%02d:%02d" % [mins, secs]
