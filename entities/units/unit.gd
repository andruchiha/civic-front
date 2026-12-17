class_name Unit
extends Node2D
## Unidad isométrica 2.5D (Estudiante, Médico o Fuerzas de Choque) con navegación AStarGrid2D y Y-Sort.

const ARRIVAL_EPSILON := 3.5
const RECRUIT_SPEED_FACTOR := 0.28
const UnitArt := preload("res://entities/units/unit_art.gd")

@export var stats: UnitStats

var district_map: DistrictMap
var units_container: Node2D

var hp: float = 100.0
var is_dead: bool = false
var is_selected: bool = false
var is_recruit_in_transit := false
var _facing := Vector2.DOWN
var _walk_phase := 0.0

var path_cells: Array[Vector2i] = []
var path_index: int = 0
var target_cell: Vector2i = Vector2i(-1, -1)
var has_move_order: bool = false

var _attack_timer: float = 0.0
var _heal_timer: float = 0.0
var _heal_pulse_timer: float = 0.0
var _hit_flash_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	EventBus.grid_obstacles_changed.connect(_on_grid_obstacles_changed)


func setup(unit_stats: UnitStats, map_ref: DistrictMap, container_ref: Node2D, spawn_cell: Vector2i) -> void:
	stats = unit_stats
	district_map = map_ref
	units_container = container_ref
	hp = stats.max_hp
	is_dead = false
	global_position = district_map.cell_to_world(spawn_cell)
	target_cell = spawn_cell
	queue_redraw()


func is_player_controllable() -> bool:
	return not is_dead and not is_recruit_in_transit and stats != null and stats.faction == UnitStats.Faction.CIVIC


func get_faction() -> UnitStats.Faction:
	return stats.faction if stats != null else UnitStats.Faction.CIVIC


func get_role() -> UnitStats.Role:
	return stats.role if stats != null else UnitStats.Role.STUDENT


func get_selection_radius() -> float:
	return stats.selection_radius if stats != null else 18.0


func get_effective_vision_radius() -> float:
	if stats == null:
		return 180.0
	if stats.faction == UnitStats.Faction.CIVIC:
		return stats.vision_radius * GameState.vision_multiplier
	return stats.vision_radius


func get_current_cell() -> Vector2i:
	if district_map == null:
		return Vector2i.ZERO
	return district_map.world_to_cell(global_position)


func set_selected(value: bool) -> void:
	is_selected = value
	queue_redraw()


func move_to_cell(dest_cell: Vector2i) -> void:
	if is_dead or district_map == null:
		return
	var safe_dest := dest_cell
	if not district_map.is_cell_walkable(safe_dest):
		safe_dest = district_map.find_nearest_walkable_cell(dest_cell)

	var from_cell := get_current_cell()
	var computed_path := district_map.get_cell_path(from_cell, safe_dest)
	if computed_path.is_empty():
		has_move_order = false
		path_cells.clear()
		queue_redraw()
		return

	path_cells = computed_path
	target_cell = safe_dest
	path_index = 1 if path_cells.size() > 1 else 0
	has_move_order = true
	queue_redraw()


func _on_grid_obstacles_changed(affected_cells: Array[Vector2i]) -> void:
	if is_dead or district_map == null:
		return
	if is_recruit_in_transit:
		# Un desvío puede cambiar también los pasos diagonales de la ruta.
		move_to_cell(target_cell)
		return

	# Si la celda donde está parada la unidad acaba de quedar bloqueada, salimos de inmediato.
	var current_cell := get_current_cell()
	if not district_map.is_cell_walkable(current_cell):
		var escape_dest := target_cell if has_move_order else district_map.find_nearest_walkable_cell(current_cell)
		move_to_cell(escape_dest)
		return

	if not has_move_order or path_cells.is_empty():
		return

	# Comprobamos si alguna celda pendiente en la ruta fue bloqueada por la barricada.
	for i in range(path_index, path_cells.size()):
		if affected_cells.has(path_cells[i]):
			move_to_cell(target_cell)
			return


func _process(delta: float) -> void:
	if is_dead or stats == null:
		return

	var needs_redraw := false

	if _heal_pulse_timer > 0.0:
		_heal_pulse_timer = maxf(0.0, _heal_pulse_timer - delta)
		needs_redraw = true
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		needs_redraw = true

	if has_move_order and not path_cells.is_empty():
		_step_along_path(delta)
		needs_redraw = true

	_apply_soft_separation(delta)
	_process_role_actions(delta)

	if needs_redraw:
		queue_redraw()


func _step_along_path(delta: float) -> void:
	if path_index >= path_cells.size():
		has_move_order = false
		path_cells.clear()
		return

	var waypoint_world := district_map.cell_to_world(path_cells[path_index])
	var to_target := waypoint_world - global_position
	var dist := to_target.length()
	var step := stats.move_speed * delta * (RECRUIT_SPEED_FACTOR if is_recruit_in_transit else 1.0)
	if dist > 0.1:
		_facing = to_target.normalized()
	_walk_phase += minf(step, dist) * 0.26

	if dist <= maxf(ARRIVAL_EPSILON, step):
		global_position = waypoint_world
		path_index += 1
		if path_index >= path_cells.size():
			has_move_order = false
			path_cells.clear()
	else:
		global_position += to_target.normalized() * step


func _apply_soft_separation(delta: float) -> void:
	if units_container == null or district_map == null:
		return
	var push := Vector2.ZERO
	var min_sep := 18.0
	for child in units_container.get_children():
		if child == self or not (child is Unit):
			continue
		var other := child as Unit
		if other.is_dead:
			continue
		var offset := global_position - other.global_position
		var dist := offset.length()
		if dist > 0.01 and dist < min_sep:
			push += offset.normalized() * ((min_sep - dist) / min_sep)

	if push != Vector2.ZERO:
		var candidate := global_position + push * 32.0 * delta
		if district_map.is_cell_walkable(district_map.world_to_cell(candidate)):
			global_position = candidate


func _process_role_actions(delta: float) -> void:
	if units_container == null or is_recruit_in_transit:
		return

	# Curación automática en área (Médico)
	if stats.heal_amount > 0.0 and stats.heal_radius > 0.0:
		_heal_timer -= delta
		if _heal_timer <= 0.0:
			if _perform_area_heal():
				_heal_timer = stats.heal_cooldown
				_heal_pulse_timer = 0.45

	# Combate / dispersión (Fuerzas de Choque y defensa ligera de civiles)
	if stats.attack_damage > 0.0 and stats.attack_range > 0.0:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			var target := _find_nearest_enemy(stats.attack_range)
			if target != null:
				target.take_damage(stats.attack_damage, self)
				_attack_timer = stats.attack_cooldown


func _perform_area_heal() -> bool:
	var healed_any := false
	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var ally := child as Unit
		if ally.is_dead or ally.get_faction() != stats.faction:
			continue
		if ally.hp >= ally.stats.max_hp:
			continue
		if global_position.distance_to(ally.global_position) <= stats.heal_radius:
			ally.heal(stats.heal_amount)
			healed_any = true
	return healed_any


func _find_nearest_enemy(max_range: float) -> Unit:
	var best: Unit = null
	var best_dist := max_range
	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var other := child as Unit
		if other.is_dead or other.get_faction() == stats.faction:
			continue
		var d := global_position.distance_to(other.global_position)
		if d <= best_dist:
			best_dist = d
			best = other
	return best


func heal(amount: float) -> void:
	if is_dead or stats == null:
		return
	hp = minf(stats.max_hp, hp + amount)
	queue_redraw()


func take_damage(raw_damage: float, attacker: Unit = null) -> void:
	if is_dead or stats == null:
		return
	var effective := maxf(1.0, raw_damage - stats.armor)
	hp = maxf(0.0, hp - effective)
	_hit_flash_timer = 0.16

	# Pequeño empuje de dispersión si nos golpea una fuerza de choque
	if attacker != null and stats.faction == UnitStats.Faction.CIVIC and district_map != null:
		var push_dir := (global_position - attacker.global_position).normalized()
		var pushed := global_position + push_dir * 6.0
		if district_map.is_cell_walkable(district_map.world_to_cell(pushed)):
			global_position = pushed
		GameState.modify_morale(-0.6)

	queue_redraw()
	if hp <= 0.0:
		_die()


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_selected = false
	has_move_order = false
	if stats != null and stats.faction == UnitStats.Faction.CIVIC:
		GameState.modify_morale(-stats.morale_loss_on_death)
	EventBus.unit_died.emit(self)
	queue_free()


func _draw() -> void:
	UnitArt.draw_unit(self, _facing, sin(_walk_phase) if has_move_order else 0.0)
