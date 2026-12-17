extends Control

const Style := preload("res://ui/civic_style.gd")
const CAMPAIGN: CampaignData = preload("res://campaigns/caracas/data/caracas_campaign.tres")

@onready var preview: DistrictMap = $Preview
@onready var content: VBoxContainer = $Sidebar/Content
var choices: Array[Button] = []
var start := Button.new()
var briefing: Label
var roster: Label


func _ready() -> void:
	var stripes := HBoxContainer.new()
	content.add_child(stripes)
	for color in [Style.GOLD, Color("519feb"), Style.CORAL]:
		var stripe := ColorRect.new()
		stripe.color = color
		stripe.custom_minimum_size = Vector2(36, 5)
		stripes.add_child(stripe)
	Style.label(content, "CIVIC FRONT", 49, Style.TEXT, true)
	Style.label(content, "C  A  R  A  C  A  S     /     VENEZUELA", 15, Style.GOLD, true)
	_spacer(16)
	Style.label(content, "Selecciona un distrito", 23, Style.TEXT, true)
	for i in CAMPAIGN.districts.size():
		var district: DistrictData = CAMPAIGN.districts[i]
		var choice := Button.new()
		choice.text = "  %02d     /     %s" % [i + 1, district.district_name]
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size.y = 55
		Style.button(choice)
		choice.add_theme_font_size_override("font_size", 18)
		choice.pressed.connect(_select.bind(i))
		content.add_child(choice)
		choices.append(choice)
	briefing = Style.label(content, "", 16, Style.MUTED)
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.custom_minimum_size.y = 80
	start.text = "Entrar al distrito     →"
	start.custom_minimum_size.y = 54
	Style.button(start, true)
	start.add_theme_font_size_override("font_size", 18)
	start.pressed.connect(_start)
	content.add_child(start)
	Style.label(content, "Captura la plaza y mantenla durante 60 s.", 15, Style.MUTED)
	roster = Style.label($Caption, "", 17, Style.TEXT, true)
	roster.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := Style.label($Caption, "Recluta en el campus. Cada baja en el trayecto reduce la moral.", 15, Style.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_fit_preview)
	_select(maxi(0, CAMPAIGN.districts.find(GameState.selected_district)))


func _spacer(height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	content.add_child(gap)


func _select(index: int) -> void:
	for i in choices.size():
		var border := Style.GOLD if i == index else Style.EDGE
		choices[i].add_theme_stylebox_override("normal", Style.surface(Style.PANEL, border))
		choices[i].add_theme_color_override("font_color", Style.GOLD if i == index else Style.TEXT)
	var data: DistrictData = CAMPAIGN.districts[index]
	preview.initialize(data)
	briefing.text = data.briefing
	roster.text = "%s    /    %d reclutas    /    %d fuerzas de choque" % [
		data.campus_name, data.student_reserve, data.riot_spawn_cells.size()]
	_fit_preview()


func _fit_preview() -> void:
	var space: float = size.x - $Sidebar.size.x
	var width := (preview.grid_size.x + preview.grid_size.y) * 32.0
	var factor := minf((space - 42) / width, (size.y - 260) / (width * 0.5))
	preview.scale = Vector2.ONE * factor
	var center := preview.ground_layer.map_to_local(preview.grid_size / 2)
	preview.position = Vector2(size.x - space * 0.5, size.y * 0.57) - center * factor


func _start() -> void:
	GameState.selected_district = preview.district_data
	get_tree().change_scene_to_file("res://scenes/main.tscn")
