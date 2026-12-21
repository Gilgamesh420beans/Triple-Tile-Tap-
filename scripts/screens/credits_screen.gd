extends Control
## Credits: the dedication, then everyone whose work is in the game.

var main: Node


func _ready() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(col)
	var bar := HBoxContainer.new()
	var back := UI.button("‹", false, func(): main.show_menu())
	back.custom_minimum_size = Vector2(88, 88)
	bar.add_child(back)
	bar.add_child(UI.label("Credits", 48, true))
	col.add_child(bar)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var card := PanelContainer.new()
	var st := UI.box(UI.PANEL, UI.PANEL_EDGE, 32, 8)
	st.content_margin_left = 36
	st.content_margin_right = 36
	st.content_margin_top = 36
	st.content_margin_bottom = 36
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)

	var hc := CenterContainer.new()
	hc.add_child(HeartIcon.make(96, Color("e8445a")))
	body.add_child(hc)
	_para(body, CreditsData.DEDICATION_TITLE, 36, true, UI.INK)
	_para(body, CreditsData.DEDICATION, 28, false, UI.SOFT)
	_gap(body)

	_para(body, CreditsData.GAME_TITLE, 40, true, UI.INK)
	if CreditsData.MADE_BY != "":
		_para(body, "Made by %s" % CreditsData.MADE_BY, 28, false, UI.SOFT)
	_gap(body)

	_section(body, "Animal illustrations", CreditsData.ART_CREDITS)
	_section(body, "Font", ["Fredoka by The Fredoka Project Authors, licensed under the SIL Open Font License 1.1."])
	_section(body, "Game engine", ["Made with Godot Engine (godotengine.org), licensed under the MIT License.", "© 2014-present Godot Engine contributors. © 2007-2014 Juan Linietsky, Ariel Manzur."])
	_section(body, "Sounds and music", ["Created in code for this game."])
	_gap(body)
	_section(body, "Advertising", ["Ads by Google AdMob. Purchases through the Apple App Store."])
	_gap(body)
	body.add_child(UI.button("Privacy policy", false, func(): OS.shell_open(Shop.PRIVACY_URL)))
	body.add_child(UI.button("Open-source licences", false, _licences))


func _para(parent: Control, text: String, size: int, bold: bool, color: Color) -> void:
	var l := UI.label(text, size, bold, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	parent.add_child(l)


func _section(parent: Control, title: String, lines: Array) -> void:
	_para(parent, title, 28, true, UI.INK)
	for line in lines:
		_para(parent, line, 24, false, UI.SOFT)


func _gap(parent: Control) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, 18)
	parent.add_child(g)


func _licences() -> void:
	var o := Overlay.make("Licences")
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 760)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var l := UI.label("GODOT ENGINE\n\n" + Engine.get_license_text() + "\n\nFREDOKA FONT\n\n" + Licenses.FREDOKA_OFL, 18, false, UI.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	sc.add_child(l)
	o.box.add_child(sc)
	o.add_button("Close", o.close, true)
	main.add_overlay(o)
