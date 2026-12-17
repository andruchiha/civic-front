class_name DistrictMap
extends Node2D
## Gestor del mapa 2.5D isométrico (TileMapLayer 64x32) y navegación dinámica con AStarGrid2D.

const TILE_SIZE := Vector2i(64, 32)
const OBSTACLE_TILE_SIZE := Vector2i(64, 48)

const GROUND_SOURCE_ID := 0
const OBSTACLE_SOURCE_ID := 1

const TILE_STREET := Vector2i(0, 0)
const TILE_AVENUE := Vector2i(1, 0)
const TILE_PLAZA := Vector2i(2, 0)
const TILE_PLAZA_BORDER := Vector2i(3, 0)
const TILE_LOT := Vector2i(4, 0)

const TILE_BUILDING := Vector2i(0, 0)
const TILE_BARRICADE := Vector2i(1, 0)

const IsoDistrictViewScript := preload("res://systems/map/iso_district_view.gd")

@export var district_data: DistrictData

@onready var ground_layer: TileMapLayer = $GroundLayer
@onready var obstacles_layer: TileMapLayer = $ObstaclesLayer

var astar: AStarGrid2D = AStarGrid2D.new()
var grid_size: Vector2i = Vector2i(22, 22)
var plaza_rect: Rect2i = Rect2i(9, 9, 5, 5)
var plaza_cells: Array[Vector2i] = []
var dynamic_blocked_cells: Dictionary = {}

var _iso_view: IsoDistrictViewScript


func initialize(data: DistrictData = null) -> void:
	if data != null:
		district_data = data
	if district_data == null:
		push_warning("DistrictMap: No hay DistrictData asignado, usando valores por defecto.")
		district_data = _create_fallback_district()

	grid_size = district_data.grid_size
	plaza_rect = Rect2i(district_data.plaza_origin, district_data.plaza_size)
	dynamic_blocked_cells.clear()

	_ensure_tilesets()
	_configure_astar()
	_build_district_layout()
	_refresh_iso_view()


func _ensure_tilesets() -> void:
	if ground_layer.tile_set == null:
		ground_layer.tile_set = _build_ground_tileset()
	if obstacles_layer.tile_set == null:
		obstacles_layer.tile_set = _build_obstacles_tileset()
	obstacles_layer.y_sort_enabled = true


func _configure_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, grid_size)
	astar.cell_size = Vector2(1.0, 1.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()


func _build_district_layout() -> void:
	ground_layer.clear()
	obstacles_layer.clear()
	plaza_cells.clear()

	var plaza_center := plaza_rect.position + plaza_rect.size / 2

	for y in range(grid_size.y):
		for x in range(grid_size.x):
			var cell := Vector2i(x, y)
			var tile_coords := TILE_STREET
			if plaza_rect.has_point(cell):
				plaza_cells.append(cell)
				var is_border := (
					x == plaza_rect.position.x
					or x == plaza_rect.end.x - 1
					or y == plaza_rect.position.y
					or y == plaza_rect.end.y - 1
				)
				tile_coords = TILE_PLAZA_BORDER if is_border else TILE_PLAZA
			elif abs(x - plaza_center.x) <= 1 or abs(y - plaza_center.y) <= 1:
				tile_coords = TILE_AVENUE
			ground_layer.set_cell(cell, GROUND_SOURCE_ID, tile_coords)

	for block in district_data.building_blocks:
		for y in range(block.position.y, block.end.y):
			for x in range(block.position.x, block.end.x):
				var cell := Vector2i(x, y)
				if not is_cell_valid(cell) or plaza_rect.has_point(cell):
					continue
				ground_layer.set_cell(cell, GROUND_SOURCE_ID, TILE_LOT)
				astar.set_point_solid(cell, true)


## Bloquea o desbloquea celdas dinámicamente en AStarGrid2D (ej. Barricada Sorpresa).
func set_cells_blocked(cells: Array[Vector2i], blocked: bool, show_barricade: bool = true) -> void:
	var changed: Array[Vector2i] = []
	for cell in cells:
		if not is_cell_valid(cell):
			continue
		astar.set_point_solid(cell, blocked)
		if blocked:
			dynamic_blocked_cells[cell] = true
			if show_barricade:
				obstacles_layer.set_cell(cell, OBSTACLE_SOURCE_ID, TILE_BARRICADE)
		else:
			dynamic_blocked_cells.erase(cell)
			obstacles_layer.erase_cell(cell)
		changed.append(cell)

	if not changed.is_empty():
		EventBus.grid_obstacles_changed.emit(changed)


func is_cell_valid(cell: Vector2i) -> bool:
	return (
		cell.x >= 0
		and cell.y >= 0
		and cell.x < grid_size.x
		and cell.y < grid_size.y
	)


func is_cell_walkable(cell: Vector2i) -> bool:
	return is_cell_valid(cell) and not astar.is_point_solid(cell)


func is_cell_in_plaza(cell: Vector2i) -> bool:
	return plaza_rect.has_point(cell)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return ground_layer.local_to_map(ground_layer.to_local(world_pos))


func cell_to_world(cell: Vector2i) -> Vector2:
	return ground_layer.to_global(ground_layer.map_to_local(cell))


func get_plaza_center_world() -> Vector2:
	var center_cell := plaza_rect.position + plaza_rect.size / 2
	return cell_to_world(center_cell)


func get_plaza_cells() -> Array[Vector2i]:
	return plaza_cells


func get_cell_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	if not is_cell_valid(from_cell):
		from_cell = find_nearest_walkable_cell(from_cell)
	if not is_cell_walkable(to_cell):
		to_cell = find_nearest_walkable_cell(to_cell)
	if not is_cell_valid(from_cell) or not is_cell_valid(to_cell):
		return []

	# Si una unidad quedó justo sobre una celda recién barricada, permitimos que salga de ella.
	var start_was_solid := astar.is_point_solid(from_cell)
	if start_was_solid:
		astar.set_point_solid(from_cell, false)

	var path: Array[Vector2i] = astar.get_id_path(from_cell, to_cell)

	if start_was_solid:
		astar.set_point_solid(from_cell, true)

	return path


func find_nearest_walkable_cell(origin: Vector2i, max_radius: int = 8) -> Vector2i:
	var clamped := Vector2i(
		clampi(origin.x, 0, grid_size.x - 1),
		clampi(origin.y, 0, grid_size.y - 1)
	)
	if is_cell_walkable(clamped):
		return clamped

	var visited: Dictionary = {clamped: true}
	var queue: Array[Vector2i] = [clamped]
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]

	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if current.distance_to(clamped) > float(max_radius):
			continue
		for d in dirs:
			var nxt := current + d
			if visited.has(nxt) or not is_cell_valid(nxt):
				continue
			if is_cell_walkable(nxt):
				return nxt
			visited[nxt] = true
			queue.append(nxt)

	return clamped


## Asigna celdas adyacentes transitables alrededor del destino para mover grupos en formación.
func get_formation_cells(center_cell: Vector2i, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if count <= 0:
		return result

	var start := find_nearest_walkable_cell(center_cell)
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]

	while not queue.is_empty() and result.size() < count:
		var current: Vector2i = queue.pop_front()
		if is_cell_walkable(current):
			result.append(current)
		for d in dirs:
			var nxt := current + d
			if visited.has(nxt) or not is_cell_valid(nxt):
				continue
			visited[nxt] = true
			queue.append(nxt)

	while result.size() < count:
		result.append(start)
	return result


func _refresh_iso_view() -> void:
	if _iso_view == null or not is_instance_valid(_iso_view):
		_iso_view = IsoDistrictViewScript.new()
		_iso_view.name = "IsoDistrictView"
		_iso_view.z_index = 0
		add_child(_iso_view)
		if ground_layer != null:
			move_child(_iso_view, ground_layer.get_index() + 1)
	_iso_view.setup(self)


# ------------------------------------------------------------------------------
# Generación procedural de tiles isométricos 64x32 (sin assets externos)
# ------------------------------------------------------------------------------

func _build_ground_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE

	var atlas_img := Image.create(TILE_SIZE.x * 5, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0, 0, 0, 0))

	_paint_ground_diamond(atlas_img, 0, 0) # Calle
	_paint_ground_diamond(atlas_img, 1, 1) # Avenida
	_paint_ground_diamond(atlas_img, 2, 2) # Plaza
	_paint_ground_diamond(atlas_img, 3, 3) # Borde plaza
	_paint_ground_diamond(atlas_img, 4, 4) # Solar bajo edificios

	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(atlas_img)
	source.texture_region_size = TILE_SIZE
	for i in range(5):
		source.create_tile(Vector2i(i, 0))

	ts.add_source(source, GROUND_SOURCE_ID)
	return ts


func _build_obstacles_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE

	var atlas_img := Image.create(OBSTACLE_TILE_SIZE.x * 2, OBSTACLE_TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0, 0, 0, 0))

	# Prisma de reserva para TILE_BUILDING (el distrito pinta manzanas vectoriales).
	_paint_iso_prism(
		atlas_img,
		0,
		16,
		Color(0.82, 0.70, 0.52, 1.0),
		Color(0.62, 0.48, 0.34, 1.0),
		Color(0.44, 0.32, 0.22, 1.0),
		Color(0.28, 0.18, 0.12, 1.0),
		false
	)
	# Barricada sorpresa: madera y franjas de peligro.
	_paint_iso_prism(
		atlas_img,
		1,
		12,
		Color(0.62, 0.38, 0.22, 1.0),
		Color(0.48, 0.24, 0.14, 1.0),
		Color(0.32, 0.14, 0.10, 1.0),
		Color(0.96, 0.78, 0.18, 1.0),
		true
	)

	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(atlas_img)
	source.texture_region_size = OBSTACLE_TILE_SIZE
	for i in range(2):
		var coords := Vector2i(i, 0)
		source.create_tile(coords)
		var tile_data := source.get_tile_data(coords, 0)
		# Ajusta el origen vertical para que la base de 48px encaje en la celda 64x32.
		tile_data.texture_origin = Vector2i(0, 8)

	ts.add_source(source, OBSTACLE_SOURCE_ID)
	return ts


func _paint_ground_diamond(img: Image, slot: int, kind: int) -> void:
	match kind:
		0, 1:
			var asphalt := Color("606364") if kind == 0 else Color("52585c")
			_paint_ground_diamond_colors(img, slot, asphalt, asphalt, asphalt, kind)
		2:
			_paint_ground_diamond_colors(img, slot, Color(0.86, 0.74, 0.42), Color(0.62, 0.48, 0.22), Color(0.95, 0.86, 0.56), 2)
		3:
			_paint_ground_diamond_colors(img, slot, Color(0.78, 0.62, 0.30), Color(0.52, 0.36, 0.14), Color(0.90, 0.76, 0.42), 3)
		_:
			_paint_ground_diamond_colors(img, slot, Color(0.36, 0.28, 0.22), Color(0.22, 0.16, 0.12), Color(0.46, 0.36, 0.28), 4)


func _paint_ground_diamond_colors(img: Image, slot: int, fill_col: Color, border_col: Color, hi_col: Color, kind: int) -> void:
	var x0 := slot * TILE_SIZE.x
	var hw := float(TILE_SIZE.x) * 0.5
	var hh := float(TILE_SIZE.y) * 0.5
	for y in range(TILE_SIZE.y):
		for x in range(TILE_SIZE.x):
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			var dx := absf(px - hw) / hw
			var dy := absf(py - hh) / hh
			var dist := dx + dy
			if dist > 1.0:
				continue
			var n := _pixel_grain(x, y, slot)
			var col := fill_col
			if kind == 0 or kind == 1:
				# El asfalto continúa de una celda a otra. La señalización va en la vista.
				col = fill_col.darkened(n * 0.075)
			elif dist >= 0.93:
				col = border_col
			else:
				var lift := clampf((0.55 - dy) * 0.55, -0.12, 0.22)
				col = fill_col.lerp(hi_col, clampf(lift, 0.0, 1.0))
				col = col.darkened(n * 0.10)
				if kind == 2 or kind == 3:
					var ring := int(dist * 6.0)
					if ring % 2 == 0:
						col = col.darkened(0.06)
					if kind == 3 and n > 0.72 and dist < 0.78:
						col = col.lerp(Color(0.40, 0.54, 0.28), 0.45)
				elif kind == 4:
					col = col.darkened(0.08 + n * 0.08)
			img.set_pixel(x0 + x, y, col)


func _pixel_grain(x: int, y: int, salt: int) -> float:
	var n: int = x * 374761393 + y * 668265263 + salt * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float(absi(n) % 1000) / 1000.0


func _paint_iso_prism(
	img: Image,
	slot: int,
	height_px: int,
	top_col: Color,
	left_col: Color,
	right_col: Color,
	border_col: Color,
	hazard_stripes: bool
) -> void:
	var x0 := slot * OBSTACLE_TILE_SIZE.x
	var w := OBSTACLE_TILE_SIZE.x
	var h := OBSTACLE_TILE_SIZE.y
	var hw := float(w) * 0.5
	var hh := float(TILE_SIZE.y) * 0.5
	var top_offset_y := float(h - TILE_SIZE.y - height_px)

	# 1. Caras laterales proyectadas desde el borde inferior del rombo superior hacia abajo
	for x in range(w):
		var nx := ((float(x) + 0.5) - hw) / hw
		if absf(nx) > 1.0:
			continue
		var top_bottom_edge := top_offset_y + hh + (1.0 - absf(nx)) * hh
		var y_start := clampi(int(top_bottom_edge), 0, h - 1)
		var y_end := clampi(int(top_bottom_edge) + height_px, 0, h - 1)
		var is_left := nx < 0.0
		for y in range(y_start, y_end + 1):
			var col := left_col if is_left else right_col
			if hazard_stripes and ((x + y) / 6) % 2 == 0:
				col = border_col
			img.set_pixel(x0 + x, y, col)

	# 2. Cara superior (rombo desplazado hacia arriba)
	for y in range(TILE_SIZE.y):
		for x in range(w):
			var dx := absf((float(x) + 0.5) - hw) / hw
			var dy := absf((float(y) + 0.5) - hh) / hh
			var dist := dx + dy
			if dist <= 1.0:
				var py := int(top_offset_y) + y
				if py >= 0 and py < h:
					var col := border_col if dist >= 0.88 else top_col
					img.set_pixel(x0 + x, py, col)


func _create_fallback_district() -> DistrictData:
	var d := DistrictData.new()
	d.grid_size = Vector2i(22, 22)
	d.plaza_origin = Vector2i(9, 9)
	d.plaza_size = Vector2i(5, 5)
	return d
