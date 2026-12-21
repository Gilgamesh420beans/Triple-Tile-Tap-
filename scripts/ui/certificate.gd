class_name Certificate
## The "Master of Triple Tile Tap" certificate. It's drawn off-screen in a
## SubViewport, shown as a live preview, and saved as a PNG.
##
## On iPhone the PNG goes into the app's Documents folder. With the iOS export
## option "User Data > Accessible From Files App" turned on, it appears in the
## Files app (On My iPhone > Triple Tile Tap), where it can be shared, printed
## or saved to Photos.

const W := 1600
const H := 1130
const FILE := "Triple_Tile_Tap_Certificate.png"
const GREEN := Color("2f6b3a")
const GOLD := Color("d9a21b")
const CREAM := Color("fffaf0")


static func build(player: String) -> SubViewport:
	var sv := SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var root := Control.new()
	root.size = Vector2(W, H)
	root.theme = UI.make_theme()
	sv.add_child(root)

	var bg := ColorRect.new()
	bg.color = CREAM
	bg.size = Vector2(W, H)
	root.add_child(bg)
	root.add_child(_frame(36, GREEN, 18, 40))
	root.add_child(_frame(76, GOLD, 5, 24))

	var center := CenterContainer.new()
	center.size = Vector2(W, H)
	root.add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)

	col.add_child(_line("Certificate of Mastery", 92, true, GREEN))
	col.add_child(_line("This certifies that", 40, false, UI.SOFT))
	var name_label := _line(_name_or_default(player), 108, true, UI.ACCENT_DARK)
	name_label.name = "PlayerName"
	col.add_child(name_label)
	var rule := ColorRect.new()
	rule.color = GOLD
	rule.custom_minimum_size = Vector2(900, 5)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(rule)
	col.add_child(_line("is a Master of %s" % CreditsData.GAME_TITLE, 64, true, UI.INK))
	col.add_child(_line("for completing all %d levels" % LevelData.LEVEL_COUNT, 40, false, UI.SOFT))

	var tiles := HBoxContainer.new()
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.add_theme_constant_override("separation", 18)
	for a in [0, 3, 4, 5, 6, 10, 2]:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(96, 104)
		var t := TileView.make(-1, a)
		t.size = Vector2(96, 104)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(t)
		tiles.add_child(holder)
	col.add_child(tiles)

	var d := Time.get_date_dict_from_system()
	var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	col.add_child(_line("Awarded on %d %s %d" % [d["day"], months[d["month"] - 1], d["year"]], 34, false, UI.SOFT))

	# gold seal in the corner
	var seal := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = GOLD
	st.set_corner_radius_all(110)
	st.border_color = Color("b8860b")
	st.set_border_width_all(8)
	seal.add_theme_stylebox_override("panel", st)
	seal.size = Vector2(220, 220)
	seal.position = Vector2(W - 330, H - 330)
	root.add_child(seal)
	var sl := _line("1000", 64, true, Color.WHITE)
	sl.size = Vector2(220, 220)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_child(sl)
	var heart := HeartIcon.make(120, Color("ff8fa3"))
	heart.position = Vector2(110, H - 230)
	heart.size = Vector2(120, 120)
	root.add_child(heart)
	return sv


static func set_player(sv: SubViewport, player: String) -> void:
	var l := sv.find_child("PlayerName", true, false) as Label
	if l:
		l.text = _name_or_default(player)


static func _name_or_default(player: String) -> String:
	return player.strip_edges() if player.strip_edges() != "" else "Tile Tapper"


static func _line(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := UI.label(text, size, bold, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _frame(inset: float, color: Color, width: int, radius: int) -> Panel:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.draw_center = false
	st.border_color = color
	st.set_border_width_all(width)
	st.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", st)
	p.position = Vector2(inset, inset)
	p.size = Vector2(W - inset * 2, H - inset * 2)
	return p


## Saves the current picture. Returns the full path, or "" if it couldn't render.
static func save_png(sv: SubViewport) -> String:
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	if img == null or img.is_empty():
		return ""
	var path := OS.get_user_data_dir().path_join(FILE)
	if img.save_png(path) != OK:
		return ""
	return path


## The certificate pop-up: name box, live preview and Save button.
static func open(main: Node) -> Overlay:
	var o := Overlay.make("Your certificate")
	var sv := build(Settings.player_name)
	o.add_child(sv)
	var name_box := LineEdit.new()
	name_box.placeholder_text = "Type your name"
	name_box.text = Settings.player_name
	name_box.max_length = 28
	name_box.custom_minimum_size = Vector2(0, 76)
	name_box.add_theme_font_size_override("font_size", 32)
	name_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nb := UI.box(Color.WHITE, UI.PANEL_EDGE, 16, 4)
	name_box.add_theme_stylebox_override("normal", nb)
	name_box.add_theme_stylebox_override("focus", UI.box(Color.WHITE, UI.ACCENT, 16, 4))
	name_box.add_theme_color_override("font_color", UI.INK)
	name_box.add_theme_color_override("font_placeholder_color", Color(UI.SOFT, 0.6))
	name_box.add_theme_color_override("caret_color", UI.ACCENT)
	o.box.add_child(name_box)
	var preview := TextureRect.new()
	preview.texture = sv.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(560, 396)
	o.box.add_child(preview)
	var status := UI.label("", 24, false, UI.SOFT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.text_changed.connect(func(t):
		set_player(sv, t)
		Settings.player_name = t.strip_edges()
		Settings.save())
	o.add_button("Save certificate", func():
		var path: String = await save_png(sv)
		if path == "":
			status.text = "Sorry, the certificate couldn't be saved on this device."
		elif OS.has_feature("ios"):
			status.text = "Saved! Open the Files app, then On My iPhone > %s, to share, print or save it to Photos." % CreditsData.GAME_TITLE
		else:
			status.text = "Saved to:\n%s" % path
			OS.shell_show_in_file_manager(path), true)
	o.box.add_child(status)
	o.add_button("Close", o.close)
	main.add_overlay(o)
	return o
