class_name BoardGenerator
## Builds boards that are guaranteed to be solvable:
## 1. simulate a legal order of removing every tile (always taking an uncovered one),
## 2. assign animals in groups of three along that order,
## 3. replay the order with the real tray rules to confirm it can be won.

const HAND_CAPACITY := 7


## For every tile: which tiles sit on top of it ("above") and which it sits on ("below").
static func cover_lists(pos: Array) -> Dictionary:
	var n := pos.size()
	var above: Array = []
	var below: Array = []
	for i in n:
		above.append([])
		below.append([])
	for i in n:
		for j in n:
			if i != j and covers(pos[j], pos[i]):
				above[i].append(j)
				below[j].append(i)
	return {"above": above, "below": below}


static func covers(top: Vector3i, under: Vector3i) -> bool:
	return top.z > under.z and absi(top.x - under.x) < 2 and absi(top.y - under.y) < 2


static func generate(pos: Array, n_types: int, max_open: int, spread: float, kinds_total: int) -> PackedInt32Array:
	var n := pos.size()
	var cov := cover_lists(pos)
	for attempt in 40:
		# 1. a legal removal order, top-down, random among uncovered tiles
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

		# 2. walk the order, keeping up to max_open triples open at once
		var kinds: Array = range(kinds_total)
		kinds.shuffle()
		kinds = kinds.slice(0, n_types)
		var queue: Array = []
		for t in n / 3:
			queue.append(kinds[t % kinds.size()])
		queue.shuffle()
		var types := PackedInt32Array()
		types.resize(n)
		var open: Array = []  # each entry is [animal, count]
		for i in order:
			var can_start := not queue.is_empty() and open.size() < max_open
			if open.is_empty() or (can_start and randf() < spread):
				# start a triple, preferring an animal that isn't already open
				var qi := 0
				for q in queue.size():
					if not _open_has(open, queue[q]):
						qi = q
						break
				var animal: int = queue[qi]
				queue.remove_at(qi)
				open.append([animal, 1])
				types[i] = animal
			else:
				# finish the oldest open triple most of the time, so its tiles end up far apart
				var oi := 0 if randf() < 0.75 else randi() % open.size()
				var o: Array = open[oi]
				types[i] = o[0]
				o[1] += 1
				if o[1] == 3:
					open.remove_at(oi)

		# 3. replay to verify
		if verify(cov, types, order, HAND_CAPACITY):
			return types
	return PackedInt32Array()


static func _open_has(open: Array, animal: int) -> bool:
	for o in open:
		if o[0] == animal:
			return true
	return false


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
static func build_level(n: int, kinds_total: int) -> Dictionary:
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
	else:
		var pl := LevelData.plan(n)
		var rng := RandomNumberGenerator.new()
		rng.seed = pl["seed"]
		pos = LayoutBuilder.build(pl["shape"], pl["style"], pl["hex"], pl["rot"], pl["flip"], cfg["tiles"], rng, 0.95 if n <= 15 else 0.6)
		name = pl["name"]
	var count := pos.size()
	var n_types := mini(cfg["types"], mini(kinds_total, count / 3))
	var types := generate(pos, n_types, cfg["open"], cfg["spread"], kinds_total)
	var tiles: Array = []
	for i in count:
		tiles.append({"id": i, "pos": pos[i], "type": types[i] if types.size() > 0 else 0, "gold": li >= 0 and pos[i].z == 0})
	return {"cfg": cfg, "name": name, "letter": li, "tiles": tiles, "ok": types.size() > 0, "gold_count": gold_count}
