class_name LevelData
## The 1000-level plan: difficulty for each level and which board design it uses.
## Everything here is decided by the level number, so level 57 always has the
## same design; the animals are shuffled every attempt.

const LEVEL_COUNT := 1000
const THANK_YOU_LEVEL := 108


## Difficulty from 0 (start of Medium) to 1 (hardest), with variety:
## a slow climb across all 1000 levels, a gentle wave, a breather every 10th level
## and a tougher "challenge" every 25th.
static func hardness(n: int) -> float:
	if n < 16:
		return 0.0
	var f := pow(float(n - 16) / float(LEVEL_COUNT - 16), 0.85)
	f += 0.07 * sin(n * 1.31) + 0.04 * sin(n * 0.37)
	if n % 10 == 0 and Shapes.letter_index(n) < 0:
		f -= 0.15
	if n % 25 == 0:
		f += 0.12
	return clampf(f, 0.0, 1.0)


## tiles: board size. types: different animals. open/spread: how far apart
## matching tiles are hidden from each other. flat: how much of the board is the
## bottom layer (lower = more layers stacked on top). free: at most this many
## animals can be matched from the top layer before digging. tight: how many
## winnable arrangements to compare, keeping the one with the fewest good
## routes (0 = take the first). summit: chance of a Summit (pyramid) board.
static func level_cfg(n: int) -> Dictionary:
	if n <= 3:
		var t := (n - 1) / 2.0
		return {"tier": "Tutorial", "tiles": [18, 24, 30][n - 1], "types": 4 + n - 1, "open": 1 if n < 3 else 2,
			"spread": lerpf(0.2, 0.4, t), "flat": 0.95, "free": 99, "tight": 0, "summit": 0.0}
	if n <= 15:
		var e := (n - 4) / 11.0
		return {"tier": "Easy", "tiles": int(round(lerpf(45, 84, e) / 3.0)) * 3, "types": int(round(lerpf(6, 11, e))), "open": 2,
			"spread": lerpf(0.55, 0.7, e), "flat": lerpf(0.65, 0.42, e), "free": 2 if n < 10 else 1, "tight": 0,
			"summit": 0.0 if n < 8 else 0.25}
	# everything after the first 15 levels starts a fifth of the way up the
	# difficulty scale, so even the gentlest Medium levels need some digging
	var g := 0.2 + 0.8 * hardness(n)
	var challenge := n % 25 == 0 or g >= 0.85
	return {
		"tier": "Challenge" if challenge and g >= 0.55 else ("Medium" if g < 0.55 else "Hard"),
		"tiles": int(round(lerpf(90, 210, g) / 3.0)) * 3,
		"types": int(round(lerpf(11, 22, g))),
		"open": 2 if g < 0.3 else 3,
		"spread": lerpf(0.7, 0.97, g),
		"flat": lerpf(0.38, 0.22, g),
		"free": 1 if g < 0.4 else 0,
		"tight": 12 if challenge else (6 if g >= 0.55 else 2),
		"summit": 1.0 if challenge else (0.6 if g >= 0.55 else 0.35),
	}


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
