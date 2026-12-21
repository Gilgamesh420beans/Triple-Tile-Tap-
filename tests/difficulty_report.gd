extends SceneTree
## Prints how hard levels are, without opening the game:
##   godot --headless --path . --script res://tests/difficulty_report.gd
## For a sample of levels: layers, tiles, how many animals can be matched
## straight away from the top layer, and how often a simple greedy bot wins
## with a 5-slot tray (lower = harder; a person who plans ahead does better).

const TRIES := 6
const CAP := 5


func _init() -> void:
	var levels := [1, 2, 3, 5, 10, 15, 20, 40, 60, 80, 100, 104, 108, 150, 200, 300, 400, 500, 600, 700, 800, 900, 1000]
	var bands := {}
	print("level | tier   | tiles | layers | matchable at start | bot wins /%d" % TRIES)
	for n in levels:
		var wins := 0
		var lv := {}
		var free_start := 0.0
		for t in TRIES:
			lv = BoardGenerator.build_level(n, Animals.pool_size())
			free_start += _matchable_at_start(lv["tiles"])
			if _bot(lv["tiles"], CAP):
				wins += 1
		var zmax := 0
		for t in lv["tiles"]:
			zmax = maxi(zmax, t["pos"].z)
		print("%5d | %-6s | %5d | %6d | %18.1f | %d" % [n, lv["cfg"]["tier"], lv["tiles"].size(), zmax + 1, free_start / TRIES, wins])
	# averages over every 5th level, in bands of 100
	print("\nlevels    | avg layers | avg tiles | free at start | random-player wins | bot win rate")
	for band in 10:
		var lay := 0.0
		var fr := 0.0
		var tl := 0.0
		var fs := 0.0
		var rr := 0.0
		var w := 0
		var c := 0
		for n in range(band * 100 + 1, band * 100 + 101, 5):
			for t in 2:
				var lv := BoardGenerator.build_level(n, Animals.pool_size())
				var zmax := 0
				for tt in lv["tiles"]:
					zmax = maxi(zmax, tt["pos"].z)
				lay += zmax + 1
				fr += _matchable_at_start(lv["tiles"])
				tl += lv["tiles"].size()
				var pos: Array = []
				var types := PackedInt32Array()
				for tt in lv["tiles"]:
					pos.append(tt["pos"])
					types.append(tt["type"])
				var cov := BoardGenerator.cover_lists(pos)
				for i in pos.size():
					if cov["above"][i].is_empty():
						fs += 1
				rr += BoardGenerator.win_rate(cov, types, CAP, 20)
				w += 1 if _bot(lv["tiles"], CAP) else 0
				c += 1
		print("%4d-%-4d | %10.1f | %9.0f | %13.1f | %17d%% | %3d%%" % [band * 100 + 1, band * 100 + 100, lay / c, tl / c, fs / c, int(100 * rr / c), 100 * w / c])
	quit(0)


static func _matchable_at_start(tiles: Array) -> int:
	var pos: Array = []
	for t in tiles:
		pos.append(t["pos"])
	var cov := BoardGenerator.cover_lists(pos)
	var cnt := {}
	for i in tiles.size():
		if cov["above"][i].is_empty():
			cnt[tiles[i]["type"]] = cnt.get(tiles[i]["type"], 0) + 1
	var m := 0
	for a in cnt:
		if cnt[a] >= 3:
			m += 1
	return m


## Greedy player: finish a triple if it can, otherwise take the uncovered tile
## that best matches the tray and the other uncovered tiles.
static func _bot(tiles: Array, cap: int) -> bool:
	var pos: Array = []
	for t in tiles:
		pos.append(t["pos"])
	var cov := BoardGenerator.cover_lists(pos)
	var n := tiles.size()
	var block := PackedInt32Array()
	block.resize(n)
	var rem := {}
	for i in n:
		block[i] = cov["above"][i].size()
		rem[i] = true
	var hand := {}
	var size := 0
	while not rem.is_empty():
		var cnt := {}
		var free: Array = []
		for i in rem:
			if block[i] == 0:
				free.append(i)
				cnt[tiles[i]["type"]] = cnt.get(tiles[i]["type"], 0) + 1
		var best := -1
		var bs := -1.0
		for i in free:
			var a: int = tiles[i]["type"]
			var h: int = hand.get(a, 0)
			var s: float = (100.0 if h + cnt[a] >= 3 else 0.0) + h * 20.0 + cnt[a] * 5.0 + cov["below"][i].size() * 0.5 + randf()
			if s > bs:
				bs = s
				best = i
		rem.erase(best)
		for b in cov["below"][best]:
			block[b] -= 1
		var a: int = tiles[best]["type"]
		hand[a] = hand.get(a, 0) + 1
		size += 1
		if hand[a] == 3:
			hand[a] = 0
			size -= 3
		if size >= cap:
			return false
	return true
