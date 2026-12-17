extends Node
## Cada grupo recorre el distrito como civiles reales, no como un temporizador de entrega.

signal status_changed(reserve: int, travelling: int, seconds: int, queued: bool)

const GROUP_SIZE := 3
var reserve := 0
var travelling: Array[Unit] = []
var _map: DistrictMap
var _spawn: Callable
var _cooldown := 0.0
var _queued := false


func setup(district: DistrictMap, spawn_student: Callable) -> void:
	_map = district
	_spawn = spawn_student
	reserve = district.district_data.student_reserve
	EventBus.unit_died.connect(_on_unit_died)
	_publish()


func request_students() -> void:
	if GameState.is_match_over() or _queued or reserve == 0 or _cooldown > 0.0:
		return
	# También en pausa: la orden se ejecuta en el siguiente paso de simulación.
	_queued = true
	_publish()


func _process(delta: float) -> void:
	if GameState.is_match_over():
		return
	var previous := ceili(_cooldown)
	_cooldown = maxf(0.0, _cooldown - delta)
	if previous != ceili(_cooldown):
		_publish()
	if _queued:
		_dispatch()
	for i in range(travelling.size() - 1, -1, -1):
		var student := travelling[i]
		if _map.is_cell_in_plaza(student.get_current_cell()):
			student.is_recruit_in_transit = false
			student.queue_redraw()
			travelling.remove_at(i)
			_publish()
			if travelling.is_empty():
				EventBus.hud_alert.emit("Llegada a la plaza", "Ya puedes seleccionar a los nuevos estudiantes.", "success")


func _dispatch() -> void:
	_queued = false
	var data := _map.district_data
	var count := mini(GROUP_SIZE, reserve)
	var entrances := _map.get_formation_cells(data.campus_entrance, count)
	var goals := _map.get_formation_cells(_map.world_to_cell(_map.get_plaza_center_world()), count)
	for i in count:
		if _map.get_cell_path(entrances[i], goals[i]).is_empty():
			EventBus.hud_alert.emit("Campus aislado", "No hay una ruta disponible. Conservas las reservas.", "warning")
			_publish()
			return
	for i in count:
		var student: Unit = _spawn.call(entrances[i])
		student.is_recruit_in_transit = true
		student.hp = student.stats.max_hp * 0.4
		student.move_to_cell(goals[i])
		travelling.append(student)
	reserve -= count
	_cooldown = data.recruitment_cooldown if reserve > 0 else 0
	_publish()
	EventBus.hud_alert.emit(data.campus_name, "Salen %d estudiantes. Acerca un médico para recuperar su salud." % count, "info")


func _on_unit_died(unit: Node2D) -> void:
	if not travelling.has(unit):
		return
	travelling.erase(unit)
	# Unit._die ya ha aplicado la penalización del rol, también fuera de la plaza.
	var loss := (unit as Unit).stats.morale_loss_on_death
	EventBus.hud_alert.emit("Baja en el trayecto", "Un estudiante no llegó a la plaza. Moral −%d." % loss, "danger")
	_publish()


func _publish() -> void:
	status_changed.emit(reserve, travelling.size(), ceili(_cooldown), _queued)
