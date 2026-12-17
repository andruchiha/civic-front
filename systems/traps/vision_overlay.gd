class_name VisionOverlay
extends CanvasLayer
## Overlay de Apagón / Censura: reduce el radio de visión alrededor de civiles y oculta enemigos fuera de vista.

const MAX_LIGHTS := 16

const BLACKOUT_SHADER_CODE := """
shader_type canvas_item;

uniform int light_count = 0;
uniform vec2 light_positions[16];
uniform float light_radii[16];
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform float darkness = 0.84;

void fragment() {
	vec2 frag_px = UV * viewport_size;
	float visibility = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= light_count) {
			break;
		}
		float d = distance(frag_px, light_positions[i]);
		float r = max(light_radii[i], 1.0);
		float glow = 1.0 - smoothstep(r * 0.55, r, d);
		visibility = max(visibility, glow);
	}
	float alpha = darkness * (1.0 - visibility);
	COLOR = vec4(0.03, 0.04, 0.08, alpha);
}
"""

var units_container: Node2D
var _rect: ColorRect
var _material: ShaderMaterial
var _active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5

	_rect = ColorRect.new()
	_rect.name = "BlackoutRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false

	var shader := Shader.new()
	shader.code = BLACKOUT_SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	_rect.material = _material
	add_child(_rect)

	EventBus.blackout_state_changed.connect(_on_blackout_state_changed)


func setup(container_ref: Node2D) -> void:
	units_container = container_ref


func _on_blackout_state_changed(active: bool, _vision_multiplier: float) -> void:
	_active = active
	_rect.visible = active
	if not active and units_container != null:
		# Restaura visibilidad de todas las unidades enemigas al terminar el apagón.
		for child in units_container.get_children():
			if child is Unit:
				(child as Unit).visible = true


func _process(_delta: float) -> void:
	if not _active or units_container == null:
		return

	var viewport := get_viewport()
	if viewport == null:
		return
	var canvas_xform := viewport.get_canvas_transform()
	var scale_x := canvas_xform.get_scale().x
	var vp_size := viewport.get_visible_rect().size

	var civic_units: Array[Unit] = []
	var positions := PackedVector2Array()
	var radii := PackedFloat32Array()
	positions.resize(MAX_LIGHTS)
	radii.resize(MAX_LIGHTS)

	var count := 0
	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var u := child as Unit
		if u.is_dead:
			continue
		if u.get_faction() == UnitStats.Faction.CIVIC:
			civic_units.append(u)
			if count < MAX_LIGHTS:
				positions[count] = canvas_xform * u.global_position
				radii[count] = u.get_effective_vision_radius() * scale_x
				count += 1

	_material.set_shader_parameter("light_count", count)
	_material.set_shader_parameter("light_positions", positions)
	_material.set_shader_parameter("light_radii", radii)
	_material.set_shader_parameter("viewport_size", vp_size)

	# Efecto táctico real: enemigos fuera del radio de visión civil se ocultan durante el apagón.
	for child in units_container.get_children():
		if not (child is Unit):
			continue
		var enemy := child as Unit
		if enemy.is_dead or enemy.get_faction() != UnitStats.Faction.REGIME:
			continue
		var spotted := false
		for civic in civic_units:
			if civic.global_position.distance_to(enemy.global_position) <= civic.get_effective_vision_radius():
				spotted = true
				break
		enemy.visible = spotted
