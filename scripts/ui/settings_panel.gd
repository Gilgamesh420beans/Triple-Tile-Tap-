class_name SettingsPanel
## Builds the Settings overlay: music and sound on/off with volume, plus vibration.
## Changes are saved immediately.


static func open(host: Control) -> Overlay:
	var o := Overlay.make("Settings")
	_toggle(o.box, "Music", Settings.music_on, func(v): _save_setting("music_on", v))
	_slider(o.box, Settings.music_vol, func(v): _save_setting("music_vol", v))
	_toggle(o.box, "Sound effects", Settings.sfx_on, func(v): _save_setting("sfx_on", v))
	_slider(o.box, Settings.sfx_vol, func(v): _save_setting("sfx_vol", v, true))
	_toggle(o.box, "Vibration", Settings.haptics_on, func(v): _save_setting("haptics_on", v))
	o.add_button("Shop: remove ads, 6th slot", func():
		o.close()
		Shop.open_store(host))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var rb := UI.button("Restore purchases", false, func(): Shop.restore(host))
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.add_theme_font_size_override("font_size", 24)
	var pb := UI.button("Privacy policy", false, func(): OS.shell_open(Shop.PRIVACY_URL))
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_font_size_override("font_size", 24)
	row.add_child(rb)
	row.add_child(pb)
	o.box.add_child(row)
	var dev_box := VBoxContainer.new()
	o.box.add_child(dev_box)
	if Settings.dev_visible:
		_dev_section(dev_box, host)
	o.add_button("Done", o.close, true)
	# TestFlight (dev) builds only: tap the title 7 times to show the developer section.
	var title: Label = o.box.get_child(0)
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	var taps := {"n": 0}
	title.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			taps["n"] += 1
			if taps["n"] == 7 and not Settings.dev_visible and Settings.dev_allowed():
				Settings.dev_visible = true
				Settings.save()
				_dev_section(dev_box, host))
	host.add_child(o)
	return o


static func _dev_section(box: VBoxContainer, host: Control) -> void:
	box.add_child(UI.label("Developer", 30, true, UI.ACCENT_DARK))
	var note := UI.label("Unlocks every level, unlimited boosters, no ads, and a \"Win this level\" button in the pause menu.", 22, false, UI.SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(480, 0)
	box.add_child(note)
	_toggle(box, "Dev mode", Settings.dev_mode, func(v):
		Settings.dev_mode = v
		Settings.ngp_unlocked = Settings.ngp_unlocked or v
		Settings.save())
	box.add_child(UI.button("Reset all progress", false, func():
		var c := Overlay.make("Reset all progress?", "Levels, New Game+ and God tiles go back to the start. Purchases are kept.")
		c.add_button("Yes, reset", func():
			Settings.reset_progress()
			c.close()
			host.show_menu(), true)
		c.add_button("Cancel", c.close)
		host.add_overlay(c)))


static func _toggle(parent: Control, text: String, value: bool, cb: Callable) -> void:
	var row := HBoxContainer.new()
	var l := UI.label(text, 32)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size = Vector2(150, 76)
	_paint(b)
	b.toggled.connect(func(v):
		_paint(b)
		cb.call(v))
	row.add_child(b)
	parent.add_child(row)


static func _paint(b: Button) -> void:
	b.text = "On" if b.button_pressed else "Off"
	var on := b.button_pressed
	var bg := UI.GRASS_DARK if on else Color("e6dfcf")
	var edge := Color("4f9a3c") if on else UI.PANEL_EDGE
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, UI.box(bg, edge, 38, 5))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE if on else UI.SOFT)


static func _slider(parent: Control, value: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_child(UI.label("Volume", 26, false, UI.SOFT))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 56)
	s.value_changed.connect(cb)
	row.add_child(s)
	parent.add_child(row)


static func _save_setting(key: String, value, ping := false) -> void:
	Settings.set(key, value)
	Settings.save()
	if ping:
		Sfx.play("tap")
