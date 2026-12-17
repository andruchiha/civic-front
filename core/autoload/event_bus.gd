extends Node
## Bus global de señales para desacoplar sistemas de simulación, mapa, IA, trampas y HUD.

signal tactical_pause_changed(is_paused: bool)
signal capture_progress_changed(progress: float, is_holding: bool)
signal capture_threshold_reached(threshold: float)
signal hold_timer_changed(remaining_seconds: float, total_seconds: float)
signal morale_changed(current_morale: float, max_morale: float)
signal trap_triggered(trap: TrapEventData)
signal blackout_state_changed(active: bool, vision_multiplier: float)
signal grid_obstacles_changed(affected_cells: Array[Vector2i])
signal selection_changed(selected_units: Array)
signal unit_died(unit: Node2D)
signal match_ended(victory: bool, reason: String)
signal hud_alert(title: String, message: String, severity: String)
