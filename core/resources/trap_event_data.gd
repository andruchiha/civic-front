class_name TrapEventData
extends Resource
## Recurso configurable para eventos "Trampa" del Régimen (escalable a cualquier ciudad).

enum TrapType {
	BARRICADE,
	BLACKOUT,
}

@export var id: StringName = &"trap_barricade"
@export var title: String = "Barricada Sorpresa"
@export_multiline var description: String = "El Regimen ha bloqueado la avenida principal. Rodea el bloqueo por las calles alternas."
@export var trap_type: TrapType = TrapType.BARRICADE
@export_range(0.0, 100.0, 1.0) var trigger_capture_percent: float = 50.0
@export var one_shot: bool = true

@export_group("Parametros de Barricada")
@export var affected_cells: Array[Vector2i] = []
@export var reinforcement_cells: Array[Vector2i] = []

@export_group("Parametros de Apagon / Censura")
@export_range(0.15, 1.0, 0.05) var vision_multiplier: float = 0.45
@export var duration_seconds: float = 25.0
