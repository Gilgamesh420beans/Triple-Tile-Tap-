class_name UI
## Colours, fonts and small widget builders shared by every screen.

const SKY := Color("cdeefa")
const GRASS := Color("8fd16a")
const GRASS_DARK := Color("72bf57")
const INK := Color("20321e")
const SOFT := Color("4d6448")
const PANEL := Color("fffdf6")
const PANEL_EDGE := Color("d8ceb6")
const TILE := Color("fff6e2")
const TILE_EDGE := Color("c99a5e")
const WOOD := Color("b9834c")
const WOOD_DARK := Color("9a6a3a")
const ACCENT := Color("ff7a59")
const ACCENT_DARK := Color("e85d3c")

static var font_bold: Font = preload("res://fonts/Fredoka-SemiBold.woff2")


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = preload("res://fonts/Fredoka-Regular.woff2")
	th.default_font_size = 28
	th.set_color("font_color", "Label", INK)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		th.set_color(state, "Button", INK)
		th.set_color(state, "CheckButton", INK)
	_style_button(th, "Button", PANEL, PANEL_EDGE)
	th.set_font("font", "Button", font_bold)
	th.set_font_size("font_size", "Button", 30)
	var empty := StyleBoxEmpty.new()
	th.set_stylebox("focus", "Button", empty)
	th.set_stylebox("panel", "ScrollContainer", empty)
	th.set_constant("separation", "VBoxContainer", 18)
	th.set_constant("separation", "HBoxContainer", 14)
	return th


static func _style_button(th: Theme, type: String, bg: Color, edge: Color) -> void:
	th.set_stylebox("normal", type, box(bg, edge, 18, 6))
	th.set_stylebox("hover", type, box(bg.lightened(0.04), edge, 18, 6))
	th.set_stylebox("pressed", type, box(bg.darkened(0.04), edge, 18, 2, 4))
	th.set_stylebox("disabled", type, box(Color(bg, 0.45), Color(edge, 0.0), 18, 0))


## A rounded box with a darker "lip" along the bottom edge.
static func box(bg: Color, edge: Color, radius: int, lip: int, push: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.border_width_bottom = lip
	s.set_corner_radius_all(radius)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 12 + push
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s


static func button(text: String, primary := false, cb: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 88)
	if primary:
		b.add_theme_stylebox_override("normal", box(ACCENT, ACCENT_DARK, 18, 6))
		b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.05), ACCENT_DARK, 18, 6))
		b.add_theme_stylebox_override("pressed", box(ACCENT_DARK, ACCENT_DARK, 18, 2, 4))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, Color.WHITE)
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.play("tap")
			cb.call())
	return b


static func label(text: String, size := 28, bold := false, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font_bold)
	return l
