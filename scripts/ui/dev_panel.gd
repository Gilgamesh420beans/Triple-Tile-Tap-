class_name DevPanel
## Developer panel: only in the Godot editor (Settings.dev_panel_allowed()).
## Opened from the main menu's "Dev panel" button or the pause menu.
## Sets progress, New Game+, purchases and powerups directly, and "Beginner
## view" shows the game exactly as a brand-new player sees it.


## to_menu: "Done" goes back to the main menu (so every screen shows the new
## state); from the pause menu it just closes.
static func open(main: Control, to_menu := true) -> void:
	if not Settings.dev_panel_allowed():
		return
	var o := Overlay.make("Dev panel")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 900)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	scroll.add_child(col)
	o.box.add_child(scroll)

	_heading(col, "See it as a beginner")
	_note(col, "A brand-new player: level 1, no New Game+, no purchases, ads on, one powerup per level. Nothing is saved while this is on; turn it off to get your own progress back.")
	SettingsPanel._toggle(col, "Beginner view", Settings.beginner_view, func(v):
		Settings.set_beginner_view(v)
		o.close()
		main.show_menu())

	_heading(col, "Cheats")
	SettingsPanel._toggle(col, "Dev mode", Settings.dev_mode, func(v):
		Settings.dev_mode = v
		Settings.save())
	_note(col, "Every level open, powerups without limits or ads, \"Win this level\" in the pause menu.")

	_heading(col, "Levels finished")
	_number(col, "Normal game", Settings.best_level, func(v):
		Settings.best_level = v
		if v >= LevelData.LEVEL_COUNT:
			Settings.ngp_unlocked = true
		Settings.save())
	var quick := HFlowContainer.new()
	quick.add_theme_constant_override("h_separation", 8)
	quick.add_theme_constant_override("v_separation", 8)
	for n in [0, 3, 19, 49, 99, 107, 108, 500, 999, 1000]:
		var lv: int = n
		var b := UI.button(str(n), false, func():
			Settings.best_level = lv
			if lv >= LevelData.LEVEL_COUNT:
				Settings.ngp_unlocked = true
			Settings.save()
			o.close()
			open(main, to_menu))
		b.custom_minimum_size = Vector2(96, 64)
		quick.add_child(b)
	col.add_child(quick)

	_heading(col, "New Game+")
	SettingsPanel._toggle(col, "Unlocked", Settings.ngp_unlocked, func(v):
		Settings.ngp_unlocked = v
		if not v:
			Settings.ngp_mode = false
		Settings.save())
	SettingsPanel._toggle(col, "Playing New Game+", Settings.ngp_mode, func(v):
		Settings.ngp_mode = v
		Settings.ngp_unlocked = Settings.ngp_unlocked or v
		Settings.save())
	SettingsPanel._toggle(col, "One fewer slot", Settings.ngp_minus_slot, func(v):
		Settings.ngp_minus_slot = v
		Settings.save())
	_number(col, "New Game+ levels finished", Settings.ngp_best, func(v):
		Settings.ngp_best = v
		Settings.save())

	_heading(col, "Purchases")
	SettingsPanel._toggle(col, "6th tray slot", Settings.slot6_owned, func(v):
		Settings.slot6_owned = v
		Settings.save()
		Shop.changed.emit())
	SettingsPanel._toggle(col, "Ad-free", Shop.ads_removed(), func(v):
		var now := Time.get_unix_time_from_system()
		Settings.adfree_ten_until = now + 10 * 365.25 * 86400 if v else 0.0
		Settings.adfree_year_until = 0.0
		Settings.save()
		Shop.changed.emit())
	_note(col, "Ad-free makes the powerup free (no ad). The 6th slot starts every level with 6 slots.")

	o.add_button("Done", func():
		o.close()
		if to_menu:
			main.show_menu(), true)
	main.add_overlay(o)


static func _heading(col: Control, text: String) -> void:
	col.add_child(UI.label(text, 30, true, UI.ACCENT_DARK))


static func _note(col: Control, text: String) -> void:
	var l := UI.label(text, 22, false, UI.SOFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	col.add_child(l)


static func _number(col: Control, text: String, value: int, cb: Callable) -> void:
	var row := HBoxContainer.new()
	var l := UI.label(text, 28)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var sp := SpinBox.new()
	sp.min_value = 0
	sp.max_value = LevelData.LEVEL_COUNT
	sp.value = value
	sp.custom_minimum_size = Vector2(170, 60)
	sp.value_changed.connect(func(v): cb.call(int(v)))
	row.add_child(sp)
	col.add_child(row)
