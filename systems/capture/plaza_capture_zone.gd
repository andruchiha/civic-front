class_name PlazaCaptureZone
extends Node2D
## Gestiona la captura de la plaza central (0-100%), el disparo al 50%, sostén de 60s y moral.

var district_map: DistrictMap
var units_container: Node2D
var district_data: DistrictData

var capture_progress: float = 0.0
var hold_remaining: float = 60.0
var hold_total: float = 60.0
var _reached_50: bool = false
var _last_zone_state: StringName = &"neutral"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5


func setup(map_ref: DistrictMap, container_ref: Node2D, data: DistrictData) -> void:
	district_map = map_ref
	units_container = container_ref
	district_data = data
	capture_progress = 0.0
	hold_total = data.hold_duration_seconds if data != null else 60.0
	hold_remaining = hold_total
	_reached_50 = false
	_last_zone_state = &"neutral"
	queue_redraw()


func _process(delta: float) -> void:
	if GameState.is_match_over() or district_map == null or units_container == null or district_data == null:
		return

	var total_civic_alive := 0
	var civic_power := 0.0
	var regime_power := 0.0
	var morale_regen := 0.0

	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var unit := child as Unit
		if unit.is_dead:
			continue
		if unit.get_faction() == UnitStats.Faction.CIVIC:
			total_civic_alive += 1
			if district_map.is_cell_in_plaza(unit.get_current_cell()):
				civic_power += unit.stats.capture_power
				morale_regen += unit.stats.morale_bonus_per_sec
		else:
			if district_map.is_cell_in_plaza(unit.get_current_cell()):
				regime_power += maxf(1.0, unit.stats.capture_power)

	# Condición de derrota: sin unidades civiles vivas
	if total_civic_alive == 0:
		GameState.end_match(false, "Todas las unidades civiles han caido o sido dispersadas.")
		return

	var new_state := &"neutral"
	if civic_power > regime_power:
		new_state = &"civic"
		var net := civic_power - regime_power
		if morale_regen > 0.0:
			GameState.modify_morale(morale_regen * delta)

		if capture_progress < 100.0:
			capture_progress = minf(100.0, capture_progress + net * district_data.capture_rate_per_power * delta)
			GameState.capture_progress = capture_progress

			if not _reached_50 and capture_progress >= 50.0:
				_reached_50 = true
				EventBus.capture_threshold_reached.emit(50.0)

			if capture_progress >= 100.0:
				GameState.phase = GameState.MatchPhase.HOLDING
				EventBus.hud_alert.emit(
					"PLAZA TOMADA",
					"Sostener la plaza central durante %d segundos para asegurar el distrito." % int(hold_total),
					"success"
				)
			EventBus.capture_progress_changed.emit(capture_progress, GameState.phase == GameState.MatchPhase.HOLDING)
		else:
			GameState.phase = GameState.MatchPhase.HOLDING
			hold_remaining = maxf(0.0, hold_remaining - delta)
			GameState.hold_remaining = hold_remaining
			EventBus.hold_timer_changed.emit(hold_remaining, hold_total)
			EventBus.capture_progress_changed.emit(capture_progress, true)
			if hold_remaining <= 0.0:
				GameState.end_match(true, "La plaza central fue capturada y sostenida durante %d segundos." % int(hold_total))
	elif regime_power > civic_power:
		new_state = &"contested" if civic_power > 0.0 else &"regime"
		var net_enemy := regime_power - civic_power
		if capture_progress > 0.0:
			capture_progress = maxf(0.0, capture_progress - net_enemy * district_data.decay_rate_per_enemy * delta)
			GameState.capture_progress = capture_progress
			if capture_progress < 100.0 and GameState.phase == GameState.MatchPhase.HOLDING:
				GameState.phase = GameState.MatchPhase.CAPTURING
			EventBus.capture_progress_changed.emit(capture_progress, false)
		GameState.modify_morale(-0.9 * net_enemy * delta)
	elif civic_power > 0.0 and regime_power > 0.0:
		new_state = &"contested"

	if new_state != _last_zone_state:
		_last_zone_state = new_state
		queue_redraw()


func _draw() -> void:
	if district_map == null:
		return

	var rect := district_map.plaza_rect
	var top_cell := rect.position
	var right_cell := Vector2i(rect.end.x - 1, rect.position.y)
	var bottom_cell := Vector2i(rect.end.x - 1, rect.end.y - 1)
	var left_cell := Vector2i(rect.position.x, rect.end.y - 1)

	var p_top := to_local(district_map.cell_to_world(top_cell) + Vector2(0, -16))
	var p_right := to_local(district_map.cell_to_world(right_cell) + Vector2(32, 0))
	var p_bottom := to_local(district_map.cell_to_world(bottom_cell) + Vector2(0, 16))
	var p_left := to_local(district_map.cell_to_world(left_cell) + Vector2(-32, 0))

	var col := Color(0.95, 0.80, 0.25, 0.85)
	if GameState.phase == GameState.MatchPhase.HOLDING:
		col = Color(0.25, 0.92, 0.50, 0.95)
	elif _last_zone_state == &"contested" or _last_zone_state == &"regime":
		col = Color(0.95, 0.30, 0.25, 0.92)

	var outline := PackedVector2Array([p_top, p_right, p_bottom, p_left, p_top])
	draw_polyline(outline, col, 3.0)
