extends RefCounted
## Paleta y superficies comunes al menú y al HUD.

const INK := Color("10202c")
const PANEL := Color("142a38f7")
const EDGE := Color("38515e")
const TEXT := Color("fff6e5")
const MUTED := Color("b4c9cc")
const GOLD := Color("ffca64")
const JADE := Color("65e4bf")
const CORAL := Color("ff8877")


static func surface(fill: Color, border: Color, pad: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad * 0.65
	box.content_margin_bottom = pad * 0.65
	return box


static func button(control: Button, primary := false) -> void:
	control.focus_mode = Control.FOCUS_NONE
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.add_theme_font_size_override("font_size", 15)
	control.add_theme_stylebox_override("normal", surface(GOLD if primary else PANEL, GOLD if primary else EDGE))
	control.add_theme_stylebox_override("hover", surface(Color("ffdc94") if primary else Color("284759"), GOLD))
	control.add_theme_stylebox_override("pressed", surface(Color("efb444") if primary else INK, GOLD))
	control.add_theme_stylebox_override("disabled", surface(INK, EDGE))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		control.add_theme_color_override(state, INK if primary else TEXT)
	control.add_theme_color_override("font_disabled_color", MUTED)


static func label(parent: Node, caption: String, font_size: int, color: Color, bold := false) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	if bold:
		var font := FontVariation.new()
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = 0.7
		item.add_theme_font_override("font", font)
	parent.add_child(item)
	return item
