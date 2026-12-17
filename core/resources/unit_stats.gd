class_name UnitStats
extends Resource
## Definición de datos de una unidad reutilizable entre ciudades y campañas.

enum Faction {
	CIVIC,
	REGIME,
}

enum Role {
	STUDENT,
	MEDIC,
	RIOT_POLICE,
	JOURNALIST, # Preparado para futuras fases (disipar censura)
	LEADER,     # Preparado para futuras fases (aura de moral)
}

@export var id: StringName = &"student"
@export var display_name: String = "Estudiante"
@export var faction: Faction = Faction.CIVIC
@export var role: Role = Role.STUDENT

@export_group("Supervivencia y Movimiento")
@export var max_hp: float = 100.0
@export var move_speed: float = 115.0
@export var armor: float = 0.0
@export var vision_radius: float = 210.0

@export_group("Rol Tactico")
@export var capture_power: float = 1.0
@export var morale_bonus_per_sec: float = 0.35
@export var morale_loss_on_death: float = 18.0

@export_group("Combate / Dispersion")
@export var attack_damage: float = 0.0
@export var attack_range: float = 48.0
@export var attack_cooldown: float = 1.2

@export_group("Curacion (Medico)")
@export var heal_amount: float = 0.0
@export var heal_radius: float = 0.0
@export var heal_cooldown: float = 1.5

@export_group("Caja Gris / Visual Temporal")
@export var body_color: Color = Color(0.22, 0.56, 0.96, 1.0)
@export var accent_color: Color = Color(0.95, 0.96, 1.0, 1.0)
@export var short_tag: String = "EST"
@export var selection_radius: float = 18.0
