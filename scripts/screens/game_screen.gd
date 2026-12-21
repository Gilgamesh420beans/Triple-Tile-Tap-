extends Control
## Gameplay: the layered board, the tray, boosters, and win/lose.
##
## Rules
## - Only uncovered tiles can be tapped.
## - A tapped tile moves into the tray straight away, uncovering what was under it.
## - Three of the same animal in the tray clear.
## - If the tray is still full after matches clear, the level is lost.
## - Normal game: one free Rewind per attempt; after that, watch an ad for another.
## - God tile: pick any animal still on the board, confirm twice, and its most
##   buried tile jumps into the tray. Stock is saved; watch an ad for more.
## - +1 Slot once per attempt.
## - New Game+: Undo has no limit; optionally one fewer tray slot.
## - Dev mode: unlimited boosters, no ads, "Win this level" in the pause menu.
## - Levels 100–108: a gold letter is buried under a block and appears as you dig.

const LIFT := 0.14          # how far each layer is drawn up-left, in grid units
const FLY_TIME := 0.22
const POP_TIME := 0.24
const MAX_UNDO := 60        # undo snapshots kept (oldest dropped), so memory can't grow without limit

var main: Node
var level := 1

var _ngp := false
var _base_cap := 7
var _tiles: Array = []      # [{id, pos: Vector3i, type, gold}]
var _cov: Dictionary        # {above: [[ids]], below: [[ids]]}
var _rem := {}              # ids still on the board
var _block := PackedInt32Array()  # how many remaining tiles sit on each tile
var _nodes := {}            # id -> TileView on the board
var _inlay: Array = []      # [[Panel, Vector3i]] gold marks under the hidden letter
var _hand: Array = []
var _cap := 7
var _undo: Array = []
var _used_rewind := false
var _used_slot := false
var _busy := false
var _bounds := {}
var _tray_w := -1.0
var _lv := {}

var _board: Control
var _tray: HBoxContainer
var _tray_panel: PanelContainer
var _fx: Control
var _level_label: Label
var _left_label: Label
var _toast: Label
var _rewind_btn: Button
var _slot_btn: Button
var _god_btn: Button


func _ready() -> void:
	_build_ui()
	_start()


func _exit_tree() -> void:
	_release()


## Frees everything a level holds: board tiles, tray, undo history and the
## level data. Called when the screen closes (new level, menu, retry) and as
## soon as a level is won. Safe to call more than once.
func _release() -> void:
	_busy = true            # nothing may start once we're cleaning up
	for n in _nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	for pair in _inlay:
		if is_instance_valid(pair[0]):
			pair[0].queue_free()
	_inlay.clear()
	if _fx:
		for c in _fx.get_children():
			c.queue_free()
	_undo.clear()
	_hand.clear()
	_rem.clear()
	_cov = {}
	_block = PackedInt32Array()
	_tiles = []
	_lv = {}


## Called by the app when iOS warns about low memory: keep only recent undo steps.
func trim_memory() -> void:
	if _undo.size() > 3:
		_undo = _undo.slice(_undo.size() - 3)


# ---------------------------------------------------------------- setup

func _build_ui() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(col)

	var hud := HBoxContainer.new()
	var pause := UI.button("II", false, _pause)
	pause.custom_minimum_size = Vector2(88, 88)
	hud.add_child(pause)
	_level_label = UI.label("", 44, true)
	hud.add_child(_level_label)
	_left_label = UI.label("", 26, false, UI.SOFT)
	_left_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(_left_label)
	col.add_child(hud)

	_board = Control.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.resized.connect(_layout_board)
	col.add_child(_board)

	_tray_panel = PanelContainer.new()
	var st := UI.box(UI.WOOD, UI.WOOD_DARK, 28, 10)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	_tray_panel.add_theme_stylebox_override("panel", st)
	_tray_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_tray_panel)
	_tray = HBoxContainer.new()
	_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_tray.add_theme_constant_override("separation", 8)
	_tray_panel.add_child(_tray)
	resized.connect(_on_screen_resized)

	var boosts := HBoxContainer.new()
	boosts.alignment = BoxContainer.ALIGNMENT_CENTER
	boosts.add_theme_constant_override("separation", 10)
	_rewind_btn = UI.button("↶ Rewind", false, _rewind_pressed)
	_god_btn = UI.button("God tile", false, _god_pressed)
	_slot_btn = UI.button("+1 Slot", false, _extra_slot)
	for b in [_rewind_btn, _god_btn, _slot_btn]:
		b.custom_minimum_size = Vector2(212, 88)
		b.add_theme_font_size_override("font_size", 26)
		b.clip_text = true
		boosts.add_child(b)
	col.add_child(boosts)

	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)

	_toast = UI.label("", 26)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position.y = 110
	_toast.add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.PANEL_EDGE, 16, 3))
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)


func _start() -> void:
	_ngp = Settings.ngp_mode
	_base_cap = 6 if _ngp and Settings.ngp_minus_slot else 7
	_lv = BoardGenerator.build_level(level, Animals.pool_size())
	_tiles = _lv["tiles"]
	var pos: Array = []
	for t in _tiles:
		pos.append(t["pos"])
	_cov = BoardGenerator.cover_lists(pos)
	_rem.clear()
	for t in _tiles:
		_rem[t["id"]] = true
	_hand.clear()
	_cap = _base_cap
	_undo.clear()
	_used_rewind = false
	_used_slot = false
	_busy = false
	var x0 := 999
	var x1 := -999
	var y0 := 999
	var y1 := -999
	var zmax := 0
	for p in pos:
		x0 = mini(x0, p.x)
		x1 = maxi(x1, p.x)
		y0 = mini(y0, p.y)
		y1 = maxi(y1, p.y)
		zmax = maxi(zmax, p.z)
	_bounds = {"x0": x0, "y0": y0, "w": x1 - x0 + 2, "h": y1 - y0 + 2, "zmax": zmax}
	_level_label.text = "Level %d" % level
	_build_inlay()
	_rebuild_board()
	_render_tray()
	_update_hud()
	if _lv["letter"] >= 0:
		_show_toast("A hidden letter is buried here. Dig it out!")
	else:
		_show_toast("%s · %s" % [_lv["cfg"]["tier"], _lv["name"]])


# ---------------------------------------------------------------- board

## Gold marks under the hidden letter. They stay after the tiles are cleared,
## so the finished board shows the letter.
func _build_inlay() -> void:
	for pair in _inlay:
		pair[0].queue_free()
	_inlay.clear()
	if _lv["letter"] < 0:
		return
	for t in _tiles:
		if t["gold"]:
			var p := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("f2b705")
			sb.border_color = Color("b8860b")
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(10)
			p.add_theme_stylebox_override("panel", sb)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_board.add_child(p)
			_inlay.append([p, t["pos"]])


func _recount_blocks() -> void:
	_block.resize(_tiles.size())
	for i in _tiles.size():
		var c := 0
		for j in _cov["above"][i]:
			if _rem.has(j):
				c += 1
		_block[i] = c


func _rebuild_board() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	_recount_blocks()
	var ids: Array = _rem.keys()
	ids.sort_custom(func(a, b):
		var pa: Vector3i = _tiles[a]["pos"]
		var pb: Vector3i = _tiles[b]["pos"]
		return pa.z < pb.z if pa.z != pb.z else pa.y < pb.y)
	for id in ids:
		var t := TileView.make(id, _tiles[id]["type"])
		t.gold = _tiles[id]["gold"]
		t.tapped.connect(_on_tile_tapped)
		_board.add_child(t)
		_nodes[id] = t
		t.covered = _block[id] > 0
	_layout_board()


func _layout_board() -> void:
	if _bounds.is_empty():
		return
	var b := _bounds
	var lift_w: float = b["zmax"] * LIFT
	var avail := _board.size
	var u := minf((avail.x - 8.0) / (b["w"] + lift_w), (avail.y - 16.0) / (b["h"] + lift_w + 0.3))
	u = clampf(u, 8.0, 64.0)
	var total := Vector2(b["w"] + lift_w, b["h"] + lift_w) * u
	var off := (avail - total) / 2.0
	var place := func(p: Vector3i) -> Vector2:
		var shift: float = (b["zmax"] - p.z) * LIFT
		return off + Vector2(p.x - b["x0"] + shift, p.y - b["y0"] + shift) * u
	for pair in _inlay:
		pair[0].position = place.call(pair[1]) + Vector2(u * 0.15, u * 0.15)
		pair[0].size = Vector2(2.0 * u - 2.0 - u * 0.3, 2.0 * u - 2.0 - u * 0.3)
	for id in _nodes:
		var t: TileView = _nodes[id]
		t.position = place.call(_tiles[id]["pos"])
		t.size = Vector2(2.0 * u - 2.0, 2.0 * u + 2.0)


# ---------------------------------------------------------------- tray

func _on_screen_resized() -> void:
	if absf(size.x - _tray_w) < 1.0:
		return
	_tray_w = size.x
	_render_tray()


func _slot_size() -> float:
	# based on the screen width, never the tray's own (which depends on the slots)
	var w := minf(size.x, 760.0) - 32.0 - 8.0 * (_cap - 1)
	return clampf(w / _cap, 40.0, 96.0)


func _render_tray(hidden_id := -1) -> void:
	if _tray == null:
		return
	for c in _tray.get_children():
		_tray.remove_child(c)  # remove now, so old slots don't widen the tray this frame
		c.queue_free()
	var s := _slot_size()
	for i in _cap:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(s, s * 1.05)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.18)
		sb.set_corner_radius_all(int(s * 0.2))
		if i >= _base_cap:
			sb.border_color = Color("ffe08a")
			sb.set_border_width_all(3)
		slot.add_theme_stylebox_override("panel", sb)
		_tray.add_child(slot)
		if i < _hand.size():
			var id: int = _hand[i]
			var t := TileView.make(id, _tiles[id]["type"])
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.set_anchors_preset(Control.PRESET_FULL_RECT)
			t.name = "T%d" % id
			if id == hidden_id:
				t.modulate.a = 0.0
			slot.add_child(t)


func _tray_tile(id: int) -> TileView:
	for slot in _tray.get_children():
		var t := slot.get_node_or_null("T%d" % id)
		if t:
			return t
	return null


# ---------------------------------------------------------------- moves

func _on_tile_tapped(id: int) -> void:
	if _busy or not _rem.has(id) or _block[id] > 0:
		return
	_take(id)


## Moves a tile from the board to the tray (a tap, or the God tile).
func _take(id: int) -> void:
	_busy = true
	_undo.append({"rem": _rem.duplicate(), "hand": _hand.duplicate()})
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()

	var node: TileView = _nodes[id]
	var from := Rect2(node.global_position, node.size)
	_nodes.erase(id)
	node.queue_free()
	_rem.erase(id)
	for b in _cov["below"][id]:
		_block[b] -= 1
		if _block[b] == 0 and _nodes.has(b):
			_nodes[b].covered = false

	var animal: int = _tiles[id]["type"]
	var at := -1
	for i in _hand.size():
		if _tiles[_hand[i]]["type"] == animal:
			at = i
	_hand.insert(at + 1 if at >= 0 else _hand.size(), id)
	Sfx.play("tap")
	Settings.buzz(12)
	_render_tray(id)
	_update_hud()

	await get_tree().process_frame
	if not is_inside_tree():
		return  # the player left this screen mid-move
	var target := _tray_tile(id)
	if target:
		var flyer := TileView.make(id, animal)
		flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx.add_child(flyer)
		flyer.global_position = from.position
		flyer.size = from.size
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(flyer, "global_position", target.global_position, FLY_TIME)
		tw.tween_property(flyer, "size", target.size, FLY_TIME)
		await tw.finished
		if not is_inside_tree():
			return
		flyer.queue_free()
		if is_instance_valid(target):
			target.modulate.a = 1.0
	await _resolve()
	if not is_inside_tree() or _tiles.is_empty():
		return
	_busy = false


func _resolve() -> void:
	var counts := {}
	for h in _hand:
		var a: int = _tiles[h]["type"]
		counts[a] = counts.get(a, 0) + 1
	var matched := -1
	for a in counts:
		if counts[a] >= 3:
			matched = a
	if matched >= 0:
		var ids: Array = []
		for h in _hand:
			if _tiles[h]["type"] == matched and ids.size() < 3:
				ids.append(h)
		Sfx.play("match")
		Settings.buzz(25)
		var tw := create_tween().set_parallel()
		for h in ids:
			var t := _tray_tile(h)
			if t:
				t.pivot_offset = t.size / 2.0
				tw.tween_property(t, "scale", Vector2.ZERO, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		await tw.finished
		if not is_inside_tree():
			return
		_hand = _hand.filter(func(h): return not ids.has(h))
		_render_tray()
	_update_hud()
	_check_end()


func _check_end() -> void:
	if _rem.is_empty() and _hand.is_empty():
		_won()
	elif _hand.size() >= _cap:
		_lost()


func _won() -> void:
	Settings.complete_level(level)
	Settings.buzz(40)
	var is_letter: bool = _lv.get("letter", -1) >= 0
	_undo.clear()  # nothing left to undo; free the snapshots now
	if level >= LevelData.LEVEL_COUNT:
		Sfx.play("win")
		_release()
		Popups.thanks_1000(main)
		return
	if is_letter:
		Sfx.play("win")
		await get_tree().create_timer(0.6).timeout  # a moment to see the finished letter
		if not is_inside_tree():
			return
		Popups.letter_won(main, level)
		_release()
		return
	Sfx.play("win")
	_release()
	var o := Overlay.make("Level complete!", "Level %d done. Level %d is unlocked." % [level, level + 1])
	o.add_button("Next level", func(): main.start_level(level + 1), true)
	o.add_button("Levels", func(): main.show_levels())
	main.add_overlay(o)


func _lost() -> void:
	Sfx.play("lose")
	Settings.buzz(60)
	var o := Overlay.make("Tray full", "No more room. Use a booster or try again.")
	if _can_rewind():
		o.add_button("↶ Undo last move", func():
			o.close()
			_rewind(), true)
	elif not _undo.is_empty():
		o.add_button("▶ Watch an ad to undo", func():
			o.close()
			_rewind_pressed(), true)
	if not _used_slot:
		o.add_button("+1 Slot", func():
			o.close()
			_extra_slot(), true)
	o.add_button("Try again", func(): main.start_level(level))
	o.add_button("Main menu", func(): main.show_menu())
	if Settings.dev_mode:
		o.add_button("Dev: win this level", func():
			o.close()
			_dev_win())
	main.add_overlay(o)


# ---------------------------------------------------------------- boosters

func _can_rewind() -> bool:
	return not _undo.is_empty() and (_ngp or Settings.dev_mode or not _used_rewind)


## The Rewind button: free the first time, then via an ad (or free when ad-free).
func _rewind_pressed() -> void:
	if _busy or _undo.is_empty():
		return
	if _can_rewind():
		_rewind()
	else:
		Shop.reward(main, "one more Rewind", _rewind_after_ad)


func _rewind_after_ad() -> void:
	_used_rewind = false
	_rewind()


func _rewind() -> void:
	if _busy or not _can_rewind():
		return
	var s: Dictionary = _undo.pop_back()
	_rem = s["rem"]
	_hand = s["hand"]
	if not _ngp:
		_used_rewind = true
	Sfx.play("boost")
	_rebuild_board()
	_render_tray()
	_update_hud()
	_show_toast("Last move undone")


func _extra_slot() -> void:
	if _busy or _used_slot:
		return
	_cap = _base_cap + 1
	_used_slot = true
	Sfx.play("boost")
	_render_tray()
	_update_hud()
	_show_toast("Tray now holds %d" % _cap)


# ---------------------------------------------------------------- hud

func _update_hud() -> void:
	_left_label.text = "  %s%d tiles left" % ["New Game+ · " if _ngp else "", _rem.size()]
	_rewind_btn.disabled = _undo.is_empty()
	if _ngp:
		_rewind_btn.text = "↶ Undo"
	elif _can_rewind() or _undo.is_empty():
		_rewind_btn.text = "↶ Rewind"
	else:
		_rewind_btn.text = "▶ Rewind"  # ▶ = watch an ad
	var gods := Settings.god_tiles
	_god_btn.text = "God ∞" if Settings.dev_mode else ("God ×%d" % gods if gods > 0 else "▶ God tile")
	_slot_btn.disabled = _used_slot
	_slot_btn.text = "+1 Used" if _used_slot else "+1 Slot"


func _show_toast(text: String) -> void:
	_toast.text = "  %s  " % text
	_toast.reset_size()
	_toast.position.x = (size.x - _toast.size.x) / 2.0
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.8)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.3)


func _pause() -> void:
	var o := Overlay.make("Paused")
	o.add_button("Resume", o.close, true)
	o.add_button("Restart level", func(): main.start_level(level))
	o.add_button("Settings", func(): main.open_settings())
	o.add_button("Main menu", func(): main.show_menu())
	if Settings.dev_mode:
		o.add_button("Dev: win this level", func():
			o.close()
			_dev_win())
	main.add_overlay(o)


# ---------------------------------------------------------------- God tile

func _god_pressed() -> void:
	if _busy or _rem.is_empty():
		return
	if Settings.god_tiles > 0 or Settings.dev_mode:
		_god_pick()
	else:
		Shop.reward(main, "one God tile", func():
			Settings.god_tiles += 1
			Settings.save()
			_update_hud()
			_god_pick())


## Step 1: choose an animal that is still on the board.
func _god_pick() -> void:
	var counts := {}
	for id in _rem:
		var a: int = _tiles[id]["type"]
		counts[a] = counts.get(a, 0) + 1
	var o := Overlay.make("God tile", "Pick the animal you want. Its most buried tile jumps into your tray.")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var animals: Array = counts.keys()
	animals.sort()
	for a in animals:
		var b := Button.new()
		b.custom_minimum_size = Vector2(118, 140)
		b.add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.PANEL_EDGE, 16, 4))
		var t := TileView.make(-1, a)
		t.position = Vector2(14, 6)
		t.size = Vector2(90, 96)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		var l := UI.label("×%d" % counts[a], 22, true, UI.SOFT)
		l.position = Vector2(0, 104)
		l.size = Vector2(118, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		var animal: int = a
		b.pressed.connect(func():
			o.close()
			_god_confirm(animal))
		grid.add_child(b)
	var c := CenterContainer.new()
	c.add_child(grid)
	o.box.add_child(c)
	o.add_button("Cancel", o.close)
	main.add_overlay(o)


## Step 2: double-check before using it.
func _god_confirm(animal: int) -> void:
	var o := Overlay.make("Use your God tile?", "Your God tile will become a %s." % Animals.label(animal))
	var holder := CenterContainer.new()
	var box := Control.new()
	box.custom_minimum_size = Vector2(150, 160)
	var t := TileView.make(-1, animal)
	t.size = Vector2(150, 160)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	holder.add_child(box)
	o.box.add_child(holder)
	o.add_button("Yes, make it a %s" % Animals.label(animal), func():
		o.close()
		_god_use(animal), true)
	o.add_button("No, pick again", func():
		o.close()
		_god_pick())
	o.add_button("Cancel", o.close)
	main.add_overlay(o)


func _god_use(animal: int) -> void:
	if _busy:
		return
	var best := -1
	for id in _rem:
		if _tiles[id]["type"] != animal:
			continue
		if best < 0 or _block[id] > _block[best] or (_block[id] == _block[best] and _tiles[id]["pos"].z < _tiles[best]["pos"].z):
			best = id
	if best < 0:
		return
	if not Settings.dev_mode:
		Settings.god_tiles -= 1
		Settings.save()
	_show_toast("God tile: %s!" % Animals.label(animal))
	_take(best)


# ---------------------------------------------------------------- dev mode

func _dev_win() -> void:
	if _busy:
		return
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	_rem.clear()
	_hand.clear()
	_render_tray()
	_update_hud()
	_won()
