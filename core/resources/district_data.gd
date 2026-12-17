class_name DistrictData
extends Resource
## Configuración data-driven de un distrito urbano (Caracas, Madrid, Santiago).

@export var district_id: StringName = &"caracas_plaza_01"
@export var district_name: String = "Plaza Central - Caracas"
@export var city_name: String = "Caracas"
@export_multiline var briefing: String

@export_group("Universidad")
@export var campus_name: String
@export var campus_building_cell: Vector2i
@export var campus_entrance: Vector2i
@export_range(0, 9) var student_reserve: int = 6
@export_range(1, 60) var recruitment_cooldown: int = 20

@export_group("Cuadricula Isometrica")
@export var grid_size: Vector2i = Vector2i(22, 22)
@export var plaza_origin: Vector2i = Vector2i(9, 9)
@export var plaza_size: Vector2i = Vector2i(5, 5)
## Bloques de edificios (manzanas no transitables) en coordenadas de celda.
@export var building_blocks: Array[Rect2i] = []

@export_group("Reglas del Distrito")
@export var hold_duration_seconds: float = 60.0
@export var initial_morale: float = 100.0
@export var capture_rate_per_power: float = 2.6
@export var decay_rate_per_enemy: float = 2.2

@export_group("Spawns Iniciales")
@export var student_spawn_cells: Array[Vector2i] = []
@export var medic_spawn_cells: Array[Vector2i] = []
@export var riot_spawn_cells: Array[Vector2i] = []

@export_group("Eventos Trampa del Regimen")
@export var traps: Array[Resource] = []
