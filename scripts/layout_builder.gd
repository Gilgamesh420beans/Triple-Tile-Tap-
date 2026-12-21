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
const STYLES := {
	"Pyramid": ["half"],
	"Stacked": ["erode"],
	"Terraced": ["half", "erode"],
	"Towers": ["copy", "half", "erode"],
	"Walls": ["rim", "half", "rim", "erode"],
	"Scattered": ["scatter", "half", "scatter"],
	"Layer cake": ["copy", "erode", "half"],
}


static func style_names() -> Array:
	return STYLES.keys()


## Returns Array[Vector3i].
## Uses the biggest grid whose silhouette leaves room for layers on top (sharper shapes),
## stacks layers in the chosen style, then adds whole extra storeys of the silhouette
## if a thin shape (spiral, lattice, paw...) still needs more tiles.
static func build(shape: String, style: String, hex: bool, rot: int, flip: bool, target: int, rng: RandomNumberGenerator, flat := 0.6) -> Array:
	var info: Array = Shapes.INFO[shape]
	var aspect: float = info[1]
	if rot % 2 == 1:
		aspect = 1.0 / aspect
	var chosen: Array = []
	for w in range(int(info[2]), 9):
		var h := clampi(int(round(w * aspect)), 3, 11)
		var b := _base(shape, w, h, hex, rot, flip)
		if chosen.is_empty() or b.size() <= maxf(target * flat, 12.0):
			chosen = b
	var layers := _stack(chosen, style, hex, target, rng)
	var storeys := 0
	while _count(layers) < target and storeys < 8:
		storeys += 1
		layers.append(chosen.duplicate())
		if _count(layers) < target:
			var cap_layer := _next(chosen, "half", hex, rng)
			if cap_layer.size() >= 3:
				layers.append(cap_layer)
	return _trim(layers, target, rng)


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


## Flatten to Vector3i and remove tiles from the top layers until the count is right.
static func _trim(layers: Array, target: int, rng: RandomNumberGenerator) -> Array:
	var total := _count(layers)
	var goal := mini(target, int(total / 3) * 3)
	var excess := total - goal
	var z := layers.size() - 1
	while excess > 0 and z >= 0:
		var l: Array = layers[z].duplicate()
		# shuffle with the level's own random generator so levels stay the same
		for i in range(l.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t = l[i]
			l[i] = l[j]
			l[j] = t
		var take := mini(excess, l.size() if z > 0 else excess)
		l = l.slice(take)
		layers[z] = l
		excess -= take
		z -= 1
	var out: Array = []
	for zz in layers.size():
		for p in layers[zz]:
			out.append(Vector3i(p.x, p.y, zz))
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
	var tiles := _trim(layers, target, rng)
	return {"tiles": tiles, "letter_count": letter.size()}
