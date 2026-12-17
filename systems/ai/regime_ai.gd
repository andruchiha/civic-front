class_name RegimeAI
extends Node
## IA de Fuerzas de Choque: avanza hacia la plaza central y busca dispersar a los civiles.

@export var decision_interval: float = 1.25
@export var aggro_radius: float = 240.0

var district_map: DistrictMap
var units_container: Node2D
var _timer: float = 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func setup(map_ref: DistrictMap, container_ref: Node2D) -> void:
	district_map = map_ref
	units_container = container_ref
	_timer = 0.4


func _process(delta: float) -> void:
	if GameState.is_match_over() or district_map == null or units_container == null:
		return

	_timer -= delta
	if _timer > 0.0:
		return
	_timer = decision_interval
	_update_regime_units()


func _update_regime_units() -> void:
	var civics: Array[Unit] = []
	var enemies: Array[Unit] = []

	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var u := child as Unit
		if u.is_dead:
			continue
		if u.get_faction() == UnitStats.Faction.CIVIC:
			civics.append(u)
		else:
			enemies.append(u)

	if enemies.is_empty():
		return

	var plaza_center_cell := district_map.plaza_rect.position + district_map.plaza_rect.size / 2

	for i in range(enemies.size()):
		var enemy := enemies[i]
		var target_civic := _find_priority_civic(enemy, civics)
		if target_civic != null:
			var dist := enemy.global_position.distance_to(target_civic.global_position)
			if dist > enemy.stats.attack_range * 0.85:
				enemy.move_to_cell(target_civic.get_current_cell())
		else:
			# Marcha hacia la plaza para defenderla o recuperarla
			var patrol_offset := Vector2i((i % 3) - 1, ((i / 3) % 3) - 1)
			var dest := district_map.find_nearest_walkable_cell(plaza_center_cell + patrol_offset)
			if enemy.get_current_cell().distance_to(dest) > 1.5 and not enemy.has_move_order:
				enemy.move_to_cell(dest)


func _find_priority_civic(enemy: Unit, civics: Array[Unit]) -> Unit:
	var best_in_plaza: Unit = null
	var best_in_plaza_dist := INF
	var best_nearby: Unit = null
	var best_nearby_dist := aggro_radius

	for c in civics:
		var d := enemy.global_position.distance_to(c.global_position)
		if district_map.is_cell_in_plaza(c.get_current_cell()):
			if d < best_in_plaza_dist:
				best_in_plaza_dist = d
				best_in_plaza = c
		elif d < best_nearby_dist:
			best_nearby_dist = d
			best_nearby = c

	return best_in_plaza if best_in_plaza != null else best_nearby
