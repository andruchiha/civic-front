class_name TrapDirector
extends Node
## Director de "Eventos Trampa" del Régimen: Barricada Sorpresa (AStarGrid2D) y Apagón/Censura.

var district_map: DistrictMap
var traps: Array[TrapEventData] = []
var spawn_riot_callback: Callable

var _triggered_ids: Dictionary = {}
var _blackout_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	EventBus.capture_progress_changed.connect(_on_capture_progress_changed)


func setup(map_ref: DistrictMap, district_traps: Array[Resource], riot_spawner: Callable) -> void:
	district_map = map_ref
	traps.clear()
	for item in district_traps:
		if item is TrapEventData:
			traps.append(item as TrapEventData)
	spawn_riot_callback = riot_spawner
	_triggered_ids.clear()
	_blackout_timer = 0.0


func _process(delta: float) -> void:
	if _blackout_timer > 0.0:
		_blackout_timer -= delta
		if _blackout_timer <= 0.0:
			_blackout_timer = 0.0
			GameState.set_blackout(false, 1.0)
			EventBus.hud_alert.emit(
				"Señal restablecida",
				"Terminó el apagón. La visibilidad vuelve a la normalidad.",
				"info"
			)


func _on_capture_progress_changed(progress: float, _is_holding: bool) -> void:
	if GameState.is_match_over():
		return
	for trap in traps:
		if trap == null:
			continue
		if trap.one_shot and _triggered_ids.has(trap.id):
			continue
		if progress >= trap.trigger_capture_percent:
			execute_trap(trap)


func execute_trap(trap: TrapEventData) -> void:
	if trap == null or district_map == null:
		return
	_triggered_ids[trap.id] = true

	match trap.trap_type:
		TrapEventData.TrapType.BARRICADE:
			district_map.set_cells_blocked(trap.affected_cells, true, true)
			if spawn_riot_callback.is_valid():
				for cell in trap.reinforcement_cells:
					spawn_riot_callback.call(cell)
			EventBus.hud_alert.emit(trap.title, trap.description, "danger")

		TrapEventData.TrapType.BLACKOUT:
			GameState.set_blackout(true, trap.vision_multiplier)
			_blackout_timer = trap.duration_seconds
			EventBus.hud_alert.emit(trap.title, trap.description, "warning")

	EventBus.trap_triggered.emit(trap)


## Permite disparar manualmente un tipo de trampa (útil para pruebas rápidas en el Vertical Slice).
func trigger_first_of_type(trap_type: TrapEventData.TrapType) -> void:
	for trap in traps:
		if trap != null and trap.trap_type == trap_type:
			execute_trap(trap)
			return
