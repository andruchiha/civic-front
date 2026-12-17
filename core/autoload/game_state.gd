extends Node
## Estado global de la partida actual (pausa táctica RTwP, moral, progreso y resultado).

enum MatchPhase {
	CAPTURING,
	HOLDING,
	VICTORY,
	DEFEAT,
}

var selected_district: DistrictData
var is_tactical_paused: bool = false
var phase: MatchPhase = MatchPhase.CAPTURING
var morale: float = 100.0
var max_morale: float = 100.0
var capture_progress: float = 0.0
var hold_remaining: float = 60.0
var hold_total: float = 60.0
var blackout_active: bool = false
var vision_multiplier: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func reset_match(initial_morale_value: float = 100.0, hold_duration: float = 60.0) -> void:
	phase = MatchPhase.CAPTURING
	max_morale = initial_morale_value
	morale = initial_morale_value
	capture_progress = 0.0
	hold_total = hold_duration
	hold_remaining = hold_duration
	blackout_active = false
	vision_multiplier = 1.0
	set_tactical_pause(false)
	EventBus.morale_changed.emit(morale, max_morale)
	EventBus.capture_progress_changed.emit(capture_progress, false)
	EventBus.hold_timer_changed.emit(hold_remaining, hold_total)
	EventBus.blackout_state_changed.emit(false, 1.0)


func is_match_over() -> bool:
	return phase == MatchPhase.VICTORY or phase == MatchPhase.DEFEAT


func toggle_tactical_pause() -> void:
	if is_match_over():
		return
	set_tactical_pause(not is_tactical_paused)


func set_tactical_pause(paused: bool) -> void:
	is_tactical_paused = paused
	get_tree().paused = paused
	EventBus.tactical_pause_changed.emit(paused)


func set_blackout(active: bool, multiplier: float = 1.0) -> void:
	blackout_active = active
	vision_multiplier = multiplier if active else 1.0
	EventBus.blackout_state_changed.emit(blackout_active, vision_multiplier)


func modify_morale(delta: float) -> void:
	if is_match_over():
		return
	var previous := morale
	morale = clampf(morale + delta, 0.0, max_morale)
	if not is_equal_approx(previous, morale):
		EventBus.morale_changed.emit(morale, max_morale)
	if morale <= 0.0:
		end_match(false, "La moral y el apoyo popular han colapsado (0%).")


func end_match(victory: bool, reason: String) -> void:
	if is_match_over():
		return
	phase = MatchPhase.VICTORY if victory else MatchPhase.DEFEAT
	is_tactical_paused = true
	get_tree().paused = true
	EventBus.tactical_pause_changed.emit(true)
	EventBus.match_ended.emit(victory, reason)
