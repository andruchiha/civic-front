extends Node2D
## Decorado isométrico procedural: manzanas ilustradas, plaza ajardinada y arbolado.
## No altera celdas, AStar ni TileMapLayer; solo pinta encima del suelo.

const HALF_W := 32.0
const HALF_H := 16.0
const INVALID_CELL := Vector2i(-9999, -9999)

var map: DistrictMap


func setup(district_map: DistrictMap) -> void:
	map = district_map
	z_as_relative = true
	queue_redraw()


func _draw() -> void:
	if map == null or map.district_data == null:
		return
	_draw_plaza_floor()
	_draw_roads_and_walks()
	var parcels := _collect_parcels()
	for parcel_info in parcels:
		_draw_building_shadow(parcel_info)
	var items: Array[Dictionary] = []
	for parcel_info in parcels:
		items.append({
			"kind": &"building",
			"y": _block_quad(parcel_info["rect"])[2].y,
			"data": parcel_info,
		})
	for tree in _collect_street_trees():
		items.append({"kind": &"tree", "y": tree["depth"], "data": tree})
	for furn in _collect_plaza_furniture():
		items.append({"kind": furn["kind"], "y": furn["pos"].y, "data": furn})
	items.sort_custom(Callable(self, "_cmp_item_y"))
	for item in items:
		var kind: StringName = item["kind"]
		match kind:
			&"building":
				_draw_building(item["data"])
			&"tree":
				var tree: Dictionary = item["data"]
				_draw_tree(tree["pos"], int(tree["seed"]), float(tree["scale"]))
			&"lamp":
				_draw_lamp(item["data"]["pos"])


func _cmp_item_y(a: Dictionary, b: Dictionary) -> bool:
	return float(a["y"]) < float(b["y"])


func _collect_parcels() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for block in map.district_data.building_blocks:
		if block.size.x <= 0 or block.size.y <= 0:
			continue
		var campus := _is_campus_block(block)
		var parcels: Array[Rect2i] = _subdivide_block(block, campus)
		var p_i := 0
		for parcel in parcels:
			result.append({
				"rect": parcel,
				"block": block,
				"campus": campus,
				"index": p_i,
			})
			p_i += 1
	return result


func _subdivide_block(block: Rect2i, campus: bool) -> Array[Rect2i]:
	var parcels: Array[Rect2i] = []
	if campus:
		parcels.append(block)
		return parcels
	var w := block.size.x
	var h := block.size.y
	if w >= 4 and h <= 2:
		var cut := w / 2
		parcels.append(Rect2i(block.position, Vector2i(cut, h)))
		parcels.append(Rect2i(Vector2i(block.position.x + cut, block.position.y), Vector2i(w - cut, h)))
		return parcels
	if h >= 4 and w <= 2:
		var cut_y := h / 2
		parcels.append(Rect2i(block.position, Vector2i(w, cut_y)))
		parcels.append(Rect2i(Vector2i(block.position.x, block.position.y + cut_y), Vector2i(w, h - cut_y)))
		return parcels
	parcels.append(block)
	return parcels


func _is_campus_block(block: Rect2i) -> bool:
	var campus := _campus_cell()
	if campus == INVALID_CELL:
		return false
	if block.has_point(campus):
		return true
	return block.position + block.size / 2 == campus


func _campus_cell() -> Vector2i:
	if map == null or map.district_data == null:
		return INVALID_CELL
	var v: Variant = map.district_data.get("campus_building_cell")
	if typeof(v) != TYPE_VECTOR2I:
		return INVALID_CELL
	return v


func _campus_entrance_cell() -> Vector2i:
	if map == null or map.district_data == null:
		return INVALID_CELL
	var v: Variant = map.district_data.get("campus_entrance")
	if typeof(v) != TYPE_VECTOR2I:
		return INVALID_CELL
	return v


func _is_building_cell(cell: Vector2i) -> bool:
	if map.district_data == null:
		return false
	if not map.is_cell_valid(cell) or map.is_cell_in_plaza(cell):
		return false
	for block in map.district_data.building_blocks:
		if block.has_point(cell):
			return true
	return false


func _cell_center(cell: Vector2i) -> Vector2:
	return to_local(map.cell_to_world(cell))


func _cell_quad(cell: Vector2i, inset: float = 0.0) -> PackedVector2Array:
	var c := _cell_center(cell)
	var hw := HALF_W - inset
	var hh := HALF_H - inset
	return PackedVector2Array([
		c + Vector2(0, -hh),
		c + Vector2(hw, 0),
		c + Vector2(0, hh),
		c + Vector2(-hw, 0),
	])


func _block_quad(block: Rect2i) -> PackedVector2Array:
	var top_c := _cell_center(block.position)
	var right_c := _cell_center(Vector2i(block.end.x - 1, block.position.y))
	var bottom_c := _cell_center(Vector2i(block.end.x - 1, block.end.y - 1))
	var left_c := _cell_center(Vector2i(block.position.x, block.end.y - 1))
	return PackedVector2Array([
		top_c + Vector2(0, -HALF_H),
		right_c + Vector2(HALF_W, 0),
		bottom_c + Vector2(0, HALF_H),
		left_c + Vector2(-HALF_W, 0),
	])


func _lift_quad(q: PackedVector2Array, h: float) -> PackedVector2Array:
	var r := PackedVector2Array()
	r.resize(q.size())
	for i in q.size():
		r[i] = q[i] + Vector2(0, -h)
	return r


func _draw_poly(pts: PackedVector2Array, fill: Color, outline: Color = Color(0, 0, 0, 0), width: float = 1.0) -> void:
	if pts.size() < 3:
		return
	draw_colored_polygon(pts, fill)
	if outline.a <= 0.0:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, outline, width, true)


func _wall_point(a: Vector2, b: Vector2, h: float, u: float, v: float) -> Vector2:
	return a.lerp(b, clampf(u, 0.0, 1.0)) + Vector2(0, -h * clampf(v, 0.0, 1.0))


func _wall_quad(a: Vector2, b: Vector2, h: float, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([
		_wall_point(a, b, h, u0, v1),
		_wall_point(a, b, h, u1, v1),
		_wall_point(a, b, h, u1, v0),
		_wall_point(a, b, h, u0, v0),
	])


# ------------------------------------------------------------------------------
# Plaza ajardinada (suelo plano, centro despejado)
# ------------------------------------------------------------------------------

func _draw_plaza_floor() -> void:
	var rect := map.plaza_rect
	var gate := _plaza_gate_cells()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, y)
			var is_border := (
				x == rect.position.x or x == rect.end.x - 1
				or y == rect.position.y or y == rect.end.y - 1
			)
			var is_gate := _cell_listed(gate, cell)
			if is_border and not is_gate:
				_draw_poly(_cell_quad(cell, 3.0), Color(0.78, 0.62, 0.28, 0.55), Color(0.62, 0.44, 0.18, 0.4), 1.0)
				_draw_garden_bed(cell)
			elif is_gate:
				_draw_poly(_cell_quad(cell, 2.5), Color(0.90, 0.78, 0.42, 0.42), Color(0.72, 0.52, 0.22, 0.35), 1.0)
				_draw_threshold(cell)
			else:
				_draw_poly(_cell_quad(cell, 1.5), Color(0.93, 0.82, 0.48, 0.28), Color(0.78, 0.62, 0.30, 0.22), 0.8)
				_draw_paving_joints(cell)

	var center := _cell_center(rect.position + rect.size / 2)
	_draw_plaza_medallion(center)


func _plaza_gate_cells() -> Array[Vector2i]:
	var r := map.plaza_rect
	var cx := r.position.x + r.size.x / 2
	var cy := r.position.y + r.size.y / 2
	return [
		Vector2i(cx, r.position.y),
		Vector2i(cx, r.end.y - 1),
		Vector2i(r.position.x, cy),
		Vector2i(r.end.x - 1, cy),
	]


func _draw_paving_joints(cell: Vector2i) -> void:
	var q := _cell_quad(cell, 4.0)
	var mid_a := q[0].lerp(q[2], 0.5)
	var mid_b := q[1].lerp(q[3], 0.5)
	var col := Color(0.72, 0.56, 0.28, 0.22)
	draw_line(q[0].lerp(q[1], 0.5), q[3].lerp(q[2], 0.5), col, 1.0)
	draw_line(mid_a, mid_b, col, 1.0)


func _draw_garden_bed(cell: Vector2i) -> void:
	var q := _cell_quad(cell, 7.0)
	_draw_poly(q, Color(0.36, 0.52, 0.28, 0.92), Color(0.28, 0.40, 0.18, 0.8), 1.0)
	var inner := _cell_quad(cell, 11.0)
	_draw_poly(inner, Color(0.46, 0.62, 0.30, 0.95), Color(0.32, 0.46, 0.20, 0.0), 0.0)
	var c := _cell_center(cell)
	var n := _h01(cell.x, cell.y, 9)
	for i in 5:
		var ang := n * TAU + float(i) * 1.26
		var p := c + Vector2(cos(ang), sin(ang) * 0.55) * (4.0 + float(i % 3))
		var flower := Color(0.86, 0.42, 0.38) if i % 2 == 0 else Color(0.92, 0.74, 0.28)
		draw_circle(p, 1.15, flower)
	_draw_hedge_arc(cell)


func _draw_hedge_arc(cell: Vector2i) -> void:
	var c := _cell_center(cell)
	var rect := map.plaza_rect
	var outward := Vector2.ZERO
	if cell.x == rect.position.x:
		outward += Vector2(-1, 0.45)
	if cell.x == rect.end.x - 1:
		outward += Vector2(1, 0.45)
	if cell.y == rect.position.y:
		outward += Vector2(0.2, -1)
	if cell.y == rect.end.y - 1:
		outward += Vector2(-0.2, 1)
	if outward == Vector2.ZERO:
		return
	var p := c + outward.normalized() * 7.0
	draw_set_transform(p + Vector2(0, 2), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 5.5, Color(0.12, 0.10, 0.06, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(p + Vector2(-2, -1), 4.6, Color(0.22, 0.38, 0.18, 0.95))
	draw_circle(p + Vector2(2, 0), 4.2, Color(0.30, 0.48, 0.22, 0.95))
	draw_circle(p + Vector2(0, -3), 3.4, Color(0.42, 0.60, 0.28, 0.9))


func _draw_threshold(cell: Vector2i) -> void:
	var c := _cell_center(cell)
	var rect := map.plaza_rect
	var along := Vector2(HALF_W * 0.55, HALF_H * 0.55)
	if cell.x == rect.position.x or cell.x == rect.end.x - 1:
		along = Vector2(HALF_W * 0.22, HALF_H * 0.7)
	draw_line(c - along, c + along, Color(0.96, 0.86, 0.50, 0.55), 2.4)


func _draw_plaza_medallion(center: Vector2) -> void:
	var rings := [
		[10.0, 5.0, Color(0.72, 0.52, 0.22, 0.55)],
		[7.5, 3.8, Color(0.90, 0.76, 0.38, 0.7)],
		[4.2, 2.1, Color(0.45, 0.62, 0.58, 0.55)],
		[2.2, 1.1, Color(0.96, 0.88, 0.52, 0.8)],
	]
	for ring in rings:
		var q := PackedVector2Array([
			center + Vector2(0, -ring[1]),
			center + Vector2(ring[0], 0),
			center + Vector2(0, ring[1]),
			center + Vector2(-ring[0], 0),
		])
		_draw_poly(q, ring[2], Color(0.62, 0.42, 0.16, 0.4), 1.0)
	draw_circle(center + Vector2(-1, -1), 1.1, Color(0.98, 0.92, 0.70, 0.85))


func _collect_plaza_furniture() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rect := map.plaza_rect
	var corners: Array[Vector2i] = [
		rect.position,
		Vector2i(rect.end.x - 1, rect.position.y),
		Vector2i(rect.position.x, rect.end.y - 1),
		Vector2i(rect.end.x - 1, rect.end.y - 1),
	]
	for cell in corners:
		var c := _cell_center(cell)
		var inward := _cell_center(rect.position + rect.size / 2) - c
		if inward.length() < 0.01:
			continue
		var dir := inward.normalized()
		var base := c + dir * 4.0
		var perp := Vector2(-dir.y, dir.x)
		result.append({"kind": &"tree", "pos": base, "seed": cell.x * 13 + cell.y * 7, "scale": 0.92})
		result.append({"kind": &"lamp", "pos": base + perp * 8.0})
	return result


func _draw_lamp(base: Vector2) -> void:
	draw_set_transform(base + Vector2(2, 3), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 3.0, Color(0.12, 0.09, 0.06, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(base, base + Vector2(0, -17), Color(0.32, 0.24, 0.18, 0.95), 1.7)
	draw_circle(base + Vector2(0, -18), 3.1, Color(0.98, 0.84, 0.42, 0.92))
	draw_circle(base + Vector2(0, -18), 6.0, Color(0.98, 0.78, 0.32, 0.16))


# ------------------------------------------------------------------------------
# Calles, aceras y marcas viales
# ------------------------------------------------------------------------------

func _draw_roads_and_walks() -> void:
	var plaza_c := map.plaza_rect.position + map.plaza_rect.size / 2
	for y in map.grid_size.y:
		for x in map.grid_size.x:
			var cell := Vector2i(x, y)
			if not map.is_cell_valid(cell) or _is_building_cell(cell):
				continue
			if map.is_cell_in_plaza(cell):
				continue
			_draw_sidewalks(cell)
			var is_av_x := x == plaza_c.x
			var is_av_y := y == plaza_c.y
			if is_av_x:
				_draw_center_dash(cell, Vector2i(0, 1))
			elif is_av_y:
				_draw_center_dash(cell, Vector2i(1, 0))
			if is_av_x or is_av_y:
				_draw_crosswalk_if_needed(cell)


func _draw_sidewalks(cell: Vector2i) -> void:
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	var q := _cell_quad(cell)
	var center := _cell_center(cell)
	for d in dirs:
		if not _is_building_cell(cell + d):
			continue
		var edge_a: Vector2
		var edge_b: Vector2
		if d == Vector2i(1, 0):
			edge_a = q[1]
			edge_b = q[2]
		elif d == Vector2i(0, 1):
			edge_a = q[2]
			edge_b = q[3]
		elif d == Vector2i(-1, 0):
			edge_a = q[3]
			edge_b = q[0]
		else:
			edge_a = q[0]
			edge_b = q[1]
		var inset := (center - (edge_a + edge_b) * 0.5) * 0.48
		var inner_a := edge_a + inset
		var inner_b := edge_b + inset
		var walk := PackedVector2Array([edge_a, edge_b, inner_b, inner_a])
		_draw_poly(walk, Color(0.78, 0.70, 0.58, 0.92), Color(0.58, 0.50, 0.40, 0.7), 1.0)
		draw_line(inner_a, inner_b, Color(0.52, 0.44, 0.34, 0.55), 1.15)


func _draw_center_dash(cell: Vector2i, step: Vector2i) -> void:
	var nxt := cell + step
	if not map.is_cell_valid(nxt) or map.is_cell_in_plaza(nxt) or _is_building_cell(nxt):
		return
	if not map.is_cell_walkable(nxt) and not map.dynamic_blocked_cells.has(nxt):
		return
	_draw_dashed(_cell_center(cell), _cell_center(nxt), Color(0.93, 0.78, 0.28, 0.72), 1.35, 6.5, 4.5)


func _draw_dashed(from: Vector2, to: Vector2, col: Color, width: float, dash: float, gap: float) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.5:
		return
	var dir := delta / length
	var t := 0.0
	while t < length:
		var a := from + dir * t
		var b := from + dir * minf(t + dash, length)
		draw_line(a, b, col, width, true)
		t += dash + gap


func _draw_crosswalk_if_needed(cell: Vector2i) -> void:
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	for d in dirs:
		if not map.is_cell_in_plaza(cell + d):
			continue
		var center := _cell_center(cell)
		var along := _cell_center(cell + d) - center
		if along.length() < 1.0:
			continue
		along = along.normalized()
		var across := Vector2(-along.x, along.y)
		for i in range(-5, 6):
			var p := center + across * (float(i) * 6.5)
			draw_line(p - along * 9.0, p + along * 9.0, Color(0.95, 0.92, 0.84, 0.78), 2.6, true)
		return


# ------------------------------------------------------------------------------
# Edificios
# ------------------------------------------------------------------------------

func _draw_building_shadow(info: Dictionary) -> void:
	var rect: Rect2i = info["rect"]
	var q := _block_quad(rect)
	var h: float = _style_for(info)["height"]
	var shift := Vector2(5.5 + h * 0.04, 3.5 + h * 0.03)
	var sq := PackedVector2Array()
	for i in q.size():
		sq.append(q[i] + shift)
	_draw_poly(sq, Color(0.16, 0.10, 0.06, 0.30))


func _draw_building(info: Dictionary) -> void:
	var rect: Rect2i = info["rect"]
	var campus: bool = info["campus"]
	var style := _style_for(info)
	var q := _block_quad(rect)
	var h: float = style["height"]
	var roof := _lift_quad(q, h)
	var wall_l: Color = style["wall_l"]
	var wall_r: Color = style["wall_r"]
	var trim: Color = style["trim"]
	var roof_col: Color = style["roof"]

	var left_a: Vector2 = q[3]
	var left_b: Vector2 = q[2]
	var right_a: Vector2 = q[1]
	var right_b: Vector2 = q[2]

	_draw_poly(
		PackedVector2Array([left_a, left_b, roof[2], roof[3]]),
		wall_l,
		trim.darkened(0.35),
		1.05
	)
	_draw_poly(
		PackedVector2Array([right_a, right_b, roof[2], roof[1]]),
		wall_r,
		trim.darkened(0.45),
		1.05
	)

	_draw_rustication(left_a, left_b, h, wall_l.darkened(0.12))
	_draw_rustication(right_a, right_b, h, wall_r.darkened(0.1))
	_draw_quoins(left_a, left_b, h, trim)
	_draw_quoins(right_a, right_b, h, trim.darkened(0.08))
	_draw_floor_lines(left_a, left_b, h, int(style["floors"]), trim.darkened(0.25))
	_draw_floor_lines(right_a, right_b, h, int(style["floors"]), trim.darkened(0.35))

	if campus:
		_draw_campus_facade(rect, left_a, left_b, right_a, right_b, h, style)
	else:
		_draw_windows(left_a, left_b, h, int(style["cols_l"]), int(style["floors"]), style, rect.position.x)
		_draw_windows(right_a, right_b, h, int(style["cols_r"]), int(style["floors"]), style, rect.position.y + 17)
		if bool(style["shop"]):
			_draw_shopfront(right_a, right_b, h, style)
		else:
			_draw_simple_door(rect, left_a, left_b, right_a, right_b, h, style)

	_draw_poly(_wall_quad(left_a, left_b, h, 0.0, 1.0, 0.90, 1.0), trim * Color(1, 1, 1, 0.55))
	_draw_poly(_wall_quad(right_a, right_b, h, 0.0, 1.0, 0.90, 1.0), trim.darkened(0.12) * Color(1, 1, 1, 0.5))
	_draw_poly(roof, roof_col, roof_col.darkened(0.35), 1.15)
	_draw_roof_tiles(roof, style)
	draw_line(roof[0], roof[3], roof_col.lightened(0.28), 1.6, true)
	draw_line(roof[0], roof[1], roof_col.lightened(0.12), 1.2, true)
	draw_line(roof[3], roof[2], trim.darkened(0.2), 1.6, true)
	draw_line(roof[1], roof[2], trim.darkened(0.3), 1.6, true)

	if campus:
		_draw_campus_roof(q, h, style)
	else:
		_draw_roof_props(roof, rect, style)

	draw_line(left_a, roof[3], Color(1.0, 0.96, 0.88, 0.22), 1.25, true)


func _style_for(info: Dictionary) -> Dictionary:
	var rect: Rect2i = info["rect"]
	var campus: bool = info["campus"]
	var idx: int = info["index"]
	var area := rect.size.x * rect.size.y
	if campus:
		return {
			"height": 52.0,
			"wall_l": Color(0.93, 0.86, 0.72),
			"wall_r": Color(0.74, 0.60, 0.44),
			"roof": Color(0.66, 0.24, 0.18),
			"roof_line": Color(0.48, 0.16, 0.12, 0.55),
			"trim": Color(0.96, 0.90, 0.78),
			"glass": Color(0.20, 0.32, 0.42),
			"glass_lit": Color(0.96, 0.84, 0.52),
			"frame": Color(0.42, 0.30, 0.20),
			"floors": 4,
			"cols_l": maxi(2, rect.size.y),
			"cols_r": maxi(3, rect.size.y + 1),
			"shop": false,
			"kind": &"campus",
		}
	var pal := _palette((rect.position.x * 3 + rect.position.y * 5 + idx * 11) % 8)
	var h := clampf(26.0 + float(area) * 1.7 + _h01(rect.position.x, rect.position.y, 4) * 8.0, 26.0, 46.0)
	var floors := clampi(int(h / 13.0), 2, 4)
	var shop := area <= 6 and _h01(rect.position.x, rect.position.y, 8) > 0.58
	var roof_c: Color = pal[2]
	var trim_c: Color = pal[3]
	return {
		"height": h,
		"wall_l": pal[0],
		"wall_r": pal[1],
		"roof": roof_c,
		"roof_line": roof_c.darkened(0.28) * Color(1, 1, 1, 0.55),
		"trim": trim_c,
		"glass": pal[4],
		"glass_lit": Color(0.98, 0.86, 0.52),
		"frame": trim_c.darkened(0.35),
		"floors": floors,
		"cols_l": maxi(1, rect.size.y),
		"cols_r": maxi(1, rect.size.x),
		"shop": shop,
		"kind": pal[5],
	}


func _palette(i: int) -> Array:
	match i:
		0:
			return [Color(0.90, 0.78, 0.60), Color(0.70, 0.54, 0.38), Color(0.72, 0.32, 0.22), Color(0.96, 0.90, 0.78), Color(0.22, 0.34, 0.42), &"colonial"]
		1:
			return [Color(0.86, 0.62, 0.42), Color(0.64, 0.42, 0.28), Color(0.55, 0.22, 0.18), Color(0.90, 0.78, 0.62), Color(0.18, 0.28, 0.36), &"ochre"]
		2:
			return [Color(0.82, 0.66, 0.62), Color(0.62, 0.44, 0.42), Color(0.50, 0.38, 0.34), Color(0.92, 0.84, 0.78), Color(0.26, 0.30, 0.38), &"rose"]
		3:
			return [Color(0.70, 0.76, 0.62), Color(0.50, 0.56, 0.42), Color(0.70, 0.36, 0.24), Color(0.90, 0.88, 0.74), Color(0.20, 0.32, 0.30), &"sage"]
		4:
			return [Color(0.94, 0.90, 0.82), Color(0.74, 0.68, 0.58), Color(0.58, 0.20, 0.16), Color(0.98, 0.94, 0.86), Color(0.24, 0.36, 0.46), &"white"]
		5:
			return [Color(0.78, 0.48, 0.36), Color(0.58, 0.32, 0.24), Color(0.42, 0.28, 0.24), Color(0.88, 0.72, 0.58), Color(0.16, 0.24, 0.30), &"brick"]
		6:
			return [Color(0.88, 0.72, 0.52), Color(0.68, 0.50, 0.34), Color(0.38, 0.42, 0.32), Color(0.94, 0.84, 0.66), Color(0.22, 0.28, 0.26), &"olive"]
		_:
			return [Color(0.80, 0.76, 0.70), Color(0.58, 0.54, 0.50), Color(0.48, 0.46, 0.44), Color(0.92, 0.90, 0.86), Color(0.18, 0.28, 0.36), &"modern"]


func _draw_rustication(a: Vector2, b: Vector2, h: float, col: Color) -> void:
	_draw_poly(_wall_quad(a, b, h, 0.0, 1.0, 0.0, 0.16), col)


func _draw_floor_lines(a: Vector2, b: Vector2, h: float, floors: int, col: Color) -> void:
	for f in range(1, floors):
		var v := 0.16 + 0.76 * (float(f) / float(floors))
		draw_line(_wall_point(a, b, h, 0.04, v), _wall_point(a, b, h, 0.96, v), Color(col.r, col.g, col.b, 0.35), 1.0)


func _draw_quoins(a: Vector2, b: Vector2, h: float, col: Color) -> void:
	_draw_poly(_wall_quad(a, b, h, 0.0, 0.06, 0.16, 0.96), col * Color(1, 1, 1, 0.55))
	_draw_poly(_wall_quad(a, b, h, 0.94, 1.0, 0.16, 0.96), col * Color(1, 1, 1, 0.4))


func _draw_windows(a: Vector2, b: Vector2, h: float, cols: int, floors: int, style: Dictionary, salt: int) -> void:
	cols = maxi(cols, 1)
	floors = maxi(floors, 2)
	var frame: Color = style["frame"]
	var glass_dim: Color = style["glass"]
	var glass_lit: Color = style["glass_lit"]
	var kind: StringName = style["kind"]
	var base_v := 0.18
	var top_v := 0.90
	var span := (top_v - base_v) / float(floors)
	for row in floors:
		var v0 := base_v + span * float(row) + span * 0.16
		var v1 := base_v + span * float(row + 1) - span * 0.12
		if v1 <= v0:
			continue
		for col in cols:
			var u0 := (float(col) + 0.18) / float(cols)
			var u1 := (float(col) + 0.82) / float(cols)
			var lit := _h01(salt + col * 3, row * 11, 5) > 0.62
			var glass := glass_lit.lerp(glass_dim, 0.28) if lit else glass_dim
			var wq := _wall_quad(a, b, h, u0, u1, v0, v1)
			_draw_poly(wq, glass, frame, 0.9)
			if kind != &"modern":
				draw_line(
					_wall_point(a, b, h, (u0 + u1) * 0.5, v0),
					_wall_point(a, b, h, (u0 + u1) * 0.5, v1),
					Color(frame.r, frame.g, frame.b, 0.65),
					0.8
				)
			else:
				draw_line(
					_wall_point(a, b, h, u0, (v0 + v1) * 0.5),
					_wall_point(a, b, h, u1, (v0 + v1) * 0.5),
					Color(frame.r, frame.g, frame.b, 0.5),
					0.8
				)


func _draw_shopfront(a: Vector2, b: Vector2, h: float, style: Dictionary) -> void:
	var glass: Color = style["glass"]
	var frame: Color = style["frame"]
	var roof_c: Color = style["roof"]
	var pane := _wall_quad(a, b, h, 0.12, 0.88, 0.02, 0.28)
	_draw_poly(pane, glass.lightened(0.12), frame, 1.1)
	draw_line(_wall_point(a, b, h, 0.5, 0.02), _wall_point(a, b, h, 0.5, 0.28), frame, 1.0)
	var awning := PackedVector2Array([
		_wall_point(a, b, h, 0.08, 0.30),
		_wall_point(a, b, h, 0.92, 0.30),
		_wall_point(a, b, h, 0.88, 0.36),
		_wall_point(a, b, h, 0.12, 0.36),
	])
	_draw_poly(awning, roof_c.lightened(0.08), roof_c.darkened(0.2), 1.0)


func _draw_simple_door(rect: Rect2i, left_a: Vector2, left_b: Vector2, right_a: Vector2, right_b: Vector2, h: float, style: Dictionary) -> void:
	var face := _street_face(rect)
	var a := right_a
	var b := right_b
	if face == &"left":
		a = left_a
		b = left_b
	var door := _wall_quad(a, b, h, 0.42, 0.58, 0.0, 0.28)
	_draw_poly(door, Color(0.28, 0.18, 0.12), style["frame"], 1.0)
	draw_circle(_wall_point(a, b, h, 0.545, 0.14), 0.8, Color(0.82, 0.68, 0.32, 0.9))


func _street_face(rect: Rect2i) -> StringName:
	var right_open := false
	var left_open := false
	for y in range(rect.position.y, rect.end.y):
		var east := Vector2i(rect.end.x, y)
		var west := Vector2i(rect.position.x - 1, y)
		if map.is_cell_valid(east) and map.is_cell_walkable(east):
			right_open = true
		if map.is_cell_valid(west) and map.is_cell_walkable(west):
			left_open = true
	if right_open:
		return &"right"
	if left_open:
		return &"left"
	return &"right"


func _draw_roof_tiles(roof: PackedVector2Array, style: Dictionary) -> void:
	var steps := 5
	var col: Color = style["roof_line"]
	for i in range(1, steps):
		var t := float(i) / float(steps)
		draw_line(roof[0].lerp(roof[3], t), roof[1].lerp(roof[2], t), col, 0.9)
		draw_line(roof[0].lerp(roof[1], t), roof[3].lerp(roof[2], t), col, 0.8)
	var inner := PackedVector2Array([
		roof[0].lerp(roof[2], 0.18),
		roof[1].lerp(roof[3], 0.18),
		roof[2].lerp(roof[0], 0.18),
		roof[3].lerp(roof[1], 0.18),
	])
	var roof_c: Color = style["roof"]
	_draw_poly(inner, roof_c.lightened(0.08) * Color(1, 1, 1, 0.35))


func _draw_roof_props(roof: PackedVector2Array, rect: Rect2i, style: Dictionary) -> void:
	var c := (roof[0] + roof[1] + roof[2] + roof[3]) * 0.25
	var roll := _h01(rect.position.x, rect.position.y, 12)
	if roll > 0.35:
		_draw_mini_prism(c + Vector2(-5, 1), 4.5, 2.2, 5.0, Color(0.62, 0.64, 0.66), Color(0.42, 0.44, 0.48))
	var trim: Color = style["trim"]
	if roll > 0.62:
		_draw_tank(c + Vector2(6, -1), trim.darkened(0.15))
	if roll < 0.28:
		var rail_col := trim.darkened(0.2)
		for i in 4:
			var t := 0.2 + float(i) * 0.2
			var p := roof[0].lerp(roof[1], t)
			draw_line(p, p + Vector2(0, -3.2), rail_col, 1.0)


func _draw_mini_prism(center: Vector2, hw: float, hh: float, h: float, top: Color, side: Color) -> void:
	var q := PackedVector2Array([
		center + Vector2(0, -hh),
		center + Vector2(hw, 0),
		center + Vector2(0, hh),
		center + Vector2(-hw, 0),
	])
	var roof := _lift_quad(q, h)
	_draw_poly(PackedVector2Array([q[3], q[2], roof[2], roof[3]]), side.lightened(0.08))
	_draw_poly(PackedVector2Array([q[1], q[2], roof[2], roof[1]]), side.darkened(0.12))
	_draw_poly(roof, top, top.darkened(0.25), 0.8)


func _draw_tank(center: Vector2, col: Color) -> void:
	draw_set_transform(center + Vector2(0, 2), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 3.6, col.darkened(0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(center + Vector2(-3.2, -6), Vector2(6.4, 6)), col.darkened(0.1), true)
	draw_set_transform(center + Vector2(0, -6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 3.6, col.lightened(0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_campus_facade(rect: Rect2i, left_a: Vector2, left_b: Vector2, right_a: Vector2, right_b: Vector2, h: float, style: Dictionary) -> void:
	var face := _campus_door_face(rect)
	var door_a := right_a
	var door_b := right_b
	var other_a := left_a
	var other_b := left_b
	if face == &"left":
		door_a = left_a
		door_b = left_b
		other_a = right_a
		other_b = right_b

	var trim: Color = style["trim"]
	var frame: Color = style["frame"]
	var glass: Color = style["glass"]
	_draw_windows(other_a, other_b, h, int(style["cols_l"]), 4, style, 40)
	_draw_windows(door_a, door_b, h, int(style["cols_r"]), 4, style, 77)

	var col_u := PackedFloat32Array([0.14, 0.32, 0.68, 0.86])
	for i in col_u.size():
		var u := col_u[i]
		var col_q := _wall_quad(door_a, door_b, h, u - 0.03, u + 0.03, 0.0, 0.86)
		_draw_poly(col_q, trim, trim.darkened(0.3), 0.8)
		var cap := _wall_quad(door_a, door_b, h, u - 0.045, u + 0.045, 0.84, 0.90)
		_draw_poly(cap, trim.lightened(0.08))

	var door := PackedVector2Array([
		_wall_point(door_a, door_b, h, 0.38, 0.0),
		_wall_point(door_a, door_b, h, 0.62, 0.0),
		_wall_point(door_a, door_b, h, 0.62, 0.38),
		_wall_point(door_a, door_b, h, 0.50, 0.50),
		_wall_point(door_a, door_b, h, 0.38, 0.38),
	])
	_draw_poly(door, Color(0.26, 0.16, 0.10), frame, 1.15)
	_draw_poly(_wall_quad(door_a, door_b, h, 0.39, 0.49, 0.04, 0.30), glass.darkened(0.1))
	_draw_poly(_wall_quad(door_a, door_b, h, 0.51, 0.61, 0.04, 0.30), glass.darkened(0.1))

	var lintel := _wall_quad(door_a, door_b, h, 0.32, 0.68, 0.50, 0.58)
	_draw_poly(lintel, trim, trim.darkened(0.25), 0.8)

	var step := _wall_quad(door_a, door_b, h, 0.34, 0.66, 0.0, 0.05)
	_draw_poly(step, trim.darkened(0.12))


func _campus_door_face(rect: Rect2i) -> StringName:
	var e := _campus_entrance_cell()
	if e != INVALID_CELL:
		if e.x >= rect.end.x:
			return &"right"
		if e.y >= rect.end.y:
			return &"left"
		if e.x < rect.position.x:
			return &"left"
		if e.y < rect.position.y:
			return &"right"
	return _street_face(rect)


func _draw_campus_roof(foot: PackedVector2Array, h: float, style: Dictionary) -> void:
	var inset := PackedVector2Array()
	var c := (foot[0] + foot[1] + foot[2] + foot[3]) * 0.25
	for i in 4:
		inset.append(foot[i].lerp(c, 0.38))
	# Cuerpo superior y cúpula sobre la azotea, sin salir de la manzana.
	inset = _lift_quad(inset, h)
	var nave_roof := _lift_quad(inset, 10.0)
	var wall_l: Color = style["wall_l"]
	var wall_r: Color = style["wall_r"]
	var trim: Color = style["trim"]
	var roof_c: Color = style["roof"]
	_draw_poly(PackedVector2Array([inset[3], inset[2], nave_roof[2], nave_roof[3]]), wall_l.darkened(0.06), trim.darkened(0.3), 0.8)
	_draw_poly(PackedVector2Array([inset[1], inset[2], nave_roof[2], nave_roof[1]]), wall_r.darkened(0.08), trim.darkened(0.35), 0.8)
	_draw_poly(nave_roof, roof_c.lightened(0.05), roof_c.darkened(0.3), 1.05)
	_draw_roof_tiles(nave_roof, style)

	var apex := (nave_roof[0] + nave_roof[1] + nave_roof[2] + nave_roof[3]) * 0.25 + Vector2(0, -6)
	_draw_dome(apex, style)


func _draw_dome(center: Vector2, style: Dictionary) -> void:
	var copper := Color(0.62, 0.42, 0.24)
	draw_set_transform(center + Vector2(2, 3), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.5, Color(0.14, 0.08, 0.05, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(center + Vector2(0, 2), 0.0, Vector2(1.0, 0.48))
	draw_circle(Vector2.ZERO, 7.2, copper.darkened(0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(center + Vector2(0, -1), 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, 6.4, copper)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(center + Vector2(-1, -4), 0.0, Vector2(1.0, 0.52))
	draw_circle(Vector2.ZERO, 4.4, copper.lightened(0.18))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var trim: Color = style["trim"]
	draw_circle(center + Vector2(-1.5, -5.2), 1.6, trim.lightened(0.05))
	draw_circle(center + Vector2(-1.6, -6.4), 0.9, copper.lightened(0.1))


# ------------------------------------------------------------------------------
# Arbolado de acera
# ------------------------------------------------------------------------------

func _collect_street_trees() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var used: Dictionary = {}
	var plaza_c := map.plaza_rect.position + map.plaza_rect.size / 2
	for block in map.district_data.building_blocks:
		var corners: Array[Vector2i] = [
			block.position,
			Vector2i(block.end.x - 1, block.position.y),
			Vector2i(block.position.x, block.end.y - 1),
			Vector2i(block.end.x - 1, block.end.y - 1),
		]
		for corner in corners:
			if _h01(corner.x, corner.y, 3) < 0.38:
				continue
			# Solo aceras visibles. Dibujar tras la fachada evita tapar la copa.
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var street := corner + d
				if used.has(street):
					continue
				if not map.is_cell_valid(street) or map.is_cell_in_plaza(street):
					continue
				if street.x == plaza_c.x or street.y == plaza_c.y or street == map.district_data.campus_entrance:
					continue
				if not map.is_cell_walkable(street) or _is_building_cell(street):
					continue
				used[street] = true
				var b := _cell_center(corner)
				var s := _cell_center(street)
				var dir := s - b
				if dir.length() < 1.0:
					continue
				result.append({
					"pos": s - dir.normalized() * 11.0,
					"depth": _block_quad(block)[2].y + 1.0,
					"seed": corner.x * 19 + corner.y * 5,
					"scale": 1.25 + _h01(corner.x, corner.y, 2) * 0.6,
				})
				break
	return result


func _draw_tree(base: Vector2, seed: int, scale: float) -> void:
	var r := 8.6 * scale
	draw_set_transform(base + Vector2(3, 3), 0.0, Vector2(1.0, 0.48))
	draw_circle(Vector2.ZERO, r * 0.85, Color(0.12, 0.09, 0.05, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(base, base + Vector2(0, -r * 1.35), Color(0.32, 0.21, 0.12), 3.5)
	var canopy := base + Vector2(0, -r * 1.5)
	var shade := Color(0.22, 0.38, 0.18) if seed % 2 == 0 else Color(0.28, 0.42, 0.16)
	draw_circle(canopy + Vector2(2, 2), r * 0.72, shade.darkened(0.18))
	draw_circle(canopy + Vector2(-3, 1), r * 0.64, shade)
	draw_circle(canopy + Vector2(3, 0), r * 0.58, shade.lightened(0.08))
	draw_circle(canopy + Vector2(-1, -3), r * 0.52, Color(0.48, 0.64, 0.30, 0.95))
	draw_circle(canopy + Vector2(-2.5, -4), r * 0.22, Color(0.70, 0.82, 0.42, 0.55))


func _cell_listed(cells: Array[Vector2i], cell: Vector2i) -> bool:
	for c in cells:
		if c == cell:
			return true
	return false


func _h01(x: int, y: int, salt: int = 0) -> float:
	var n: int = x * 374761393 + y * 668265263 + salt * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float(absi(n) % 10000) / 10000.0
