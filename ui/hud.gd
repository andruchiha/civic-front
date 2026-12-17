class_name TacticalHUD
extends CanvasLayer
## HUD táctico del Vertical Slice: captura, sostén 60s, moral, pausa RTwP, alertas y fin de partida.

signal restart_requested
signal menu_requested
signal recruit_requested
signal test_barricade_requested
signal test_blackout_requested

const Style := preload("res://ui/civic_style.gd")
const Campus := preload("res://systems/recruitment/campus.gd")

@onready var campus_pin: Button = %CampusPin
@onready var recruit_button: Button = %RecruitButton
@onready var campus_status: Label = %CampusStatus
@onready var campus_title: Label = %CampusTitle
@onready var district_label: Label = %DistrictLabel
@onready var capture_bar: ProgressBar = %CaptureBar
@onready var capture_value_label: Label = %CaptureValueLabel
@onready var hold_label: Label = %HoldLabel
@onready var morale_bar: ProgressBar = %MoraleBar
@onready var morale_value_label: Label = %MoraleValueLabel
@onready var pause_banner: PanelContainer = %PauseBanner
@onready var alert_panel: PanelContainer = %AlertPanel
@onready var alert_title_label: Label = %AlertTitleLabel
@onready var alert_body_label: Label = %AlertBodyLabel
@onready var selection_label: Label = %SelectionLabel
@onready var end_overlay: PanelContainer = %EndOverlay
@onready var end_title_label: Label = %EndTitleLabel
@onready var end_reason_label: Label = %EndReasonLabel
@onready var pause_button: Button = %PauseButton
@onready var test_barricade_button: Button = %TestBarricadeButton
@onready var test_blackout_button: Button = %TestBlackoutButton
@onready var restart_button: Button = %RestartButton
@onready var play_again_button: Button = %PlayAgainButton

var _alert_timer: float = 0.0
var _campus_position: Vector2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10

	pause_banner.visible = false
	alert_panel.visible = false
	end_overlay.visible = false
	_apply_style()

	for button in [%DistrictsButton, %BackButton]:
		button.pressed.connect(func() -> void: menu_requested.emit())
	for button in [campus_pin, recruit_button]:
		button.pressed.connect(func() -> void: recruit_requested.emit())
	pause_button.pressed.connect(func() -> void: GameState.toggle_tactical_pause())
	test_barricade_button.pressed.connect(func() -> void: test_barricade_requested.emit())
	test_blackout_button.pressed.connect(func() -> void: test_blackout_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	play_again_button.pressed.connect(func() -> void: restart_requested.emit())

	EventBus.tactical_pause_changed.connect(_on_tactical_pause_changed)
	EventBus.capture_progress_changed.connect(_on_capture_progress_changed)
	EventBus.hold_timer_changed.connect(_on_hold_timer_changed)
	EventBus.morale_changed.connect(_on_morale_changed)
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.hud_alert.connect(_on_hud_alert)
	EventBus.match_ended.connect(_on_match_ended)


func _apply_style() -> void:
	for child in $RootControl.get_children():
		if child is PanelContainer:
			child.add_theme_stylebox_override("panel", Style.surface(Style.PANEL, Style.EDGE, 8))
	for button in $RootControl.find_children("*", "Button"):
		Style.button(button, button in [play_again_button, campus_pin, recruit_button])
	for label in $RootControl.find_children("*", "Label"):
		label.add_theme_color_override("font_color", Style.TEXT)
	for bar in [capture_bar, morale_bar]:
		bar.add_theme_stylebox_override("background", Style.surface(Style.INK, Style.INK, 0))
		var color := Style.GOLD if bar == capture_bar else Style.JADE
		bar.add_theme_stylebox_override("fill", Style.surface(color, color, 0))
	district_label.modulate = Style.GOLD
	campus_title.modulate = Style.GOLD
	selection_label.modulate = Style.JADE
	hold_label.modulate = Style.MUTED
	end_title_label.add_theme_font_size_override("font_size", 26)


func setup_district(data: DistrictData, campus_position: Vector2) -> void:
	district_label.text = data.district_name
	campus_title.text = data.campus_name
	_campus_position = campus_position
	campus_pin.tooltip_text = "%s · Reclutar estudiantes" % data.campus_name
	recruit_button.tooltip_text = "Van solos a la plaza. Un médico puede curarlos por el camino."


func update_campus(reserve: int, travelling: int, seconds: int, queued: bool) -> void:
	campus_status.text = "En reserva: %d     /     En camino: %d" % [reserve, travelling]
	recruit_button.disabled = queued or reserve == 0 or seconds > 0 or GameState.is_match_over()
	campus_pin.disabled = recruit_button.disabled
	campus_pin.visible = reserve > 0 and not GameState.is_match_over()
	campus_pin.text = "+  Campus" if not campus_pin.disabled else "Campus"
	if queued:
		recruit_button.text = "Salida al reanudar"
	elif reserve == 0:
		recruit_button.text = "Sin reservas"
	elif seconds > 0:
		recruit_button.text = "Próximo grupo en %d s" % seconds
	else:
		recruit_button.text = "Reclutar %d estudiantes" % mini(reserve, Campus.GROUP_SIZE)


func _process(delta: float) -> void:
	var canvas := get_viewport().get_canvas_transform()
	var pin_center := canvas * (_campus_position - Vector2(0, 98)) - Vector2(0, 14)
	campus_pin.position = (pin_center - campus_pin.size * 0.5).round()
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			alert_panel.visible = false


func _on_tactical_pause_changed(is_paused: bool) -> void:
	pause_banner.visible = is_paused and not GameState.is_match_over()
	pause_button.text = "Reanudar" if is_paused else "Pausa  [Espacio]"
	for button in [test_barricade_button, test_blackout_button, restart_button]:
		button.visible = pause_banner.visible


func _on_capture_progress_changed(progress: float, is_holding: bool) -> void:
	capture_bar.value = progress
	capture_value_label.text = "Plaza tomada   /   100 %" if is_holding else "Captura   /   %d %%" % floori(progress)


func _on_hold_timer_changed(remaining: float, total: float) -> void:
	hold_label.text = "Mantener   /   %.1f de %d s" % [remaining, int(total)]


func _on_morale_changed(current: float, max_val: float) -> void:
	morale_bar.max_value = max_val
	morale_bar.value = current
	morale_value_label.text = "Moral popular   /   %d %%" % roundi(current / maxf(max_val, 1.0) * 100.0)


func _on_selection_changed(units: Array) -> void:
	if units.is_empty():
		selection_label.text = "Selecciona estudiantes o médicos"
		return
	var students := 0
	var medics := 0
	for u in units:
		if u is Unit and not u.is_dead:
			if u.get_role() == UnitStats.Role.MEDIC:
				medics += 1
			else:
				students += 1
	selection_label.text = "Selección: %d     /     Estudiantes: %d     /     Médicos: %d" % [units.size(), students, medics]


func _on_hud_alert(title: String, message: String, severity: String) -> void:
	alert_title_label.text = title
	alert_body_label.text = message
	match severity:
		"danger":
			alert_title_label.modulate = Style.CORAL
		"warning":
			alert_title_label.modulate = Style.GOLD
		"success":
			alert_title_label.modulate = Style.JADE
		_:
			alert_title_label.modulate = Style.GOLD
	alert_panel.visible = true
	_alert_timer = 5.5


func _on_match_ended(victory: bool, reason: String) -> void:
	pause_banner.visible = false
	campus_pin.hide()
	recruit_button.disabled = true
	pause_button.disabled = true
	end_overlay.visible = true
	end_title_label.text = "VICTORIA CÍVICA" if victory else "DERROTA"
	end_title_label.modulate = Color(0.35, 0.95, 0.55, 1.0) if victory else Color(0.98, 0.35, 0.35, 1.0)
	end_reason_label.text = reason
