class_name LevelData
## The 1000-level plan: difficulty for each level and which board design it uses.
## Everything here is decided by the level number, so level 57 is always the
## same board, every time and on every phone.

const LEVEL_COUNT := 1000
const THANK_YOU_LEVEL := 108


## How far through the game a level is, from 0 (level 16) to 1 (level 1000).
## Boards grow with this; the tier (below) sets how hard each one is.
static func hardness(n: int) -> float:
	if n < 16:
		return 0.0
	return clampf(pow(float(n - 16) / float(LEVEL_COUNT - 16), 0.85), 0.0, 1.0)


## Difficulty tier of a level:
##   1-3 Tutorial, 4-19 Easy, 20-49 Medium, 50-99 Hard,
##   100 onwards a repeating Medium, Hard, Very hard (the hidden-letter
##   levels 100-108 are always Medium, so the message can be read).
static func tier(n: int) -> String:
	if n <= 3:
		return "Tutorial"
	if n <= 19:
		return "Easy"
	if n <= 49:
		return "Medium"
	if n <= 99:
		return "Hard"
	if Shapes.letter_index(n) >= 0:
		return "Medium"
	return ["Very hard", "Medium", "Hard"][n % 3]


## tiles: board size. types: different animals. open/spread: how far apart
## matching tiles are hidden from each other. flat: how much of the board is the
## bottom layer (lower = more layers stacked on top). free: at most this many
## animals can be matched from the top layer before digging. tight: how many
## winnable arrangements to compare, keeping the one with the fewest good
## routes (0 = take the first). summit: chance of a Summit (pyramid) board.
## Hard and Very hard boards are also checked ahead of time by
## tools/tune_levels (see data/level_seeds.json).
static func level_cfg(n: int) -> Dictionary:
	var t := tier(n)
	if t == "Tutorial":
		var e0 := (n - 1) / 2.0
		return {"tier": t, "tiles": [18, 24, 30][n - 1], "types": 4 + n - 1, "open": 1 if n < 3 else 2,
			"spread": lerpf(0.2, 0.4, e0), "flat": 0.95, "free": 99, "tight": 0, "summit": 0.0}
	if t == "Easy":
		var e := (n - 4) / 15.0
		return {"tier": t, "tiles": int(round(lerpf(45, 84, e) / 3.0)) * 3, "types": int(round(lerpf(6, 11, e))), "open": 2,
			"spread": lerpf(0.55, 0.7, e), "flat": lerpf(0.65, 0.42, e), "free": 2 if n < 10 else 1, "tight": 0,
			"summit": 0.0 if n < 8 else 0.25}
	var g := hardness(n)
	match t:
		"Medium":
			return {"tier": t, "tiles": _tiles(lerpf(90, 180, g)), "types": int(round(lerpf(11, 19, g))),
				"open": 2 if g < 0.3 else 3, "spread": lerpf(0.72, 0.9, g), "flat": lerpf(0.38, 0.26, g),
				"free": 1, "tight": 3, "summit": 0.35}
		"Hard":
			return {"tier": t, "tiles": _tiles(lerpf(105, 200, g)), "types": int(round(lerpf(12, 21, g))),
				"open": 3, "spread": lerpf(0.82, 0.95, g), "flat": lerpf(0.32, 0.22, g),
				"free": 0, "tight": 6, "summit": 0.6}
	# Very hard: a Cascade board (see LayoutBuilder.cascade), tuned with an
	# exact solver so there are very few safe choices (data/level_seeds.json)
	return {"tier": t, "rows": 5 + int(g * 1.99), "length": 13 + int(round(g * 4)),
		"types": int(round(lerpf(12, 20, g))), "open": 3, "spread": 0.95, "flat": 0.3,
		"free": 99, "tight": 0, "summit": 0.0, "cascade": true}


static func _tiles(x: float) -> int:
	return int(round(x / 3.0)) * 3


static func tier_name(n: int) -> String:
	return level_cfg(n)["tier"]


## Which design a level uses. Shapes are dealt like cards, every shape once per
## round in a shuffled order, so the same shape never comes up twice in a row.
static func plan(n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 7919 + 101
	var shape: String
	if n <= 15:
		shape = Shapes.STARTERS[(n - 1) % Shapes.STARTERS.size()]
	else:
		var all := Shapes.names()
		var round_i := (n - 16) / all.size()
		var deck: Array = all.duplicate()
		var drng := RandomNumberGenerator.new()
		drng.seed = round_i * 104729 + 7
		for i in range(deck.size() - 1, 0, -1):
			var j := drng.randi() % (i + 1)
			var t = deck[i]
			deck[i] = deck[j]
			deck[j] = t
		shape = deck[(n - 16) % deck.size()]
	var info: Array = Shapes.INFO[shape]
	var styles := LayoutBuilder.style_names()
	var style: String = "Pyramid" if n <= 3 else styles[rng.randi() % styles.size()]
	# harder levels are often a Summit: a pyramid with only a few tiles free at
	# the start, where the order you free tiles in really matters
	if rng.randf() < level_cfg(n)["summit"]:
		style = "Summit"
	var _grid_roll := rng.randf()  # kept so every level's other choices stay the same
	# no honeycomb (offset-row) grids: their half-overlaps between layers were
	# neither directly on top nor a clean half-tile stagger
	var hex := false
	var rot := 0 if info[4] else rng.randi() % 4
	var flip := rng.randf() < 0.5
	return {"shape": shape, "style": style, "hex": hex, "rot": rot, "flip": flip, "seed": rng.randi(),
		"name": "%s · %s" % [Shapes.display_name(shape), style]}
