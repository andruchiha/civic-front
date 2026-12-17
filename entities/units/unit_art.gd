extends RefCounted
## Miniaturas 2.5D (maqueta urbana). Lo invoca Unit._draw() via UnitArt.draw_unit().

const _SKIN: Array[Color] = [
	Color(0.94, 0.80, 0.66),
	Color(0.88, 0.70, 0.54),
	Color(0.78, 0.56, 0.40),
	Color(0.66, 0.44, 0.30),
	Color(0.50, 0.32, 0.22),
	Color(0.90, 0.74, 0.58),
]
const _HAIR: Array[Color] = [
	Color(0.10, 0.08, 0.07),
	Color(0.20, 0.12, 0.08),
	Color(0.32, 0.18, 0.10),
	Color(0.42, 0.24, 0.12),
	Color(0.14, 0.14, 0.16),
	Color(0.50, 0.30, 0.14),
	Color(0.16, 0.28, 0.52),
]
const _INK := Color(0.10, 0.07, 0.05, 0.92)
const _PATH := Color(0.38, 0.90, 1.00, 0.94)
const _AMBER := Color(1.00, 0.72, 0.18, 1.00)


static func draw_unit(unit: Unit, facing: Vector2, stride: float) -> void:
	if unit.stats == null:
		return
	var face := facing if facing.length_squared() > 0.0001 else Vector2(1.0, 0.35)
	var step := clampf(stride, -1.0, 1.0)
	_draw_path(unit)
	_draw_heal(unit)
	_draw_select(unit)
	_draw_transit_ground(unit)
	_draw_shadow(unit, face, step)
	_draw_figure(unit, face, step)
	_draw_hp(unit, absf(step) * 1.3)
	_draw_transit_pin(unit, absf(step) * 1.3)


static func _draw_path(unit: Unit) -> void:
	if not unit.is_selected or not unit.has_move_order or unit.path_cells.is_empty() or unit.district_map == null:
		return
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in range(unit.path_index, unit.path_cells.size()):
		pts.append(unit.to_local(unit.district_map.cell_to_world(unit.path_cells[i])))
	if pts.size() < 2:
		return
	unit.draw_polyline(pts, Color(0.05, 0.10, 0.14, 0.72), 4.2, true)
	unit.draw_polyline(pts, _PATH, 2.05, true)
	var d: Vector2 = pts[pts.size() - 1]
	var diamond := PackedVector2Array([d + Vector2(0, -6), d + Vector2(9, 0), d + Vector2(0, 6), d + Vector2(-9, 0)])
	unit.draw_colored_polygon(diamond, Color(0.20, 0.70, 0.92, 0.88))
	unit.draw_polyline(diamond, Color(0.85, 0.97, 1.00, 0.95), 1.4, true)
	unit.draw_circle(d, 2.2, Color(1.00, 0.97, 0.80, 1.00))


static func _draw_heal(unit: Unit) -> void:
	if unit.stats.heal_radius <= 0.0:
		return
	if not unit.is_selected and unit._heal_pulse_timer <= 0.0:
		return
	var pulse := unit._heal_pulse_timer > 0.0
	var a := 0.26 if pulse else 0.10
	var r: float = unit.stats.heal_radius
	unit.draw_circle(Vector2.ZERO, r, Color(0.22, 0.90, 0.50, a))
	unit.draw_arc(Vector2.ZERO, r, 0.0, TAU, 42, Color(0.30, 0.96, 0.58, 0.72 if pulse else 0.55), 1.7, true)
	if pulse:
		unit.draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 28, Color(0.75, 1.00, 0.82, 0.35), 1.1, true)


static func _draw_select(unit: Unit) -> void:
	if not unit.is_selected:
		return
	var r := unit.get_selection_radius()
	unit.draw_set_transform(Vector2(0.0, 3.0), 0.0, Vector2(1.08, 0.46))
	unit.draw_circle(Vector2.ZERO, r, Color(0.35, 0.90, 1.00, 0.10))
	unit.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.40, 0.94, 1.00, 0.96), 2.35, true)
	unit.draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 24, Color(0.85, 0.97, 1.00, 0.35), 1.1, true)
	unit.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_transit_ground(unit: Unit) -> void:
	if not bool(unit.get("is_recruit_in_transit")):
		return
	unit.draw_set_transform(Vector2(0.0, 3.0), 0.0, Vector2(1.12, 0.48))
	unit.draw_circle(Vector2.ZERO, 15.0, Color(1.00, 0.62, 0.12, 0.16))
	unit.draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 28, Color(_AMBER.r, _AMBER.g, _AMBER.b, 0.95), 2.4, true)
	unit.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_shadow(unit: Unit, face: Vector2, step: float) -> void:
	var stretch := 1.08 + absf(step) * 0.18
	unit.draw_set_transform(Vector2(face.x * 2.2, 4.2), 0.0, Vector2(stretch, 0.44))
	unit.draw_circle(Vector2.ZERO, 11.5, Color(0.06, 0.04, 0.03, 0.40))
	unit.draw_circle(Vector2(-1.5, -0.4), 7.5, Color(0.05, 0.03, 0.02, 0.18))
	unit.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_hp(unit: Unit, bob: float) -> void:
	if unit.hp >= unit.stats.max_hp and not unit.is_selected:
		return
	var w := 28.0 if unit.get_role() != UnitStats.Role.RIOT_POLICE else 30.0
	var ratio := clampf(unit.hp / maxf(unit.stats.max_hp, 1.0), 0.0, 1.0)
	var pos := Vector2(-w * 0.5, -40.0 - bob)
	unit.draw_rect(Rect2(pos + Vector2(-1, -1), Vector2(w + 2, 6.5)), Color(0.06, 0.05, 0.04, 0.90), true)
	unit.draw_rect(Rect2(pos, Vector2(w, 4.5)), Color(0.12, 0.10, 0.09, 0.95), true)
	var fill := Color(0.93, 0.30, 0.24)
	if unit.get_faction() == UnitStats.Faction.CIVIC:
		fill = Color(0.30, 0.86, 0.42) if ratio > 0.55 else (Color(0.95, 0.78, 0.22) if ratio > 0.28 else Color(0.95, 0.40, 0.18))
	unit.draw_rect(Rect2(pos, Vector2(w * ratio, 4.5)), fill, true)
	if ratio > 0.04:
		unit.draw_rect(Rect2(pos + Vector2(0.0, 0.4), Vector2(w * ratio, 1.1)), fill.lightened(0.35), true)


static func _draw_transit_pin(unit: Unit, bob: float) -> void:
	if not bool(unit.get("is_recruit_in_transit")):
		return
	var p := Vector2(11.0, -31.0 - bob)
	unit.draw_colored_polygon(PackedVector2Array([p + Vector2(-3.6, 1.2), p + Vector2(3.6, 1.2), p + Vector2(0, 7.2)]), _AMBER)
	unit.draw_circle(p, 5.0, Color(0.12, 0.07, 0.02, 0.95))
	unit.draw_circle(p, 4.15, _AMBER)
	unit.draw_circle(p, 1.55, Color(1.00, 0.95, 0.70, 1.00))


static func _draw_figure(unit: Unit, face: Vector2, step: float) -> void:
	var flip := -1.0 if face.x < 0.0 else 1.0
	var origin := Vector2(face.x * absf(step) * 1.25, -absf(step) * 1.28)
	var back := face.y < -0.18
	var hit := unit._hit_flash_timer > 0.0
	var sid := absi(int(unit.get_instance_id()))
	var role: UnitStats.Role = unit.get_role()
	var skin: Color = _k(_SKIN[sid % _SKIN.size()], hit)
	var hair: Color = _k(_HAIR[sid % _HAIR.size()], hit)
	var bulk := 1.18 if role == UnitStats.Role.RIOT_POLICE else 1.0
	var shirt: Color
	var pants: Color
	var shoes: Color
	match role:
		UnitStats.Role.MEDIC:
			shirt = _k(unit.stats.body_color.lerp(Color(0.88, 0.93, 0.90), 0.18), hit)
			pants = _k(unit.stats.body_color.darkened(0.22), hit)
			shoes = _k(Color(0.93, 0.93, 0.90), hit)
		UnitStats.Role.RIOT_POLICE:
			shirt = _k(Color(0.16, 0.16, 0.19).lerp(unit.stats.body_color, 0.22), hit)
			pants = _k(Color(0.12, 0.12, 0.14), hit)
			shoes = _k(Color(0.08, 0.08, 0.09), hit)
		_:
			shirt = _k(unit.stats.body_color.lerp(Color(0.95, 0.82, 0.25), 0.08 * float(sid % 3)), hit, -0.04 * float(sid % 4))
			pants = _k(Color(0.20, 0.28, 0.44).lerp(unit.stats.body_color, 0.12), hit)
			shoes = _k(Color(0.90, 0.86, 0.78).lerp(unit.stats.accent_color, 0.15), hit)

	var sw := step * 5.15 * bulk
	var l_hip := Vector2(-3.5 * bulk, -10.6)
	var r_hip := Vector2(3.5 * bulk, -10.6)
	var l_foot := Vector2(-3.6 * bulk - sw, 1.35 - maxf(0.0, step) * 2.15)
	var r_foot := Vector2(3.6 * bulk + sw, 1.35 - maxf(0.0, -step) * 2.15)
	var l_sh := Vector2(-5.7 * bulk, -20.6)
	var r_sh := Vector2(5.7 * bulk, -20.6)
	var l_hand := Vector2(-6.0 * bulk + step * 4.5, -8.2 + absf(step) * 1.15)
	var r_hand := Vector2(6.0 * bulk - step * 4.5, -8.2 + absf(step) * 1.15)
	var head := Vector2(0.0, -27.4)
	var shorts := role == UnitStats.Role.STUDENT and sid % 5 == 0

	if back:
		_arm(unit, flip, origin, r_sh, r_hand, skin, shirt, bulk)
		_leg(unit, flip, origin, r_hip, r_foot, skin, pants, shoes, shorts, bulk)
		_leg(unit, flip, origin, l_hip, l_foot, skin, pants, shoes, shorts, bulk)
		_torso(unit, flip, origin, role, shirt, pants, skin, hit, bulk, sid)
		_head(unit, flip, origin, head, skin, hair, role, back, sid, hit, bulk)
		_arm(unit, flip, origin, l_sh, l_hand, skin, shirt, bulk)
		_gear(unit, flip, origin, role, back, hit, sid, l_sh, l_hand, r_hand, l_hip, bulk)
	else:
		_gear_back(unit, flip, origin, role, hit, sid, bulk)
		_arm(unit, flip, origin, l_sh, l_hand, skin, shirt, bulk)
		_leg(unit, flip, origin, l_hip, l_foot, skin, pants, shoes, shorts, bulk)
		_torso(unit, flip, origin, role, shirt, pants, skin, hit, bulk, sid)
		_leg(unit, flip, origin, r_hip, r_foot, skin, pants, shoes, shorts, bulk)
		_head(unit, flip, origin, head, skin, hair, role, back, sid, hit, bulk)
		_arm(unit, flip, origin, r_sh, r_hand, skin, shirt, bulk)
		_gear(unit, flip, origin, role, back, hit, sid, l_sh, l_hand, r_hand, l_hip, bulk)


static func _torso(
	u: Unit, f: float, o: Vector2, role: UnitStats.Role, shirt: Color, pants: Color,
	skin: Color, hit: bool, bulk: float, sid: int
) -> void:
	var y_hip := -10.4
	var y_sh := -21.0
	var wh := 4.7 * bulk
	var ws := 6.1 * bulk
	_poly(u, [
		_p(f, o, -wh - 0.9, y_hip), _p(f, o, wh + 0.9, y_hip),
		_p(f, o, ws + 0.9, y_sh), _p(f, o, -ws - 0.9, y_sh),
	], _INK)
	_poly(u, [_p(f, o, -wh, y_hip), _p(f, o, wh, y_hip), _p(f, o, ws, y_sh), _p(f, o, -ws, y_sh)], shirt)
	_poly(u, [_p(f, o, 0.2, y_hip), _p(f, o, wh, y_hip), _p(f, o, ws, y_sh), _p(f, o, 0.4, y_sh)], shirt.darkened(0.18))
	_poly(u, [
		_p(f, o, -wh * 0.95, y_hip), _p(f, o, wh * 0.95, y_hip),
		_p(f, o, wh * 0.88, y_hip - 4.4), _p(f, o, -wh * 0.88, y_hip - 4.4),
	], pants)
	# cintura / cuello
	u.draw_line(_p(f, o, -3.2 * bulk, y_hip - 4.2), _p(f, o, 3.2 * bulk, y_hip - 4.2), pants.darkened(0.2), 1.15, true)
	u.draw_circle(_p(f, o, 0.0, -23.2), 1.7, skin)
	match role:
		UnitStats.Role.MEDIC:
			var coat := _k(Color(0.94, 0.95, 0.93), hit)
			_poly(u, [
				_p(f, o, -ws * 0.55, y_sh + 1.2), _p(f, o, ws * 0.2, y_sh + 1.5),
				_p(f, o, ws * 0.15, y_hip - 1.0), _p(f, o, -wh * 0.7, y_hip - 1.2),
			], coat)
			_cross(u, _p(f, o, -1.2 * bulk, -16.5), 3.4, _k(Color(0.90, 0.18, 0.20), hit))
		UnitStats.Role.RIOT_POLICE:
			var vest := _k(Color(0.13, 0.13, 0.15), hit)
			_poly(u, [
				_p(f, o, -ws * 0.92, y_sh + 2.0), _p(f, o, ws * 0.92, y_sh + 2.0),
				_p(f, o, wh * 0.95, y_hip - 1.6), _p(f, o, -wh * 0.95, y_hip - 1.6),
			], vest)
			u.draw_line(_p(f, o, -ws * 0.7, -17.0), _p(f, o, ws * 0.7, -17.0), _k(u.stats.body_color, hit), 2.2, true)
			u.draw_line(_p(f, o, -2.4, y_sh + 2.4), _p(f, o, -2.4, y_hip - 2.0), vest.lightened(0.12), 1.2, true)
			u.draw_line(_p(f, o, 2.4, y_sh + 2.4), _p(f, o, 2.4, y_hip - 2.0), vest.lightened(0.12), 1.2, true)
			u.draw_circle(_p(f, o, -ws + 0.4, y_sh + 1.0), 2.6, vest.lightened(0.08))
			u.draw_circle(_p(f, o, ws - 0.4, y_sh + 1.0), 2.6, vest.darkened(0.08))
		_:
			# bolsillo / pañoleta cívica
			_poly(u, [
				_p(f, o, -2.8, -22.6), _p(f, o, 2.8, -22.6),
				_p(f, o, 1.8, -20.2), _p(f, o, -1.8, -20.2),
			], _k(Color(0.98, 0.82, 0.16), hit))
			if sid % 2 == 0:
				_poly(u, [
					_p(f, o, 1.0, -15.5), _p(f, o, 4.4 * bulk, -15.2),
					_p(f, o, 4.2 * bulk, -12.4), _p(f, o, 1.0, -12.8),
				], shirt.darkened(0.12))


static func _head(
	u: Unit, f: float, o: Vector2, head: Vector2, skin: Color, hair: Color,
	role: UnitStats.Role, back: bool, sid: int, hit: bool, bulk: float
) -> void:
	var c := _p(f, o, head.x, head.y)
	var r := 5.15 * (1.04 if role == UnitStats.Role.RIOT_POLICE else 1.0)
	u.draw_circle(c, r + 0.95, _INK)
	u.draw_circle(c, r, skin.darkened(0.16))
	u.draw_circle(c + Vector2(-1.15 * f, -1.35), r * 0.82, skin)
	u.draw_circle(c + Vector2(-1.7 * f, -2.05), r * 0.28, skin.lightened(0.22))
	if role == UnitStats.Role.RIOT_POLICE:
		_helmet(u, f, c, r, hit, back)
		return
	u.draw_circle(_p(f, o, head.x - 4.7, head.y + 0.2), 1.45, skin.darkened(0.08))
	u.draw_circle(_p(f, o, head.x + 4.7, head.y + 0.2), 1.45, skin.darkened(0.18))
	_hair(u, f, o, head, hair, back, sid, r)
	if not back:
		var eye_y := head.y - 0.35
		u.draw_circle(_p(f, o, -1.55, eye_y), 0.85, Color(0.12, 0.10, 0.09, 1.00))
		u.draw_circle(_p(f, o, 1.55, eye_y), 0.85, Color(0.12, 0.10, 0.09, 1.00))
		u.draw_circle(_p(f, o, -1.3, eye_y - 0.25), 0.28, Color(1, 1, 1, 0.85))
		u.draw_circle(_p(f, o, 1.8, eye_y - 0.25), 0.28, Color(1, 1, 1, 0.75))
	if role == UnitStats.Role.MEDIC:
		var cap := _k(Color(0.93, 0.95, 0.94), hit)
		_poly(u, [
			_p(f, o, -4.6, head.y - 2.2), _p(f, o, 4.6, head.y - 2.2),
			_p(f, o, 3.4, head.y - 5.4), _p(f, o, -3.4, head.y - 5.4),
		], cap)
		u.draw_circle(_p(f, o, 0.0, head.y - 4.6), 2.4, cap)
		_cross(u, _p(f, o, 0.0, head.y - 4.5), 1.8, _k(Color(0.88, 0.16, 0.18), hit))
	elif role == UnitStats.Role.STUDENT and sid % 4 == 0:
		var band := _k(Color(0.98, 0.82, 0.16), hit)
		u.draw_line(_p(f, o, -4.4, head.y - 1.6), _p(f, o, 4.4, head.y - 1.6), band, 1.7, true)


static func _hair(u: Unit, f: float, o: Vector2, head: Vector2, hair: Color, back: bool, sid: int, r: float) -> void:
	var c := _p(f, o, head.x, head.y - 2.4)
	var style := sid % 5
	u.draw_circle(c, r * 0.95, hair)
	u.draw_circle(_p(f, o, head.x - 2.6, head.y - 1.2), r * 0.62, hair)
	u.draw_circle(_p(f, o, head.x + 2.6, head.y - 1.2), r * 0.62, hair)
	match style:
		1:
			u.draw_circle(_p(f, o, head.x - 0.2, head.y + (4.8 if back else -5.6)), 2.1, hair)
			u.draw_line(_p(f, o, 0.0, head.y - 4.0), _p(f, o, -0.6, head.y + (6.5 if back else -8.2)), hair, 1.7, true)
		2:
			u.draw_circle(_p(f, o, 0.4, head.y - 6.4), 2.55, hair)
			u.draw_circle(_p(f, o, 0.4, head.y - 6.4), 1.1, hair.lightened(0.12))
		3:
			u.draw_circle(_p(f, o, -3.2, head.y - 3.4), 2.6, hair)
			u.draw_circle(_p(f, o, 3.2, head.y - 3.4), 2.6, hair)
			u.draw_circle(_p(f, o, 0.0, head.y - 5.6), 2.8, hair)
			u.draw_circle(_p(f, o, -2.0, head.y - 5.0), 2.2, hair)
		4:
			_poly(u, [
				_p(f, o, -4.8, head.y - 1.0), _p(f, o, 4.8, head.y - 1.0),
				_p(f, o, 5.4, head.y + (8.5 if back else 3.5)),
				_p(f, o, -5.4, head.y + (8.5 if back else 3.5)),
			], hair)
		_:
			u.draw_circle(_p(f, o, 0.0, head.y - 4.8), r * 0.7, hair.darkened(0.08))
	if back:
		u.draw_circle(_p(f, o, 0.0, head.y + 0.6), r * 0.92, hair)


static func _helmet(u: Unit, f: float, c: Vector2, r: float, hit: bool, back: bool) -> void:
	var helm := _k(Color(0.14, 0.15, 0.18), hit)
	var rim := _k(Color(0.72, 0.18, 0.16), hit)
	u.draw_circle(c + Vector2(0, -1.1), r * 1.18, _INK)
	u.draw_circle(c + Vector2(0, -1.2), r * 1.08, helm)
	u.draw_circle(c + Vector2(-1.2 * f, -2.4), r * 0.62, helm.lightened(0.16))
	u.draw_line(c + Vector2(-r * 1.05 * f, 0.6), c + Vector2(r * 1.05 * f, 0.6), rim, 1.6, true)
	if not back:
		_poly(u, [
			c + Vector2(-r * 0.85 * f, -0.2), c + Vector2(r * 0.9 * f, -0.1),
			c + Vector2(r * 0.82 * f, 2.6), c + Vector2(-r * 0.78 * f, 2.5),
		], _k(Color(0.08, 0.10, 0.14, 0.92), hit))
		u.draw_line(c + Vector2(-r * 0.5 * f, 0.7), c + Vector2(r * 0.55 * f, 0.8), Color(0.55, 0.72, 0.82, 0.45), 1.1, true)
	u.draw_circle(c + Vector2(0.0, -r * 0.15), 1.15, rim)
	u.draw_line(c + Vector2(-2.8 * f, r * 0.2), c + Vector2(-2.2 * f, r * 1.15), helm.darkened(0.1), 1.15, true)


static func _arm(u: Unit, f: float, o: Vector2, sh: Vector2, hand: Vector2, skin: Color, sleeve: Color, bulk: float) -> void:
	var elb := sh.lerp(hand, 0.46) + Vector2(0.0, 1.35)
	var w := 3.55 * bulk
	_seg(u, _p(f, o, sh.x, sh.y), _p(f, o, elb.x, elb.y), w, sleeve)
	_seg(u, _p(f, o, elb.x, elb.y), _p(f, o, hand.x, hand.y), w * 0.78, skin)
	u.draw_circle(_p(f, o, hand.x, hand.y), 1.55 * bulk, skin.darkened(0.06))


static func _leg(
	u: Unit, f: float, o: Vector2, hip: Vector2, foot: Vector2, skin: Color,
	pants: Color, shoes: Color, shorts: bool, bulk: float
) -> void:
	var knee := hip.lerp(foot, 0.52) + Vector2(0.0, 0.4)
	var w := 4.15 * bulk
	var cloth_end := knee if shorts else foot.lerp(hip, 0.12)
	_seg(u, _p(f, o, hip.x, hip.y), _p(f, o, foot.x, foot.y), w * 0.72, skin)
	_seg(u, _p(f, o, hip.x, hip.y), _p(f, o, cloth_end.x, cloth_end.y), w, pants)
	u.draw_line(
		_p(f, o, foot.x - 2.5 * bulk, foot.y + 0.55),
		_p(f, o, foot.x + 2.8 * bulk, foot.y + 0.55),
		shoes, 3.15 * bulk, true
	)
	u.draw_circle(_p(f, o, foot.x + 1.6 * bulk, foot.y + 0.35), 1.35, shoes.lightened(0.08))


static func _gear_back(u: Unit, f: float, o: Vector2, role: UnitStats.Role, hit: bool, sid: int, bulk: float) -> void:
	if role == UnitStats.Role.STUDENT or role == UnitStats.Role.JOURNALIST or role == UnitStats.Role.LEADER:
		_backpack(u, f, o, hit, sid, bulk)


static func _gear(
	u: Unit, f: float, o: Vector2, role: UnitStats.Role, back: bool, hit: bool, sid: int,
	l_sh: Vector2, l_hand: Vector2, r_hand: Vector2, l_hip: Vector2, bulk: float
) -> void:
	match role:
		UnitStats.Role.MEDIC:
			# brazalete + maletín
			var mid := l_sh.lerp(l_hand, 0.28)
			u.draw_line(_p(f, o, mid.x - 0.2, mid.y - 1.2), _p(f, o, mid.x + 0.2, mid.y + 1.4), _k(Color(0.96, 0.96, 0.96), hit), 3.4 * bulk, true)
			_cross(u, _p(f, o, mid.x, mid.y + 0.1), 1.7, _k(Color(0.88, 0.16, 0.18), hit))
			var bag := _k(Color(0.45, 0.12, 0.14), hit)
			_poly(u, [
				_p(f, o, l_hip.x - 5.4, -14.2), _p(f, o, l_hip.x - 0.4, -13.6),
				_p(f, o, l_hip.x - 0.2, -8.2), _p(f, o, l_hip.x - 5.6, -8.8),
			], bag)
			u.draw_line(_p(f, o, l_hip.x - 2.8, -14.0), _p(f, o, l_sh.x - 1.2, l_sh.y + 2.0), bag.darkened(0.1), 1.15, true)
			_cross(u, _p(f, o, l_hip.x - 2.8, -11.2), 1.6, _k(Color(0.95, 0.92, 0.90), hit))
		UnitStats.Role.RIOT_POLICE:
			_shield(u, f, o, r_hand, hit, bulk)
		_:
			if back:
				_backpack(u, f, o, hit, sid, bulk)
			# paño / cartelín pequeño en la mano lejana (sin armas)
			var cloth := _k(Color(0.98, 0.82, 0.16), hit)
			_poly(u, [
				_p(f, o, l_hand.x - 0.2, l_hand.y - 1.0),
				_p(f, o, l_hand.x + 5.6, l_hand.y - 6.4),
				_p(f, o, l_hand.x + 8.4, l_hand.y - 4.2),
				_p(f, o, l_hand.x + 1.4, l_hand.y + 0.6),
			], cloth)
			u.draw_line(_p(f, o, l_hand.x, l_hand.y), _p(f, o, l_hand.x + 6.4, l_hand.y - 6.8), _k(Color(0.35, 0.22, 0.12), hit), 1.15, true)


static func _backpack(u: Unit, f: float, o: Vector2, hit: bool, sid: int, bulk: float) -> void:
	var pack := _k(Color(0.78, 0.52, 0.22).lerp(Color(0.22, 0.40, 0.72), 0.12 * float(sid % 4)), hit)
	_poly(u, [
		_p(f, o, -4.6 * bulk, -21.4), _p(f, o, 4.4 * bulk, -21.0),
		_p(f, o, 4.0 * bulk, -11.6), _p(f, o, -4.8 * bulk, -12.2),
	], _INK)
	_poly(u, [
		_p(f, o, -4.0 * bulk, -20.6), _p(f, o, 3.8 * bulk, -20.2),
		_p(f, o, 3.4 * bulk, -12.2), _p(f, o, -4.2 * bulk, -12.8),
	], pack)
	u.draw_line(_p(f, o, -2.6, -20.8), _p(f, o, -5.2, -14.5), pack.darkened(0.25), 1.2, true)
	u.draw_line(_p(f, o, 2.4, -20.4), _p(f, o, 5.0, -14.2), pack.darkened(0.25), 1.2, true)
	_poly(u, [
		_p(f, o, -1.6, -16.8), _p(f, o, 1.6, -16.6),
		_p(f, o, 1.5, -14.4), _p(f, o, -1.5, -14.6),
	], pack.darkened(0.2))


static func _shield(u: Unit, f: float, o: Vector2, hand: Vector2, hit: bool, bulk: float) -> void:
	var x := 7.2 * bulk
	var rim := _k(u.stats.body_color, hit)
	var plate := _k(Color(0.14, 0.16, 0.20), hit)
	var pts_ink: Array[Vector2] = [
		_p(f, o, x - 0.4, -25.2), _p(f, o, x + 7.4, -22.6),
		_p(f, o, x + 7.8, -7.2), _p(f, o, x + 3.6, -4.6), _p(f, o, x - 0.8, -7.0),
	]
	_poly(u, pts_ink, rim)
	_poly(u, [
		_p(f, o, x + 0.5, -23.8), _p(f, o, x + 6.4, -21.6),
		_p(f, o, x + 6.7, -8.0), _p(f, o, x + 3.4, -6.0), _p(f, o, x + 0.2, -8.0),
	], plate)
	u.draw_line(_p(f, o, x + 1.2, -16.0), _p(f, o, x + 5.8, -14.8), rim, 1.3, true)
	u.draw_circle(_p(f, o, x + 3.4, -14.6), 1.3, rim.lightened(0.1))
	u.draw_line(_p(f, o, hand.x, hand.y), _p(f, o, x + 2.0, -12.0), plate.darkened(0.1), 1.4, true)


static func _cross(u: Unit, c: Vector2, s: float, col: Color) -> void:
	u.draw_rect(Rect2(c + Vector2(-s * 0.22, -s), Vector2(s * 0.44, s * 2.0)), col, true)
	u.draw_rect(Rect2(c + Vector2(-s, -s * 0.22), Vector2(s * 2.0, s * 0.44)), col, true)


static func _seg(u: Unit, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	u.draw_line(a, b, _INK, w + 1.5, true)
	u.draw_line(a, b, col, w, true)
	u.draw_circle(a, w * 0.46, col)
	u.draw_circle(b, w * 0.40, col)


static func _poly(u: Unit, pts: Array, col: Color) -> void:
	u.draw_colored_polygon(PackedVector2Array(pts), col)


static func _p(flip: float, origin: Vector2, x: float, y: float) -> Vector2:
	return origin + Vector2(x * flip, y)


static func _k(c: Color, hit: bool, d: float = 0.0) -> Color:
	var o := c.lightened(-d) if d < 0.0 else c.darkened(d)
	return o.lerp(Color(1.0, 1.0, 1.0, c.a), 0.82) if hit else o
