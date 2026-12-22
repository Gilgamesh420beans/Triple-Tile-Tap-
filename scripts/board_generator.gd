class_name BoardGenerator
## Builds boards that are guaranteed to be solvable:
## 1. simulate a legal order of removing every tile (always taking an uncovered one),
## 2. assign animals in groups of three along that order,
## 3. replay the order with the real tray rules to confirm it can be won.

## Tray slots in a normal game (a 6th can be added; New Game+ can take one away).
const HAND_CAPACITY := 5


## Each layer is drawn this far (in grid units) higher on screen than the one
## below, so a thin edge of the tile underneath shows. Only upwards: tiles side
## by side never overlap. Deep boards use a smaller step.
const LIFT_MAX := 0.12
const LIFT_MIN := 0.06
## Height of a tile's bottom edge ("lip"), in grid units (TileView draws it at
## 8% of the tile's height). A tile overlapping only another's lip doesn't cover it.
const LIP := 0.16
## Tiles have rounded corners with this radius (TileView: 18% of the width).
## The corners are see-through, so they never count as overlapping.
const CORNER := 0.36
## A tile must overlap another's face by more than this area (in grid units²,
## about 14 x 14 px on a phone) to cover it; thinner slivers don't count.
const MIN_AREA := 0.04


## Boards with no tile directly on top of another (Summit, Cascade) don't need
## any lift: the half-tile stagger already shows what's on top.
static func lift_for(pos: Array) -> float:
	var zmax := 0
	var spots := {}
	var direct := false
	for p in pos:
		zmax = maxi(zmax, p.z)
		var k := Vector2i(p.x, p.y)
		if spots.has(k):
			direct = true
		spots[k] = true
	if not direct:
		return 0.0
	return clampf(1.0 / maxf(zmax, 1.0), LIFT_MIN, LIFT_MAX)


## For every tile: which tiles sit on top of it ("above") and which it sits on ("below").
static func cover_lists(pos: Array) -> Dictionary:
	var lift := lift_for(pos)
	var n := pos.size()
	var above: Array = []
	var below: Array = []
	for i in n:
		above.append([])
		below.append([])
	# covering depends only on how far apart two tiles are, so each distance
	# is worked out once per board
	var memo := {}
	for i in n:
		var u: Vector3i = pos[i]
		for j in n:
			var t: Vector3i = pos[j]
			if t.z <= u.z or absi(t.x - u.x) >= 2 or absi(t.y - u.y) > 3 + int(lift * (t.z - u.z)):
				continue
			var d := t - u
			if not memo.has(d):
				memo[d] = covers(t, u, lift)
			if memo[d]:
				above[i].append(j)
				below[j].append(i)
	return {"above": above, "below": below}


## A tile is covered by a tile in a higher layer that overlaps its face ON
## SCREEN. Tiles are 2 grid units wide and tall with rounded corners. Sideways
## that's simply the grid; up and down, each layer is drawn `lift` higher. So
## this uses the drawn shapes: what looks covered is covered, what looks free
## is free, and only the see-through rounded corners touching doesn't count.
static func covers(top: Vector3i, under: Vector3i, lift := LIFT_MAX) -> bool:
	var dz := top.z - under.z
	if dz <= 0 or absi(top.x - under.x) >= 2:
		return false
	# `top` drawn relative to `under`: its whole tile [dx, dx+2] x [dy, dy+2]
	# against `under`'s face [0, 2] x [0, 2 - LIP] (its bottom edge doesn't count)
	var dx := float(top.x - under.x)
	var dy := float(top.y - under.y) - lift * dz
	var x0 := maxf(dx, 0.0)
	var x1 := minf(dx + 2.0, 2.0)
	var y0 := maxf(dy, 0.0)
	var y1 := minf(dy + 2.0, 2.0 - LIP)
	if x1 <= x0 or y1 <= y0:
		return false
	if x1 - x0 >= 1.0 and y1 - y0 >= 1.0:
		return true  # a big overlap always reaches well past the corners
	# thin overlap: measure how much of it is inside both rounded shapes
	const N := 12
	var hits := 0
	for i in N:
		var px := x0 + (i + 0.5) * (x1 - x0) / N
		for j in N:
			var py := y0 + (j + 0.5) * (y1 - y0) / N
			if _in_rounded(px, py, 0.0, 0.0, 2.0, 2.0 - LIP) and _in_rounded(px, py, dx, dy, dx + 2.0, dy + 2.0):
				hits += 1
	return hits * (x1 - x0) * (y1 - y0) / (N * N) > MIN_AREA


static func _in_rounded(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> bool:
	if px < ax or px > bx or py < ay or py > by:
		return false
	var cx := clampf(px, ax + CORNER, bx - CORNER)
	var cy := clampf(py, ay + CORNER, by - CORNER)
	return (px - cx) * (px - cx) + (py - cy) * (py - cy) <= CORNER * CORNER


## pos: tile positions. n_types: how many different animals. max_open: how many
## triples may be "in progress" at once along the hidden solution. spread: how
## eagerly new triples are started (higher = matching tiles further apart, so
## more of them are buried). max_free: at most this many animals may be
## matchable straight away from the tiles uncovered at the start. cap: tray
## size the board must be solvable with.
## tight: on harder levels, compare this many winnable arrangements and keep the
## one an ordinary player wins least often (fewest good routes through it).
## pressure: keep the tray as full as the hidden winning order allows (Very hard),
## so most wrong picks overflow the tray.
static func generate(pos: Array, n_types: int, max_open: int, spread: float, kinds_total: int, max_free := 99, cap := HAND_CAPACITY, tight := 0, pressure := false) -> PackedInt32Array:
	var n := pos.size()
	var cov := cover_lists(pos)
	var top: Array[int] = []
	for i in n:
		if cov["above"][i].is_empty():
			top.append(i)
	var best := PackedInt32Array()
	var best_free := 1 << 30
	var best_rate := 2.0
	for attempt in 80:
		var order := _removal_order(n, cov)
		var is_top := PackedByteArray()
		is_top.resize(n)
		for i in top:
			is_top[i] = 1
		var groups := _assign(order, max_open, spread, cap, is_top, pressure)
		if groups.is_empty():
			continue
		var types := _label(groups, n_types, kinds_total, is_top)
		if not verify(cov, types, order, cap):
			continue
		var f := free_triples(types, top)
		if f <= max_free and tight <= 0:
			return types
		if tight > 0 and f <= max_free:
			var rate := win_rate(cov, types, cap, PLAYOUTS)
			# keep the hardest one that a player not planning ahead still
			# sometimes wins (a few routes, not none), unless all are 0
			var key := rate if rate > 0.0 else 1.5
			if key < best_rate:
				rate = key
				best_rate = rate
				best = types
				best_free = -1
			tight -= 1
			if tight == 0:
				return best
			continue
		if f < best_free:
			best_free = f
			best = types
	return best  # closest we found (still solvable), or empty if none


const PLAYOUTS := 24


## How often a player who doesn't plan ahead wins: they finish a match when
## they can, otherwise lean towards animals already in the tray or showing
## more than once, never fill the tray if they can help it, and are a bit
## random. Lower = fewer good routes through the board.
static func win_rate(cov: Dictionary, types: PackedInt32Array, cap: int, plays: int) -> float:
	var wins := 0
	for k in plays:
		if playout(cov, types, cap):
			wins += 1
	return float(wins) / plays


static func playout(cov: Dictionary, types: PackedInt32Array, cap: int) -> bool:
	var n := types.size()
	var block := PackedInt32Array()
	block.resize(n)
	var free: Array[int] = []
	for i in n:
		block[i] = cov["above"][i].size()
		if block[i] == 0:
			free.append(i)
	var hand := {}
	var size := 0
	var left := n
	while left > 0:
		if free.is_empty():
			return false
		var seen := {}
		for i in free:
			seen[types[i]] = seen.get(types[i], 0) + 1
		var pick := -1
		var best := -1e9
		for k in free.size():
			var a: int = types[free[k]]
			var h: int = hand.get(a, 0)
			var sc: float
			if h == 2 or (h + seen[a] >= 3 and size + 3 - h < cap + 1):
				sc = 100.0 + h * 10.0
			elif size + 1 >= cap:
				sc = -1000.0  # would fill the tray
			else:
				sc = h * 12.0 + seen[a] * 4.0 + randf() * 14.0
			if sc > best:
				best = sc
				pick = k
		if best <= -1000.0:
			return false
		var i: int = free[pick]
		free[pick] = free[-1]
		free.pop_back()
		left -= 1
		for b in cov["below"][i]:
			block[b] -= 1
			if block[b] == 0:
				free.append(b)
		var a: int = types[i]
		hand[a] = hand.get(a, 0) + 1
		size += 1
		if hand[a] == 3:
			hand[a] = 0
			size -= 3
	return true


## A legal order of removing every tile: top-down, random among uncovered tiles.
static func _removal_order(n: int, cov: Dictionary) -> Array[int]:
	var block := PackedInt32Array()
	block.resize(n)
	var free: Array[int] = []
	for i in n:
		block[i] = cov["above"][i].size()
		if block[i] == 0:
			free.append(i)
	var order: Array[int] = []
	while not free.is_empty():
		var k := randi() % free.size()
		var i: int = free[k]
		free[k] = free[-1]
		free.pop_back()
		order.append(i)
		for b in cov["below"][i]:
			block[b] -= 1
			if block[b] == 0:
				free.append(b)
	return order


## Walks the removal order and groups the tiles into triples (which animal each
## triple becomes is decided afterwards, by _label). It tracks the tray that this
## order would produce and never lets it reach `cap`, so the board is always
## winnable. Within that, triples are kept open as long as possible, so tiles
## that match end up far apart: one on top, the others buried. It also avoids
## putting all three tiles of a triple on the top layer.
## Returns Array of triples, each [tile, tile, tile]; empty if it got stuck.
static func _assign(order: Array[int], max_open: int, spread: float, cap: int, is_top: PackedByteArray, pressure := false) -> Array:
	var n := order.size()
	var groups: Array = []
	var open: Array = []  # each entry is [count, group index, top tiles]
	var hand := 0
	var started := 0
	for i in order:
		var top_tile := is_top[i] == 1
		var can_start := started < n / 3 and open.size() < max_open and _ok_after(open, hand + 1, cap, -1)
		var allowed: Array = []
		var allowed_any: Array = []
		for oi in open.size():
			var o: Array = open[oi]
			var h2: int = hand + 1 if o[0] == 1 else hand - 2
			if _ok_after(open, h2, cap, oi):
				allowed_any.append(oi)
				if not (top_tile and o[2] + 1 >= 3) and not (top_tile and o[0] == 2 and o[2] >= 1 and randf() < 0.6):
					allowed.append(oi)
		if allowed.is_empty():
			allowed = allowed_any
		var choice := -2  # -1 = start a new triple, otherwise index into open
		if pressure:
			# fill the tray: start a triple if allowed, else grow a single into a
			# pair, and only finish a pair when nothing else fits
			if can_start:
				choice = -1
			else:
				for oi in allowed:
					if open[oi][0] == 1:
						choice = oi
						break
				if choice == -2 and not allowed.is_empty():
					choice = allowed[0]
				if choice == -2:
					return []
		elif can_start and (allowed.is_empty() or randf() < spread):
			choice = -1
		elif not allowed.is_empty():
			# usually finish the oldest open triple, so its tiles end up far apart
			choice = allowed[0] if randf() < 0.75 else allowed[randi() % allowed.size()]
		else:
			return []
		if choice == -1:
			groups.append([i])
			open.append([1, groups.size() - 1, 1 if top_tile else 0])
			started += 1
			hand += 1
		else:
			var o: Array = open[choice]
			groups[o[1]].append(i)
			o[0] += 1
			o[2] += 1 if top_tile else 0
			hand += 1
			if o[0] == 3:
				open.remove_at(choice)
				hand -= 3
	return groups if open.is_empty() else []


## Gives each triple an animal. Animals are shared out evenly, and the triples
## with tiles on the top layer are spread across different animals, so the
## player sees at most two of an animal at the start wherever possible.
static func _label(groups: Array, n_types: int, kinds_total: int, is_top: PackedByteArray) -> PackedInt32Array:
	var kinds: Array = range(kinds_total)
	kinds.shuffle()
	kinds = kinds.slice(0, n_types)
	var quota := {}
	for t in groups.size():
		var k: int = kinds[t % kinds.size()]
		quota[k] = quota.get(k, 0) + 1
	var seen := {}       # animal -> top-layer tiles so far
	var info: Array = [] # [top tiles, group index], most visible first
	for gi in groups.size():
		var v := 0
		for i in groups[gi]:
			v += is_top[i]
		info.append([v + randf() * 0.5, gi])
	info.sort_custom(func(a, b): return a[0] > b[0])
	var types := PackedInt32Array()
	var size := 0
	for g in groups:
		size += g.size()
	types.resize(size)
	for e in info:
		var v := int(e[0])
		var best := -1
		var best_score := 1e9
		for k in quota:
			if quota[k] <= 0:
				continue
			var after: int = seen.get(k, 0) + v
			var score: float = (100.0 if after >= 3 else 0.0) + after * 2.0 - quota[k] + randf()
			if score < best_score:
				best_score = score
				best = k
		quota[best] -= 1
		seen[best] = seen.get(best, 0) + v
		for i in groups[e[1]]:
			types[i] = best
	return types


## After a step the tray holds `h` tiles. That's fine if it's well below cap,
## or one below cap with a pair ready to finish (otherwise the next tile loses).
static func _ok_after(open: Array, h: int, cap: int, grow: int) -> bool:
	if h >= cap:
		return false
	if h < cap - 1:
		return true
	for oi in open.size():
		var c: int = open[oi][0] + (1 if oi == grow else 0)
		if c == 2:
			return true
	return false


## How many animals have three or more tiles among `ids` (the uncovered tiles
## at the start): those can be matched without digging.
static func free_triples(types: PackedInt32Array, ids: Array) -> int:
	var cnt := {}
	for i in ids:
		cnt[types[i]] = cnt.get(types[i], 0) + 1
	var m := 0
	for a in cnt:
		m += cnt[a] / 3
	return m


static func verify(cov: Dictionary, types: PackedInt32Array, order: Array, cap: int) -> bool:
	var n := types.size()
	var block := PackedInt32Array()
	block.resize(n)
	for i in n:
		block[i] = cov["above"][i].size()
	var hand := {}
	var size := 0
	for i in order:
		if block[i] != 0:
			return false
		for b in cov["below"][i]:
			block[b] -= 1
		var t := types[i]
		hand[t] = hand.get(t, 0) + 1
		size += 1
		if hand[t] == 3:
			hand[t] = 0
			size -= 3
		if size >= cap:
			return false
	return size == 0


## Returns {cfg, name, letter, tiles: Array of {id, pos: Vector3i, type, gold}, ok}.
## The design is fixed per level number; the animals change every attempt.
## Which candidate board each tuned level uses (written by tools/tune_levels.py
## after checking every candidate with an exact solver). Missing = candidate 0.
const SEEDS_FILE := "res://data/level_seeds.json"
static var _seeds := {}
static var _seeds_loaded := false


static func tuned(n: int) -> Dictionary:
	if not _seeds_loaded:
		_seeds_loaded = true
		var f := FileAccess.open(SEEDS_FILE, FileAccess.READ) if FileAccess.file_exists(SEEDS_FILE) else null
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_seeds = d.get("levels", {})
	return _seeds.get(str(n), {})


## cap: tray size the board must be solvable with (4 in New Game+ with one fewer slot).
## candidate: which of the level's candidate boards to build (-1 = the tuned one).
## The same level, cap and candidate always give exactly the same board.
static func build_level(n: int, kinds_total: int, cap := HAND_CAPACITY, candidate := -1) -> Dictionary:
	if candidate < 0:
		candidate = int(tuned(n).get("candidate", 0)) if cap == HAND_CAPACITY else 0
	var cfg := LevelData.level_cfg(n)
	var pos: Array = []
	var gold_count := 0
	var name := ""
	var li := Shapes.letter_index(n)
	if li >= 0:
		var ch: String = Shapes.MESSAGE[li]
		var rng := RandomNumberGenerator.new()
		rng.seed = n * 31337
		var letter_n := Shapes.glyph_cells(ch).size()
		# keep the letter and the layer covering it whole; trim only the lid on top
		var target := int(ceil(maxf(cfg["tiles"], letter_n + 48 + 27) / 3.0)) * 3
		var built := LayoutBuilder.build_letter(ch, target, rng)
		pos = built["tiles"]
		gold_count = built["letter_count"]
		name = "Hidden letter" if ch != "♥" else "Hidden heart"
	elif cfg.get("cascade", false):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([n, "cascade"])
		pos = LayoutBuilder.cascade(cfg["rows"], cfg["length"], rng.randf() < 0.5, rng.randf() < 0.5, rng)
		name = "Cascade"
	else:
		var pl := LevelData.plan(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = pl["seed"]
		pos = LayoutBuilder.build(pl["shape"], pl["style"], pl["hex"], pl["rot"], pl["flip"], cfg["tiles"], rng, cfg["flat"], n > 3)
		name = pl["name"]
	var count := pos.size()
	# enough different animals that the uncovered tiles at the start can show
	# at most two of each (otherwise some matches are free without digging)
	var top := 0
	var cov0 := cover_lists(pos)
	for i in count:
		if cov0["above"][i].is_empty():
			top += 1
	var want: int = cfg["types"]
	if n > 3:
		want = maxi(want, int(ceil(top / 2.0)))
	var n_types := mini(want, mini(kinds_total, count / 3))
	# every random choice below comes from this seed, so the board is repeatable
	seed(hash([n, cap, candidate, "triple-tile-tap"]))
	var tuned_lv := tuned(n) if cap == HAND_CAPACITY else {}
	var max_open: int = mini(cfg["open"], cap - 2)
	var max_free: int = cfg["free"] if li < 0 else 1
	var types := PackedInt32Array()
	if tuned_lv.has("types") and tuned_lv.has("order"):
		# a board improved by tools/tune_levels.py: use its animals, after
		# checking its stored winning order still works on this layout
		var tt := PackedInt32Array(tuned_lv["types"])
		var oo: Array[int] = []
		for x in tuned_lv["order"]:
			oo.append(int(x))
		if tt.size() == count and oo.size() == count and verify(cov0, tt, oo, cap):
			types = tt
	if types.is_empty():
		types = generate(pos, n_types, max_open, cfg["spread"], kinds_total, max_free, cap, cfg.get("tight", 0), cfg.get("pressure", false))
	if types.is_empty():
		# very rare: fall back to triples kept closer together, which always fits
		types = generate(pos, n_types, 1, 0.3, kinds_total, 99, cap)
	randomize()  # back to unpredictable for everything else in the game
	var tiles: Array = []
	for i in count:
		tiles.append({"id": i, "pos": pos[i], "type": types[i] if types.size() > 0 else 0, "gold": li >= 0 and pos[i].z == 0})
	return {"cfg": cfg, "name": name, "letter": li, "tiles": tiles, "ok": types.size() > 0, "gold_count": gold_count, "candidate": candidate}
