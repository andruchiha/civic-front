class_name SelectionController
extends Node2D
## Controlador de selección por clic, caja de selección, órdenes con clic derecho y pausa táctica RTwP.

const DRAG_THRESHOLD_PX := 8.0

var district_map: DistrictMap
var units_container: Node2D

var selected_units: Array[Unit] = []

var _is_left_pressed: bool = false
var _is_dragging_box: bool = false
var _drag_start_world: Vector2 = Vector2.ZERO
var _drag_current_world: Vector2 = Vector2.ZERO
var _drag_start_screen: Vector2 = Vector2.ZERO

var _move_marker_world: Vector2 = Vector2.ZERO
var _move_marker_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 100
	EventBus.unit_died.connect(_on_unit_died)


func setup(map_ref: DistrictMap, container_ref: Node2D) -> void:
	district_map = map_ref
	units_container = container_ref
	clear_selection()


func _process(delta: float) -> void:
	if _move_marker_timer > 0.0:
		_move_marker_timer = maxf(0.0, _move_marker_timer - delta)
		queue_redraw()


func _input(event: InputEvent) -> void:
	# La caja puede terminar encima del botón flotante del campus o del HUD.
	if _is_left_pressed and event is InputEventMouseButton and event.is_action_released("select_primary"):
		_drag_current_world = get_global_mouse_position()
		if not GameState.is_match_over():
			_finish_left_selection(event.shift_pressed)
		_is_left_pressed = false
		_is_dragging_box = false
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("tactical_pause"):
		GameState.toggle_tactical_pause()
		get_viewport().set_input_as_handled()
		return

	if GameState.is_match_over():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_is_left_pressed = true
			_is_dragging_box = false
			_drag_start_screen = mb.position
			_drag_start_world = get_global_mouse_position()
			_drag_current_world = _drag_start_world
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_issue_move_command(get_global_mouse_position())
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and _is_left_pressed:
		var mm := event as InputEventMouseMotion
		_drag_current_world = get_global_mouse_position()
		if not _is_dragging_box and mm.position.distance_to(_drag_start_screen) >= DRAG_THRESHOLD_PX:
			_is_dragging_box = true
		if _is_dragging_box:
			queue_redraw()


func _finish_left_selection(additive: bool) -> void:
	if units_container == null:
		return

	if _is_dragging_box:
		var box := _get_drag_rect_world()
		if not additive:
			clear_selection()
		for child in units_container.get_children():
			if child is Unit:
				var unit := child as Unit
				if unit.is_player_controllable() and box.has_point(unit.global_position):
					_add_to_selection(unit)
		EventBus.selection_changed.emit(selected_units)
	else:
		var click_pos := get_global_mouse_position()
		var clicked_unit := _pick_civic_unit_at(click_pos)
		if clicked_unit != null:
			if additive:
				if selected_units.has(clicked_unit):
					_remove_from_selection(clicked_unit)
				else:
					_add_to_selection(clicked_unit)
			else:
				clear_selection()
				_add_to_selection(clicked_unit)
			EventBus.selection_changed.emit(selected_units)
		elif not additive:
			clear_selection()
			EventBus.selection_changed.emit(selected_units)


func _issue_move_command(target_world: Vector2) -> void:
	if district_map == null or selected_units.is_empty():
		return

	# Limpia referencias de unidades que hayan muerto
	selected_units = selected_units.filter(func(u: Unit) -> bool: return is_instance_valid(u) and not u.is_dead)
	if selected_units.is_empty():
		return

	var center_cell := district_map.world_to_cell(target_world)
	if not district_map.is_cell_valid(center_cell):
		return

	var formation_cells := district_map.get_formation_cells(center_cell, selected_units.size())
	for i in range(selected_units.size()):
		var unit := selected_units[i]
		unit.move_to_cell(formation_cells[i])

	_move_marker_world = district_map.cell_to_world(formation_cells[0])
	_move_marker_timer = 0.55
	queue_redraw()


func _pick_civic_unit_at(world_pos: Vector2) -> Unit:
	var best_unit: Unit = null
	var best_dist := INF
	for child in units_container.get_children():
		if child is Unit:
			var unit := child as Unit
			if not unit.is_player_controllable():
				continue
			var d := (unit.global_position - Vector2(0, 17)).distance_to(world_pos)
			var pick_radius := unit.get_selection_radius() + 8.0
			if d <= pick_radius and d < best_dist:
				best_dist = d
				best_unit = unit
	return best_unit


func _add_to_selection(unit: Unit) -> void:
	if not selected_units.has(unit):
		selected_units.append(unit)
		unit.set_selected(true)


func _remove_from_selection(unit: Unit) -> void:
	if selected_units.has(unit):
		selected_units.erase(unit)
		unit.set_selected(false)


func clear_selection() -> void:
	for unit in selected_units:
		if is_instance_valid(unit):
			unit.set_selected(false)
	selected_units.clear()


func _on_unit_died(unit: Node2D) -> void:
	if unit is Unit and selected_units.has(unit):
		selected_units.erase(unit)
		EventBus.selection_changed.emit(selected_units)


func _get_drag_rect_world() -> Rect2:
	var pos := Vector2(
		minf(_drag_start_world.x, _drag_current_world.x),
		minf(_drag_start_world.y, _drag_current_world.y)
	)
	var size := Vector2(
		absf(_drag_current_world.x - _drag_start_world.x),
		absf(_drag_current_world.y - _drag_start_world.y)
	)
	return Rect2(pos, size)


func _draw() -> void:
	if _is_dragging_box:
		var rect := _get_drag_rect_world()
		draw_rect(rect, Color(0.24, 0.68, 1.0, 0.18), true)
		draw_rect(rect, Color(0.45, 0.85, 1.0, 0.92), false, 1.8)

	if _move_marker_timer > 0.0:
		var t := _move_marker_timer / 0.55
		var radius := lerpf(24.0, 8.0, t)
		var col := Color(0.30, 0.95, 0.65, t)
		draw_arc(_move_marker_world, radius, 0.0, TAU, 24, col, 2.0)
