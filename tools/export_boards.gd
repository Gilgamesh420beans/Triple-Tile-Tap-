extends SceneTree
## Development tool: writes candidate boards for tools/solver.
##   godot --headless --script res://tools/export_boards.gd -- OUT FIRST LAST CANDIDATES [TIER]
## Writes every level from FIRST to LAST (only those of TIER, if given), with
## candidates 0..CANDIDATES-1 each, in the format tools/solver.c reads.


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := FileAccess.open(a[0], FileAccess.WRITE)
	var first := int(a[1])
	var last := int(a[2])
	var cands := int(a[3])
	var only: String = a[4] if a.size() > 4 else ""
	for n in range(first, last + 1):
		if only != "" and LevelData.tier(n) != only:
			continue
		for c in cands:
			var lv := BoardGenerator.build_level(n, Animals.pool_size(), BoardGenerator.HAND_CAPACITY, c)
			if not lv["ok"]:
				continue
			var pos: Array = []
			var types: PackedStringArray = []
			for t in lv["tiles"]:
				pos.append(t["pos"])
				types.append(str(t["type"]))
			var cov := BoardGenerator.cover_lists(pos)
			out.store_line("BOARD %d %d %d %d" % [n, c, pos.size(), BoardGenerator.HAND_CAPACITY])
			out.store_line(" ".join(types))
			for i in pos.size():
				var ab: PackedStringArray = [str(cov["above"][i].size())]
				for j in cov["above"][i]:
					ab.append(str(j))
				out.store_line(" ".join(ab))
	out.close()
	quit(0)
