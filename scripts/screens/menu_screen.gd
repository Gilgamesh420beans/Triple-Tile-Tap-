extends Control
## Main menu.

var main: Node


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(540, 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	center.add_child(col)

	var hero := Control.new()
	hero.custom_minimum_size = Vector2(540, 330)
	col.add_child(hero)
	# [x, y, animal] a small pyramid of tiles; later entries sit on top
	var stack := [[30, 170, 0], [190, 170, 1], [350, 170, 2], [110, 80, 3], [270, 80, 4], [190, -10, 5]]
	for s in stack:
		var t := TileView.make(-1, s[2])
		t.position = Vector2(s[0], s[1])
		t.size = Vector2(150, 158)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(t)

	var title := UI.label(CreditsData.GAME_TITLE, 80, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var tag := UI.label("Tap the free tiles. Make threes.", 30, false, UI.SOFT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)

	var next := Settings.next_level()
	var label := ("New Game+  ·  Level %d" if Settings.ngp_mode else "Play  ·  Level %d") % next
	col.add_child(UI.button(label, true, func(): main.start_level(next)))
	col.add_child(UI.button("Levels", false, func(): main.show_levels()))
	if Settings.ngp_unlocked or Settings.dev_mode:
		col.add_child(UI.button("New Game+  ·  Certificate", false, func(): Popups.new_game_plus(main)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var s1 := UI.button("Settings", false, func(): main.open_settings())
	s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s2 := UI.button("Credits", false, func(): main.show_credits())
	s2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s1)
	row.add_child(s2)
	col.add_child(row)
	if Settings.dev_panel_allowed():
		# Godot editor only
		var d := UI.button("Dev panel" + ("  ·  beginner view on" if Settings.beginner_view else ""), false, func(): DevPanel.open(main))
		col.add_child(d)
