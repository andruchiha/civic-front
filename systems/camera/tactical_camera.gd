class_name TacticalCamera
extends Camera2D
## Cámara táctica 2D con WASD, arrastre por clic central y zoom. Activa incluso en pausa táctica.

@export var pan_speed: float = 520.0
@export var zoom_step: float = 0.12
@export var min_zoom: float = 0.55
@export var max_zoom: float = 2.0
@export var pan_bounds: Rect2 = Rect2(-1200.0, -300.0, 2400.0, 1400.0)

var _is_middle_panning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position_smoothing_enabled = false


func focus_on(world_pos: Vector2) -> void:
	global_position = _clamp_to_bounds(world_pos)


func _process(delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		var scaled_speed := pan_speed / maxf(zoom.x, 0.25)
		global_position = _clamp_to_bounds(global_position + dir * scaled_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_middle_panning = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_apply_zoom(zoom_step)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_apply_zoom(-zoom_step)
	elif event is InputEventMouseMotion and _is_middle_panning:
		var mm := event as InputEventMouseMotion
		global_position = _clamp_to_bounds(global_position - mm.relative / zoom)


func _apply_zoom(delta_zoom: float) -> void:
	var target := clampf(zoom.x + delta_zoom, min_zoom, max_zoom)
	zoom = Vector2(target, target)


func _clamp_to_bounds(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, pan_bounds.position.x, pan_bounds.end.x),
		clampf(pos.y, pan_bounds.position.y, pan_bounds.end.y)
	)
