extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/district_flow.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var state := root.get_node("GameState")
	change_scene_to_file("res://ui/district_menu.tscn")
	await scene_changed
	await _snapshot("selector")
	for i in 2:
		var menu = current_scene
		menu.choices[i].pressed.emit()
		var data = menu.preview.district_data
		_check(data == menu.CAMPAIGN.districts[i], "Vista previa incorrecta")
		menu.start.pressed.emit()
		await scene_changed
		var main = current_scene
		var campus = main.campus
		_check(main.district_map.district_data == data, "El mapa no corresponde a la selección")
		_check(main.district_map.is_cell_walkable(data.campus_entrance), "Acceso bloqueado")
		_check(not main.district_map.is_cell_walkable(data.campus_building_cell), "Campus sin edificio")
		await _snapshot("distrito%d" % i)
		state.set_tactical_pause(true)
		main.hud.campus_pin.pressed.emit()
		await process_frame
		_check(campus.travelling.is_empty(), "Se han movido reclutas en pausa")
		state.set_tactical_pause(false)
		await process_frame
		_check(campus.travelling.size() == 3, "La tanda debe tener tres reclutas")
		campus.request_students()
		await process_frame
		_check(campus.reserve == data.student_reserve - 3, "El enfriamiento no limita el reclutamiento")
		await _snapshot("campus%d" % i)
		# Aislar la prueba de bajas y desvíos de los movimientos de la IA.
		main.regime_ai.set_process(false)
		for unit in main.entities_ysort.get_children():
			if unit.get_faction() == 1:
				unit.set_process(false)
		var npc = campus.travelling[0]
		_check(not npc.is_player_controllable(), "El recluta aún no llegó")
		var before: float = state.morale
		npc.take_damage(200.0)
		_check(is_equal_approx(state.morale, before - npc.stats.morale_loss_on_death), "Penalización incorrecta")
		_check(campus.travelling.size() == 2, "El contador no refleja la baja")
		var survivor = campus.travelling[0]
		var original_hp: float = survivor.hp
		var medic = main.entities_ysort.get_child(data.student_spawn_cells.size())
		medic.global_position = survivor.global_position
		medic._perform_area_heal()
		_check(survivor.hp > original_hp, "El médico no cura a los NPC")
		main.trap_director._on_capture_progress_changed(50.0, false)
		for cell in data.traps[0].affected_cells:
			_check(not main.district_map.is_cell_walkable(cell), "Barricada inactiva")
			_check(not survivor.path_cells.has(cell), "La ruta cruza la barricada")
		await _snapshot("reclutas%d" % i)
		for frame in 1200:
			if campus.travelling.is_empty():
				break
			await process_frame
		_check(campus.travelling.is_empty() and survivor.is_player_controllable(), "El desvío no llega a la plaza")
		main.hud.restart_requested.emit()
		await scene_changed
		_check(current_scene.campus.reserve == data.student_reserve, "Reservas incorrectas al reiniciar")
		_check(current_scene.district_map.district_data == data, "Reinicio de distrito incorrecto")
		state.modify_morale(-state.morale)
		_check(state.is_match_over() and current_scene.hud.end_overlay.visible, "La moral a cero no terminó la partida")
		current_scene.hud.menu_requested.emit()
		await scene_changed
		_check(not paused, "La pausa se ha propagado al menú")
		print(data.district_name, ": recorrido completo")
	print("Fallos: ", failures)
	quit(1 if failures else 0)


func _snapshot(id: String) -> void:
	if not OS.get_cmdline_user_args().has("--screenshots"):
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir().path_join(id + ".png")
	root.get_texture().get_image().save_png(path)
	print(path)
