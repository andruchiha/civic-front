extends Node2D
## Retícula exterior y canto de la maqueta. No añade celdas al recorrido.

func _draw() -> void:
	var district: DistrictMap = $"../DistrictMap"
	var grid := district.grid_size
	var origin := to_local(district.cell_to_world(Vector2i.ZERO)) - Vector2(0, 16)
	var east := Vector2(32, 16)
	var west := Vector2(-32, 16)
	for i in range(-80, 85, 2):
		var line := Color("203642") if i % 8 == 0 else Color("192d39")
		for side in [-1, 1]:
			var offset := origin + Vector2(0, i * 32)
			var direction := Vector2(3200 * side, 1600)
			draw_line(offset - direction, offset + direction, line, 1, true)
	var left := origin + west * grid.y
	var right := origin + east * grid.x
	var front := left + east * grid.x
	var depth := Vector2(0, 16)
	draw_colored_polygon(PackedVector2Array([left, front, front + depth, left + depth]), Color("56616a"))
	draw_colored_polygon(PackedVector2Array([right, front, front + depth, right + depth]), Color("354451"))
	draw_polyline(PackedVector2Array([left + depth, front + depth, right + depth]), Color("a19578"), 2, true)
