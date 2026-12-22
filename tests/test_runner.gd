extends Node
## Automated checks. Run from the project folder:
##   godot --headless --path . res://tests/test.tscn
## 1. all 1000 levels generate boards that pass the solvability replay
## 2. plays levels through the real game screen (taps, matches, boosters, win/lose),
##    including hidden-letter levels and New Game+
## 3. opens every special pop-up, the certificate and the credits

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# start from a known state (a previous run may have left dev mode on)
	Settings.dev_mode = false
	Settings.ngp_mode = false
	Settings.ngp_minus_slot = false
	Settings.adfree_year_until = 0.0
	Settings.adfree_ten_until = 0.0
	Settings.slot6_owned = false
	Settings.set_beginner_view(false)
	var fails := 0
	var designs := {}
	var t0 := Time.get_ticks_msec()
	for n in range(1, LevelData.LEVEL_COUNT + 1):
		var lv := BoardGenerator.build_level(n, Animals.pool_size())
		designs[lv["name"]] = true
		if not lv["ok"] or lv["tiles"].size() % 3 != 0:
			fails += 1
			print("FAIL level ", n)
		if Shapes.letter_index(n) >= 0:
			var gold := 0
			for t in lv["tiles"]:
				if t["gold"]:
					gold += 1
			if gold != Shapes.glyph_cells(Shapes.MESSAGE[Shapes.letter_index(n)]).size():
				fails += 1
				print("FAIL letter tiles on level ", n)
	# Every overlap between layers is either DIRECT (same spot) or STAGGERED
	# (exactly half a tile right/left and up/down), and covering matches the drawing
	var odd := 0
	for n in range(1, LevelData.LEVEL_COUNT + 1):
		var lvs := BoardGenerator.build_level(n, Animals.pool_size())
		var ps: Array = []
		for t in lvs["tiles"]:
			ps.append(t["pos"])
		for i in ps.size():
			for j in ps.size():
				var p: Vector3i = ps[i]
				var q: Vector3i = ps[j]
				if q.z > p.z and absi(q.x - p.x) < 2 and absi(q.y - p.y) < 2:
					var d := Vector2i(absi(q.x - p.x), absi(q.y - p.y))
					if d != Vector2i(0, 0) and d != Vector2i(1, 1):
						odd += 1
	if odd > 0:
		fails += 1
		print("FAIL %d overlaps that are neither direct nor staggered" % odd)
	print("layer overlaps: all direct or staggered: ", odd == 0)
	# covering: stacked and staggered count; side by side and corner-only touches don't
	var cv := [
		BoardGenerator.covers(Vector3i(0, 0, 1), Vector3i(0, 0, 0), 0.12),
		BoardGenerator.covers(Vector3i(1, 1, 1), Vector3i(0, 0, 0), 0.12),
		not BoardGenerator.covers(Vector3i(2, 0, 1), Vector3i(0, 0, 0), 0.12),
		not BoardGenerator.covers(Vector3i(1, -1, 1), Vector3i(0, 0, 0), 0.95),
	]
	if cv.has(false):
		fails += 1
		print("FAIL covering rules ", cv)
	print("covering rules (stacked, staggered, side by side, corners only): ", cv)

	# Very hard levels use their tuned boards (animals and a proven winning order)
	var tuned := 0
	var tuned_bad := 0
	for n in range(1, LevelData.LEVEL_COUNT + 1):
		var t := BoardGenerator.tuned(n)
		if not t.has("types"):
			continue
		tuned += 1
		var lvt := BoardGenerator.build_level(n, Animals.pool_size())
		var same: bool = lvt["tiles"].size() == t["types"].size()
		if same:
			for i in lvt["tiles"].size():
				if lvt["tiles"][i]["type"] != int(t["types"][i]):
					same = false
					break
		if not same:
			tuned_bad += 1
	if tuned_bad > 0:
		fails += 1
		print("FAIL %d tuned levels no longer match their stored board (re-run tools/tune_levels.py)" % tuned_bad)
	print("tuned Very hard levels in use: %d" % tuned)

	# a level is the same board every time it's played
	var r1 := BoardGenerator.build_level(250, Animals.pool_size())
	var r2 := BoardGenerator.build_level(250, Animals.pool_size())
	var rep := true
	for i in r1["tiles"].size():
		if r1["tiles"][i]["type"] != r2["tiles"][i]["type"]:
			rep = false
	if not rep:
		fails += 1
		print("FAIL level 250 differs between two builds")

	# New Game+ with one fewer slot: boards must be winnable with 4 slots
	for n in range(1, LevelData.LEVEL_COUNT + 1, 10):
		var lv4 := BoardGenerator.build_level(n, Animals.pool_size(), 4)
		if not lv4["ok"]:
			fails += 1
			print("FAIL 4-slot level ", n)
	print("generated %d levels in %d ms, %d designs, failures: %d" % [LevelData.LEVEL_COUNT, Time.get_ticks_msec() - t0, designs.size(), fails])

	var saved_best := Settings.best_level
	var main: Control = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	var results := {"win": 0, "lose": 0}
	for n in [1, 2, 3, 100, 108, 250, 999]:
		main.start_level(n)
		await get_tree().process_frame
		await get_tree().process_frame
		var game: Control = main._current
		var lv_name: String = game._lv["name"]
		var lv_tiles: int = game._tiles.size()
		var r: String = await _autoplay(game)
		results[r] += 1
		print("level %d (%s, %d tiles): %s" % [n, lv_name, lv_tiles, r])
	print("results ", results)

	# New Game+ with one fewer slot and unlimited undo
	Settings.ngp_unlocked = true
	Settings.ngp_minus_slot = true
	Settings.ngp_mode = true
	main.start_level(5)
	await get_tree().process_frame
	var g: Control = main._current
	print("NG+ tray slots: ", g._cap, " (expect 4)")
	for i in 3:
		g._on_tile_tapped(_free_tiles(g)[0])
		await get_tree().create_timer(0.6).timeout
	g._rewind_pressed()
	g._rewind_pressed()
	print("NG+ after two undos, tray has ", g._hand.size(), " (expect 1), undo still available: ", g._can_rewind())
	Settings.ngp_mode = false
	Settings.ngp_minus_slot = false

	# Normal game: 5 slots
	main.start_level(300)
	await get_tree().process_frame
	g = main._current
	print("Normal tray slots: ", g._cap, " (expect 5)")

	# God tile as the level's powerup: an ad, then the most buried tile of that animal
	var buried := -1
	for id in g._rem:
		if g._block[id] > 0:
			buried = id
			break
	var animal: int = g._tiles[buried]["type"]
	var before: int = g._rem.size()
	g._god_confirm(animal)
	await get_tree().process_frame
	_press(main, "Use your God tile?", "▶ Yes, watch an ad")
	await get_tree().process_frame
	var ad_shown := _overlay(main, "Advert") != null
	await get_tree().create_timer(3.3).timeout
	_press(main, "Advert", "Collect reward")
	await get_tree().create_timer(0.8).timeout
	var took_buried := false
	for t in g._tiles:
		if t["type"] == animal and not g._rem.has(t["id"]):
			took_buried = true
	print("God tile: ad shown %s, board %d -> %d, took that animal: %s, powerups used %d (expect 1)" % [ad_shown, before, g._rem.size(), took_buried, g._powerups_used])
	g._rewind_pressed()
	await get_tree().process_frame
	print("Second powerup refused: %s, buttons off: %s" % [_overlay(main, "Advert") == null, g._rewind_btn.disabled and g._god_btn.disabled and g._slot_btn.disabled])

	# Rewind as the powerup: the last 3 tiles in the tray go back on the board
	main.start_level(301)
	await get_tree().process_frame
	g = main._current
	for i in 4:
		g._on_tile_tapped(_free_tiles(g)[0])
		await get_tree().create_timer(0.6).timeout
	var hand_before: int = g._hand.size()
	var board_before: int = g._rem.size()
	var newest: int = g._hand[0]
	for h in g._hand:
		if g._taken_at[h] > g._taken_at[newest]:
			newest = h
	g._rewind_pressed()
	await get_tree().process_frame
	await get_tree().create_timer(3.3).timeout
	_press(main, "Advert", "Collect reward")
	await get_tree().process_frame
	var back := mini(3, hand_before)
	print("Rewind: tray %d -> %d (expect %d), board %d -> %d (expect %d), newest tile back: %s" % [hand_before, g._hand.size(), hand_before - back, board_before, g._rem.size(), board_before + back, g._rem.has(newest)])

	# Out of space: fill the tray, then buy the 6th slot from the pop-up (test purchase)
	main.start_level(400)
	await get_tree().process_frame
	g = main._current
	var guard := 0
	while _overlay(main, "Out of space") == null and guard < 40:
		guard += 1
		var inhand := {}
		for h in g._hand:
			inhand[g._tiles[h]["type"]] = true
		var pick: int = _free_tiles(g)[0]
		for id in _free_tiles(g):
			if not inhand.has(g._tiles[id]["type"]):
				pick = id
				break
		g._on_tile_tapped(pick)
		await get_tree().create_timer(0.6).timeout
	var lost := _overlay(main, "Out of space")
	var labels: Array = []
	for c in lost.box.get_children():
		if c is Button:
			labels.append(c.text)
	print("Out of space options: ", labels)
	_press(main, "Out of space", "Get a 6th slot forever")
	await get_tree().process_frame
	_press(main, "Test purchase", "Cancel")
	await get_tree().process_frame
	print("Cancelled purchase brings the pop-up back: ", _overlay(main, "Out of space") != null)
	_press(main, "Out of space", "Get a 6th slot forever")
	await get_tree().process_frame
	_press(main, "Test purchase", "Buy (test)")
	await get_tree().process_frame
	print("After buying: slot6 owned %s, tray %d/%d (expect 5/6), +1 button says '%s'" % [Settings.slot6_owned, g._hand.size(), g._cap, g._slot_btn.text])
	main.start_level(401)
	await get_tree().process_frame
	print("Next level starts with %d slots (expect 6)" % main._current._cap)
	Settings.slot6_owned = false

	# Test-mode purchase removes ads
	Settings.adfree_year_until = 0.0
	Settings.adfree_ten_until = 0.0
	Shop._grant({"productId": Shop.PRODUCT_TEN, "transactionDate": Time.get_unix_time_from_system()}, true)
	print("10-year purchase: ads removed = %s, %s" % [Shop.ads_removed(), Shop.status_text()])
	Settings.adfree_ten_until = 0.0
	Shop.open_store(main)
	await get_tree().process_frame

	# Dev mode: every level unlocked, win instantly
	Settings.dev_mode = true
	print("Dev mode unlocks up to level %d" % Settings.unlocked_up_to())
	# Beginner view (dev panel): a fresh player, nothing saved, own state restored after
	var keep_best := Settings.best_level
	Settings.set_beginner_view(true)
	var fresh := Settings.best_level == 0 and not Settings.dev_mode and Settings.unlocked_up_to() == 1 and not Settings.ngp_unlocked
	Settings.best_level = 7
	Settings.save_now()  # must not write while in beginner view
	Settings.set_beginner_view(false)
	print("Beginner view: fresh player %s, own progress back %s" % [fresh, Settings.best_level == keep_best])
	if not fresh or Settings.best_level != keep_best:
		fails += 1
		print("FAIL beginner view")
	main.start_level(1000)
	await get_tree().process_frame
	main._current._dev_win()
	await get_tree().process_frame
	var thanks := false
	for c in main.get_children():
		if c is Overlay and c.box.get_child(0).text == CreditsData.THANKS_1000_TITLE:
			thanks = true
	print("Dev win on level 1000 shows the thank-you: %s" % thanks)
	Settings.dev_mode = false
	SettingsPanel.open(main)
	await get_tree().process_frame

	# Memory: start, abandon and finish many levels, then check nothing piles up
	main.show_menu()
	for i in 3:
		await get_tree().process_frame
	var nodes_before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var objects_before := Performance.get_monitor(Performance.OBJECT_COUNT)
	Settings.dev_mode = true
	for n in [7, 150, 420, 104, 999, 33, 600, 108, 12, 875, 301, 55, 777, 1000, 2]:
		main.start_level(n)
		await get_tree().process_frame
		var gm: Control = main._current
		var fr: Array = []
		for id in gm._rem:
			if gm._block[id] == 0:
				fr.append(id)
		gm._on_tile_tapped(fr[0])           # leave mid-move half the time
		if n % 2 == 0:
			await get_tree().create_timer(0.5).timeout
			gm._dev_win()
			await get_tree().create_timer(0.8).timeout
	Settings.dev_mode = false
	main.show_menu()
	for i in 5:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var nodes_after := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var objects_after := Performance.get_monitor(Performance.OBJECT_COUNT)
	print("Memory after 15 levels: nodes %d -> %d, objects %d -> %d, orphan nodes %d (expect same nodes, 0 orphans)" % [nodes_before, nodes_after, objects_before, objects_after, orphans])

	# special pop-ups
	Popups.letter_won(main, 104)
	await get_tree().process_frame
	Popups.letter_won(main, 108)
	await get_tree().process_frame
	Popups.thanks_1000(main)
	await get_tree().process_frame
	Popups.new_game_plus(main)
	await get_tree().process_frame
	var cert := Certificate.open(main)
	await get_tree().process_frame
	main.show_credits()
	await get_tree().process_frame
	main.show_levels()
	await get_tree().process_frame
	print("pop-ups, certificate, credits and level select opened")
	Settings.best_level = saved_best
	Settings.ngp_unlocked = false
	Settings.ngp_minus_slot = false
	Settings.slot6_owned = false
	Settings.dev_mode = false
	Settings.ngp_mode = false
	Settings.save()
	get_tree().quit(0)


func _autoplay(game: Control) -> String:
	var guard := 0
	var rewinds := 0
	while guard < 500:
		guard += 1
		for c in game.main.get_children():
			if c is Overlay:
				var title: String = c.box.get_child(0).text
				if title == "Out of space":
					c.close()
					# use the level's one powerup without the ad
					if game._powerup_left() and not game._hand.is_empty():
						game._powerups_used += 1
						game._rewind()
					else:
						return "lose"
				elif title != "Paused":
					return "win"
		await get_tree().process_frame
		if game._busy:
			continue
		if game._rem.is_empty():
			await get_tree().create_timer(0.8).timeout
			continue
		var free: Array = []
		for id in game._rem:
			if game._block[id] == 0:
				free.append(id)
		if free.is_empty():
			continue
		var cnt := {}
		for id in free:
			var a = game._tiles[id]["type"]
			cnt[a] = cnt.get(a, 0) + 1
		var hand := {}
		for h in game._hand:
			var a = game._tiles[h]["type"]
			hand[a] = hand.get(a, 0) + 1
		var best = free[0]
		var bs := -1.0
		for id in free:
			var a = game._tiles[id]["type"]
			var s: float = (100.0 if hand.get(a, 0) + cnt[a] >= 3 else 0.0) + hand.get(a, 0) * 20.0 + cnt[a] * 5.0 + randf()
			if s > bs:
				bs = s
				best = id
		game._on_tile_tapped(best)
		await get_tree().create_timer(0.55).timeout
	return "lose"


static func _free_tiles(g: Control) -> Array:
	var free: Array = []
	for id in g._rem:
		if g._block[id] == 0:
			free.append(id)
	return free


static func _overlay(main: Node, title: String) -> Overlay:
	for c in main.get_children():
		if c is Overlay and not c.is_queued_for_deletion() and c.box.get_child(0).text == title:
			return c
	return null


## Presses the button whose text starts with `start` in the pop-up titled `title`.
static func _press(main: Node, title: String, start: String) -> void:
	var o := _overlay(main, title)
	if o == null:
		print("FAIL no pop-up '%s'" % title)
		return
	for b in o.box.get_children():
		if b is Button and b.text.begins_with(start):
			b.pressed.emit()
			return
	print("FAIL no button '%s' in '%s'" % [start, title])
