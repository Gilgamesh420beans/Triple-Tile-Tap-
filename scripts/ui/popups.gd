class_name Popups
## The special pop-ups: letter reveals (100–108), the two thank-you messages,
## and the New Game+ panel.

const GOLD := Color("f2b705")
const GOLD_DARK := Color("b8860b")


## T H A N K Y O U ♥ with the first `revealed` glyphs lit up.
static func banner(revealed: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	for i in Shapes.MESSAGE.size():
		if i == 5:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(10, 0)
			row.add_child(gap)
		var on := i < revealed
		var cell := PanelContainer.new()
		var st := UI.box(GOLD if on else Color("ece5d4"), GOLD_DARK if on else UI.PANEL_EDGE, 10, 4)
		st.content_margin_left = 0
		st.content_margin_right = 0
		st.content_margin_top = 0
		st.content_margin_bottom = 0
		cell.add_theme_stylebox_override("panel", st)
		cell.custom_minimum_size = Vector2(50, 58)
		var ch: String = Shapes.MESSAGE[i]
		if ch == "♥":
			var c := CenterContainer.new()
			c.add_child(HeartIcon.make(32, Color("e8445a") if on else Color("cfc6b2")))
			cell.add_child(c)
		else:
			var l := UI.label(ch, 34, true, Color.WHITE if on else Color("b9b09c"))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cell.add_child(l)
		row.add_child(cell)
	return row


static func _big_glyph(ch: String) -> Control:
	var c := CenterContainer.new()
	if ch == "♥":
		c.add_child(HeartIcon.make(170, Color("e8445a")))
	else:
		c.add_child(UI.label(ch, 170, true, GOLD_DARK))
	return c


static func letter_won(main: Node, level: int) -> void:
	var li := Shapes.letter_index(level)
	var ch: String = Shapes.MESSAGE[li]
	var last := li == Shapes.MESSAGE.size() - 1
	var o: Overlay
	if last:
		o = Overlay.make(CreditsData.THANKS_108_TITLE)
		o.box.add_child(_big_glyph(ch))
		o.box.add_child(banner(li + 1))
		var m := UI.label(CreditsData.THANKS_108, 30, false, UI.INK)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o.box.add_child(m)
		o.add_button("Keep playing", func(): main.start_level(level + 1), true)
		o.add_button("Main menu", func(): main.show_menu())
		Sfx.play("win")
	else:
		o = Overlay.make("You found a letter!" if ch != "♥" else "You found a heart!")
		o.box.add_child(_big_glyph(ch))
		o.box.add_child(banner(li + 1))
		var m := UI.label("%d more to go." % (Shapes.MESSAGE.size() - li - 1), 28, false, UI.SOFT)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		o.box.add_child(m)
		o.add_button("Next level", func(): main.start_level(level + 1), true)
		o.add_button("Levels", func(): main.show_levels())
	main.add_overlay(o)


static func thanks_1000(main: Node) -> void:
	var o := Overlay.make(CreditsData.THANKS_1000_TITLE)
	o.box.add_child(_big_glyph("♥"))
	var m := UI.label(CreditsData.THANKS_1000, 30, false, UI.INK)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o.box.add_child(m)
	var m2 := UI.label("You're a Master of %s. Your certificate is ready, and New Game+ is unlocked." % CreditsData.GAME_TITLE, 26, false, UI.SOFT)
	m2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o.box.add_child(m2)
	o.add_button("Get my certificate", func(): Certificate.open(main), true)
	o.add_button("New Game+", func(): new_game_plus(main))
	o.add_button("Main menu", func(): main.show_menu())
	main.add_overlay(o)


static func new_game_plus(main: Node) -> void:
	var o := Overlay.make("New Game+", "Play all %d levels again. Undo has no limit in New Game+." % LevelData.LEVEL_COUNT)
	var row := HBoxContainer.new()
	var l := UI.label("One fewer slot (6)", 30)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = Settings.ngp_minus_slot
	b.custom_minimum_size = Vector2(150, 76)
	SettingsPanel._paint(b)
	b.toggled.connect(func(v):
		SettingsPanel._paint(b)
		Settings.ngp_minus_slot = v
		Settings.save())
	row.add_child(b)
	o.box.add_child(row)
	var start := Settings.ngp_best + 1 if Settings.ngp_best < LevelData.LEVEL_COUNT else 1
	o.add_button("Play New Game+ · Level %d" % start, func():
		Settings.start_new_game_plus()
		main.start_level(Settings.next_level()), true)
	if Settings.ngp_mode:
		o.add_button("Back to the normal game", func():
			Settings.ngp_mode = false
			Settings.save()
			main.show_menu())
	o.add_button("My certificate", func(): Certificate.open(main))
	o.add_button("Close", o.close)
	main.add_overlay(o)
