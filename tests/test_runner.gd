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
	Settings.god_tiles = 3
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
	print("NG+ tray slots: ", g._cap, " (expect 6)")
	for i in 3:
		var free: Array = []
		for id in g._rem:
			if g._block[id] == 0:
				free.append(id)
		g._on_tile_tapped(free[0])
		await get_tree().create_timer(0.6).timeout
	g._rewind()
	g._rewind()
	print("NG+ after two undos, tray has ", g._hand.size(), " (expect 1), undo still available: ", g._can_rewind())
	Settings.ngp_mode = false

	# God tile: pick an animal, its most buried tile goes to the tray
	Settings.god_tiles = 2
	main.start_level(300)
	await get_tree().process_frame
	g = main._current
	var buried := -1
	for id in g._rem:
		if g._block[id] > 0:
			buried = id
			break
	var animal: int = g._tiles[buried]["type"]
	var before: int = g._rem.size()
	g._god_use(animal)
	await get_tree().create_timer(0.8).timeout
	var took_buried := false
	for t in g._tiles:
		if t["type"] == animal and not g._rem.has(t["id"]):
			took_buried = true
	print("God tile: board %d -> %d, stock %d (expect 1), took that animal: %s" % [before, g._rem.size(), Settings.god_tiles, took_buried])

	# Rewind after the free one: plays a (test) ad, then rewinds
	main.start_level(301)
	await get_tree().process_frame
	g = main._current
	for i in 2:
		var free2: Array = []
		for id in g._rem:
			if g._block[id] == 0:
				free2.append(id)
		g._on_tile_tapped(free2[0])
		await get_tree().create_timer(0.6).timeout
	g._rewind_pressed()  # free
	await get_tree().process_frame
	var hand_after_free: int = g._hand.size()
	g._rewind_pressed()  # needs an ad now
	await get_tree().process_frame
	var ad_overlay: Overlay = null
	for c in main.get_children():
		if c is Overlay and c.box.get_child(0).text == "Advert":
			ad_overlay = c
	print("Rewind: free one used (tray %d), ad shown for the next: %s" % [hand_after_free, ad_overlay != null])
	await get_tree().create_timer(3.3).timeout
	for b in ad_overlay.box.get_children():
		if b is Button and b.text == "Collect reward":
			b.pressed.emit()
	await get_tree().process_frame
	print("Rewind after ad: tray now %d (expect 0)" % g._hand.size())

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
	Settings.god_tiles = 3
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
				if title == "Tray full":
					c.close()
					if game._can_rewind() and rewinds < 3:
						rewinds += 1
						game._rewind()
					elif not game._used_slot:
						game._extra_slot()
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
