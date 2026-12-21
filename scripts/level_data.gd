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


static func level_cfg(n: int) -> Dictionary:
	if n <= 3:
		var t := (n - 1) / 2.0
		return {"tier": "Tutorial", "tiles": [18, 24, 30][n - 1], "types": 4 + n - 1, "open": 1 if n < 3 else 2, "spread": lerpf(0.2, 0.4, t)}
	if n <= 15:
		var e := (n - 4) / 11.0
		return {"tier": "Easy", "tiles": int(round(lerpf(36, 66, e) / 3.0)) * 3, "types": int(round(lerpf(6, 10, e))), "open": 2, "spread": lerpf(0.45, 0.6, e)}
	var f := hardness(n)
	return {
		"tier": "Medium" if f < 0.5 else "Hard",
		"tiles": int(round(lerpf(69, 150, f) / 3.0)) * 3,
		"types": int(round(lerpf(10, 20, f))),
		"open": 2 if f < 0.4 else 3,
		"spread": lerpf(0.6, 0.9, f),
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
	var hex: bool = info[3] == "hex" or (info[3] == "any" and rng.randf() < 0.3)
	var rot := 0 if info[4] else rng.randi() % 4
	var flip := rng.randf() < 0.5
	return {"shape": shape, "style": style, "hex": hex, "rot": rot, "flip": flip, "seed": rng.randi(),
		"name": "%s · %s" % [Shapes.display_name(shape), style]}
