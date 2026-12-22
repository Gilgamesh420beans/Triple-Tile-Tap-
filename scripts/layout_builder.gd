class_name LayoutBuilder
## Turns a silhouette into a stack of tile layers.
##
## Grid convention (same as the Unity TileModel.gridPos): a tile is 2 units wide/tall.
## Tiles in one layer never overlap.
##
## Every layer sits on the one below in one of exactly two ways:
##  DIRECT    - on the same grid spots: each tile hides the tile under it
##              (only a thin edge of the lower tile shows below it)
##  STAGGERED - shifted by exactly half a tile right and down: each tile
##              sits across the corners of up to four tiles below
## So any two overlapping tiles are either exactly on top of each other or
## exactly half a tile apart both ways; nothing overlaps by odd amounts.
## (tests/test_runner.gd checks this for all 1000 levels.)
##
## How each new layer is made from the one below:
##  half    - STAGGERED, across the gaps (classic pyramid)
##  erode   - DIRECT, on the inner tiles (hides them completely)
##  rim     - DIRECT, on the edge tiles (builds walls)
##  copy    - DIRECT, on every tile (a full second storey)
##  scatter - STAGGERED, only some places filled
##  peak    - STAGGERED, only where all four tiles below exist: a true pyramid
##            that narrows to one tile (or a short ridge) on top. Summit boards
##            start with very few tiles free and the order you free them matters.
const STYLES := {
	"Pyramid": ["half"],
	"Stacked": ["erode"],
	"Terraced": ["half", "erode"],
	"Towers": ["copy", "half", "erode"],
	"Walls": ["rim", "half", "rim", "erode"],
	"Scattered": ["scatter", "half", "scatter"],
	"Layer cake": ["copy", "erode", "half"],
	"Summit": ["peak"],
}


## Styles dealt at random (Summit is chosen by difficulty in LevelData.plan).
static func style_names() -> Array:
	var out: Array = STYLES.keys()
	out.erase("Summit")
	return out


## Returns Array[Vector3i].
## Uses the biggest grid whose silhouette leaves room for layers on top (sharper shapes),
## stacks layers in the chosen style, then adds whole extra storeys of the silhouette
## if a thin shape (spiral, lattice, paw...) still needs more tiles.
## roof: cap the board with a pyramid (off for the tutorial levels).
static func build(shape: String, style: String, hex: bool, rot: int, flip: bool, target: int, rng: RandomNumberGenerator, flat := 0.6, roof := true) -> Array:
	var info: Array = Shapes.INFO[shape]
	var aspect: float = info[1]
	if rot % 2 == 1:
		aspect = 1.0 / aspect
	if style == "Summit":
		var sm := _summit(shape, aspect, int(info[2]), rot, flip, target, rng)
		if not sm.is_empty():
			return sm
		style = "Pyramid"  # thin shapes (spiral, lattice...) can't form a summit
	var chosen: Array = []
	for w in range(int(info[2]), 9):
		var h := clampi(int(round(w * aspect)), 3, 11)
		var b := _base(shape, w, h, hex, rot, flip)
		if chosen.is_empty() or b.size() <= maxf(target * flat, 12.0):
			chosen = b
	var fill := 0.8 if roof else 1.0  # leave room for the roof's tiles
	var layers := _stack(chosen, style, hex, int(target * fill), rng)
	var storeys := 0
	while _count(layers) < target * fill and storeys < 8:
		storeys += 1
		layers.append(chosen.duplicate())
		if _count(layers) < target * fill:
			var cap_layer := _next(chosen, "half", hex, rng)
			if cap_layer.size() >= 3:
				layers.append(cap_layer)
	# a roof: pyramid layers on top until it comes to a point, so only a few
	# tiles are free at the start. Extra tiles are then taken off the bottom.
	while roof:
		var top := _next(layers[-1], "peak", hex, rng)
		if top.is_empty():
			break
		layers.append(top)
	return _trim(layers, target, rng, roof)


## A pyramid built all the way to its top. Below the top, every tile has a
## tile resting on it, so at the start only the top tile (or a short ridge, or
## one per peak) is free, and the order you open it up matters a lot.
## Tries silhouettes of different sizes and keeps the one whose pyramid is
## closest to the target size; any extra tiles come off the bottom corners.
static func _summit(shape: String, aspect: float, min_w: int, rot: int, flip: bool, target: int, rng: RandomNumberGenerator) -> Array:
	var best: Array = []
	var best_d := 1 << 30
	for w in range(min_w, 14):
		for dh in [-2, -1, 0, 1, 2]:
			var h := clampi(int(round(w * aspect)) + dh, 3, 16)
			var layers := _pyramid(_base(shape, w, h, false, rot, flip), rng)
			var c := _count(layers)
			if layers.size() < 4 or c < target or c > target * 1.5 or not _fits_phone(layers[0]):
				continue
			# a small top matters most (ideally one tile), then a close size
			var d: int = layers[-1].size() * 12 + (c - target)
			if d < best_d:
				best_d = d
				best = layers
	if best.is_empty():
		return []
	# take extra tiles off the bottom layer, those with the fewest tiles on them first
	var total := _count(best)
	var goal := mini(target, int(total / 3) * 3)
	var base: Array = best[0].duplicate()
	var load := {}
	for p in base:
		var k := 0
		for q in best[1]:
			if absi(q.x - p.x) < 2 and absi(q.y - p.y) < 2:
				k += 1
		load[p] = k + rng.randf() * 0.5
	base.sort_custom(func(a, b): return load[a] < load[b])
	best[0] = base.slice(mini(total - goal, base.size() / 2))
	var out: Array = []
	for z in best.size():
		for p in best[z]:
			out.append(Vector3i(p.x, p.y, z))
	while out.size() % 3 != 0 or out.size() > goal:
		out.remove_at(0)
	return out


## At most 10 tiles across and 13 down, so tiles stay a good size on a phone.
static func _fits_phone(base: Array) -> bool:
	if base.is_empty():
		return false
	var x0 := 1 << 20
	var x1 := -x0
	var y0 := x0
	var y1 := -x0
	for p in base:
		x0 = mini(x0, p.x)
		x1 = maxi(x1, p.x)
		y0 = mini(y0, p.y)
		y1 = maxi(y1, p.y)
	return (x1 - x0) / 2 + 1 <= 10 and (y1 - y0) / 2 + 1 <= 13


## Peak layers to the top, then every tile below the top that nothing rests on
## is removed (it holds nothing up, and would be free from the start).
static func _pyramid(base: Array, rng: RandomNumberGenerator) -> Array:
	var layers: Array = [base]
	while true:
		var nxt := _next(layers[-1], "peak", false, rng)
		if nxt.is_empty():
			break
		layers.append(nxt)
	for z in range(layers.size() - 2, -1, -1):
		var keep: Array = []
		for p in layers[z]:
			for q in layers[z + 1]:
				if absi(q.x - p.x) < 2 and absi(q.y - p.y) < 2:
					keep.append(p)
					break
		layers[z] = keep
	return layers


## Very hard boards. Rows of tiles where each tile overlaps the next one
## (staggered, like falling dominoes), so only one tile per row is free, plus
## a "spine" down one side whose tiles cover the start of every row. At the
## start only the top of the spine is free; each row opens as the spine is
## dug down. You see three quarters of every tile, but at any moment only a
## handful can be taken, so the order matters at almost every step.
## rows: 5-6. length: tiles in a row (13-17). mirror: spine on the right.
## flip: spine starts at the bottom.
static func cascade(rows: int, length: int, mirror: bool, flip: bool, rng: RandomNumberGenerator) -> Array:
	var pos: Array = []
	# rows are 4 units apart so each row's first tile sits exactly half a tile
	# from the spine tiles over it (a clean stagger, never a sideways half-overlap)
	var spine := 4 * rows - 1
	var top := length - 1  # z of the first tile of each row
	for j in spine:
		pos.append(Vector3i(-1 - (j % 2), j - 1, top + spine - j))
	for r in rows:
		var l := length - rng.randi_range(0, 2)  # slightly ragged right edge
		for k in l:
			pos.append(Vector3i(k, 4 * r + (k % 2), top - k))
	# take tiles off row ends (the deepest tiles) until it divides by 3
	while pos.size() % 3 != 0:
		var deepest := 0
		for i in pos.size():
			if pos[i].z < pos[deepest].z:
				deepest = i
		pos.remove_at(deepest)
	var ymax := 0
	for p in pos:
		ymax = maxi(ymax, p.y)
	var out: Array = []
	for p in pos:
		out.append(Vector3i(-p.x if mirror else p.x, ymax - p.y if flip else p.y, p.z))
	return out


static func _base(shape: String, w: int, h: int, hex: bool, rot: int, flip: bool) -> Array:
	var out: Array = []
	for j in h:
		var shift := 1 if hex and j % 2 == 1 else 0
		for i in w:
			if hex and shift == 1 and i == w - 1:
				continue
			var nx := ((i + 0.5 + shift * 0.5) / w) * 2.0 - 1.0
			var ny := ((j + 0.5) / h) * 2.0 - 1.0
			if flip:
				nx = -nx
			for k in rot:
				var t := nx
				nx = -ny
				ny = t
			if shape == "lattice" and (i + j) % 2 == 1:
				continue
			if Shapes.inside(shape, nx, ny):
				out.append(Vector2i(i * 2 + shift, j * 2))
	return out


static func _stack(base: Array, style: String, hex: bool, target: int, rng: RandomNumberGenerator) -> Array:
	var ops: Array = STYLES[style]
	var layers: Array = [base]
	var total := base.size()
	var z := 1
	var copies := 0
	while total < target and z < 8:
		var op: String = ops[(z - 1) % ops.size()]
		if op == "copy":
			copies += 1
			if copies > 2:
				op = "half"
		var nxt := _next(layers[-1], op, hex, rng)
		if nxt.size() < 3 and op != "half":
			nxt = _next(layers[-1], "half", hex, rng)
		if nxt.size() < 3:
			break
		layers.append(nxt)
		total += nxt.size()
		z += 1
	return layers


static func _next(prev: Array, op: String, hex: bool, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	match op:
		"peak":
			var have := {}
			for p in prev:
				have[p] = true
			for p in prev:
				if have.has(p + Vector2i(2, 0)) and have.has(p + Vector2i(0, 2)) and have.has(p + Vector2i(2, 2)):
					out.append(p + Vector2i(1, 1))
		"half", "scatter":
			var seen := {}
			for p in prev:
				var c: Vector2i = p + Vector2i(1, 1)
				if seen.has(c):
					continue
				seen[c] = true
				var support := 0
				for q in prev:
					if absi(q.x - c.x) < 2 and absi(q.y - c.y) < 2:
						support += 1
				if support >= 2 and (op == "half" or rng.randf() < 0.6):
					out.append(c)
		"erode", "rim":
			var need := 5 if hex else 4
			for p in prev:
				var n := 0
				for q in prev:
					if q != p and absi(q.x - p.x) <= 2 and absi(q.y - p.y) <= 2 and (absi(q.x - p.x) + absi(q.y - p.y)) <= 3:
						n += 1
				var interior := n >= need
				if interior == (op == "erode"):
					out.append(p)
		"copy":
			out = prev.duplicate()
	return out


static func _count(layers: Array) -> int:
	var n := 0
	for l in layers:
		n += l.size()
	return n


## Flatten to Vector3i, removing tiles until the count is right. Tiles come off
## the BOTTOM: first the ones with nothing resting on them (bare edges), so the
## roof stays whole and fewer tiles are free at the start.
## from_bottom false: take tiles off the top layers instead (letter levels,
## whose bottom layer is the hidden letter, and boards without a roof).
static func _trim(layers: Array, target: int, rng: RandomNumberGenerator, from_bottom := true) -> Array:
	var total := _count(layers)
	var goal := mini(target, int(total / 3) * 3)
	var excess := total - goal
	if not from_bottom:
		var zt := layers.size() - 1
		while excess > 0 and zt >= 0:
			var l: Array = layers[zt].duplicate()
			for i in range(l.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var t = l[i]
				l[i] = l[j]
				l[j] = t
			var take := mini(excess, l.size() if zt > 0 else excess)
			layers[zt] = l.slice(take)
			excess -= take
			zt -= 1
	var z := 0
	while excess > 0 and z < layers.size():
		var l: Array = layers[z].duplicate()
		var load := {}
		for p in l:
			var k := 0.0
			if z + 1 < layers.size():
				for q in layers[z + 1]:
					if absi(q.x - p.x) < 2 and absi(q.y - p.y) < 2:
						k += 1.0
			load[p] = k + rng.randf() * 0.5  # the level's own random generator
		l.sort_custom(func(a, b): return load[a] < load[b])
		# leave at least half of each layer, so the shape stays recognisable
		var take := mini(excess, l.size() / 2)
		layers[z] = l.slice(take)
		excess -= take
		z += 1
	var out: Array = []
	for zz in layers.size():
		for p in layers[zz]:
			out.append(Vector3i(p.x, p.y, zz))
	while out.size() % 3 != 0 or out.size() > goal:
		out.remove_at(0)
	return out


# ------------------------------------------------------------ letter levels

## A 7 x 9 block. The bottom layer is the letter itself (gold tiles); the block
## on top hides it, and it appears as you dig down.
static func build_letter(ch: String, target: int, rng: RandomNumberGenerator) -> Dictionary:
	var letter: Array = []
	for c in Shapes.glyph_cells(ch):
		letter.append(Vector2i(c.x * 2, c.y * 2))
	var cover: Array = []      # sits across the gaps, so every letter tile is covered
	for j in 8:
		for i in 6:
			cover.append(Vector2i(i * 2 + 1, j * 2 + 1))
	var lid: Array = []        # the full block on top
	for j in 9:
		for i in 7:
			lid.append(Vector2i(i * 2, j * 2))
	var layers: Array = [letter, cover, lid]
	var extra_ok := target - (letter.size() + cover.size() + lid.size())
	if extra_ok > 0:
		var crown: Array = []
		for j in 7:
			for i in 5:
				crown.append(Vector2i(i * 2 + 2, j * 2 + 2))
		layers.append(crown)
	var tiles := _trim(layers, target, rng, false)
	return {"tiles": tiles, "letter_count": letter.size()}
