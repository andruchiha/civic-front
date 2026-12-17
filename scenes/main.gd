extends Node2D
## Escena principal (Main) que ensambla el distrito activo, cámara, unidades, sistemas RTwP y HUD.

const UNIT_SCENE: PackedScene = preload("res://entities/units/unit.tscn")
const STUDENT_STATS: UnitStats = preload("res://campaigns/caracas/data/student_stats.tres")
const MEDIC_STATS: UnitStats = preload("res://campaigns/caracas/data/medic_stats.tres")
const RIOT_STATS: UnitStats = preload("res://campaigns/caracas/data/riot_stats.tres")

@onready var tactical_camera: TacticalCamera = $TacticalCamera
@onready var district_map: DistrictMap = $DistrictMap
@onready var entities_ysort: Node2D = $EntitiesYSort
@onready var plaza_capture_zone: PlazaCaptureZone = $SimulationSystems/PlazaCaptureZone
@onready var trap_director: TrapDirector = $SimulationSystems/TrapDirector
@onready var regime_ai: RegimeAI = $SimulationSystems/RegimeAI
@onready var vision_overlay: VisionOverlay = $VisionOverlay
@onready var selection_controller: SelectionController = $SelectionController
@onready var hud: TacticalHUD = $HUD
@onready var campus := $SimulationSystems/Campus


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud.restart_requested.connect(_restart_district)
	hud.menu_requested.connect(_open_menu)
	hud.recruit_requested.connect(campus.request_students)
	campus.status_changed.connect(hud.update_campus)
	hud.test_barricade_requested.connect(_on_test_barricade)
	hud.test_blackout_requested.connect(_on_test_blackout)
	_start_district()


func _start_district() -> void:
	district_map.initialize(GameState.selected_district)
	var data := district_map.district_data

	GameState.reset_match(data.initial_morale, data.hold_duration_seconds)
	hud.setup_district(data, district_map.cell_to_world(data.campus_building_cell))

	_spawn_initial_units(data)
	campus.setup(district_map, _spawn_student)

	plaza_capture_zone.setup(district_map, entities_ysort, data)
	trap_director.setup(district_map, data.traps, Callable(self, "_spawn_riot_reinforcement"))
	regime_ai.setup(district_map, entities_ysort)
	vision_overlay.setup(entities_ysort)
	selection_controller.setup(district_map, entities_ysort)

	tactical_camera.focus_on(district_map.get_plaza_center_world())

	EventBus.hud_alert.emit(
		"Objetivo del distrito",
		"Captura la plaza y mantenla 60 s. Pulsa el campus para sumar estudiantes.",
		"info"
	)


func _spawn_initial_units(data: DistrictData) -> void:
	for cell in data.student_spawn_cells:
		_spawn_student(cell)
	for cell in data.medic_spawn_cells:
		_spawn_unit(MEDIC_STATS, cell)
	for cell in data.riot_spawn_cells:
		_spawn_unit(RIOT_STATS, cell)


func _spawn_student(cell: Vector2i) -> Unit:
	return _spawn_unit(STUDENT_STATS, cell)


func _spawn_riot_reinforcement(cell: Vector2i) -> void:
	var safe_cell := district_map.find_nearest_walkable_cell(cell)
	_spawn_unit(RIOT_STATS, safe_cell)


func _spawn_unit(stats: UnitStats, cell: Vector2i) -> Unit:
	var unit := UNIT_SCENE.instantiate() as Unit
	entities_ysort.add_child(unit)
	unit.setup(stats, district_map, entities_ysort, cell)
	return unit


func _restart_district() -> void:
	GameState.set_tactical_pause(false)
	get_tree().reload_current_scene()


func _open_menu() -> void:
	GameState.set_tactical_pause(false)
	get_tree().change_scene_to_file("res://ui/district_menu.tscn")


func _on_test_barricade() -> void:
	trap_director.trigger_first_of_type(TrapEventData.TrapType.BARRICADE)


func _on_test_blackout() -> void:
	trap_director.trigger_first_of_type(TrapEventData.TrapType.BLACKOUT)
