class_name Shapes
## Board silhouettes. Each shape is a test "is this point inside?" on a square
## from (-1, -1) top-left to (1, 1) bottom-right (y points down).
## The layout builder samples it at every tile cell.

## name: [display name, height/width ratio, min columns, grid ("square", "hex" or "any"), upright]
## upright shapes are never rotated (a heart or a tree should stay the right way up).
const INFO := {
	"heart": ["Heart", 0.95, 4, "any", true],
	"snowflake": ["Snowflake", 1.0, 7, "hex", false],
	"spiral": ["Spiral", 1.0, 7, "square", false],
	"star": ["Star", 1.0, 6, "any", true],
	"flower": ["Flower", 1.0, 5, "any", false],
	"ring": ["Ring", 1.0, 6, "any", false],
	"diamond": ["Diamond", 1.15, 4, "any", false],
	"plus": ["Plus", 1.0, 5, "square", false],
	"xcross": ["Kiss", 1.0, 6, "square", false],
	"butterfly": ["Butterfly", 0.9, 6, "any", true],
	"smiley": ["Smiley", 1.0, 7, "square", true],
	"moon": ["Moon", 1.0, 6, "any", false],
	"tree": ["Pine tree", 1.35, 5, "any", true],
	"house": ["Cottage", 1.1, 5, "square", true],
	"arrow": ["Arrow", 1.25, 5, "square", false],
	"hourglass": ["Hourglass", 1.2, 5, "any", false],
	"mushroom": ["Mushroom", 1.0, 6, "any", true],
	"paw": ["Paw print", 1.0, 6, "any", true],
	"cat": ["Kitty", 1.0, 6, "any", true],
	"fish": ["Fish", 0.7, 7, "any", false],
	"clover": ["Lucky clover", 1.0, 6, "any", true],
	"waves": ["Waves", 1.0, 7, "square", false],
	"kite": ["Kite", 1.3, 5, "any", true],
	"lattice": ["Lattice", 1.0, 6, "square", false],
	"shield": ["Shield", 1.15, 5, "square", true],
	"honeycomb": ["Honeycomb", 1.0, 5, "hex", false],
	"rainbow": ["Rainbow", 0.7, 7, "any", true],
	"crown": ["Crown", 0.85, 6, "square", true],
	"sun": ["Sunshine", 1.0, 7, "any", false],
	"raindrop": ["Raindrop", 1.25, 5, "any", true],
	"twinhearts": ["Two hearts", 1.0, 7, "any", true],
	"frame": ["Picture frame", 1.0, 6, "square", false],
	"bowtie": ["Bow", 0.75, 6, "any", false],
	"teacup": ["Teacup", 0.9, 7, "square", true],
}

## Gentle shapes for the first levels
const STARTERS := ["heart", "diamond", "flower", "honeycomb", "star", "clover", "cat", "butterfly", "mushroom", "paw", "tree", "house"]


static func names() -> Array:
	return INFO.keys()


static func display_name(s: String) -> String:
	return INFO[s][0]


static func _d(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


static func inside(s: String, x: float, y: float) -> bool:
	var r := _d(x, y)
	var th := atan2(-y, x)  # maths angle, 0 = right, PI/2 = up
	match s:
		"heart":
			var X := x * 1.25
			var Y := -y * 1.25 + 0.2
			var a := X * X + Y * Y - 1.0
			return a * a * a - X * X * Y * Y * Y <= 0.0
		"snowflake":
			var seg := PI / 3.0
			var d := fposmod(th + PI / 2.0, seg) - seg / 2.0
			var perp := absf(r * sin(d))
			var along := r * cos(d)
			if r < 0.3:
				return true
			if r < 1.0 and perp < 0.16:
				return true
			return along > 0.42 and along < 0.86 and perp < minf(0.42, (along - 0.42) * 1.0 + 0.12)
		"spiral":
			var t := fposmod(th, TAU)
			var b := 0.95 / (TAU * 1.7)
			if r < 0.16:
				return true
			for k in 3:
				if absf(r - (t + TAU * k) * b) < 0.12 and r < 1.02:
					return true
			return false
		"star":
			var seg5 := TAU / 5.0
			var a5 := absf(fposmod(th - PI / 2.0 + seg5 / 2.0, seg5) - seg5 / 2.0)
			return r <= lerpf(1.02, 0.45, a5 / (seg5 / 2.0))
		"flower":
			var seg6 := TAU / 6.0
			var a6 := fposmod(th, seg6) - seg6 / 2.0
			return r < 0.32 or r <= 0.38 + 0.66 * pow(cos(a6 * 3.0), 0.7)
		"ring":
			return r > 0.42 and r < 1.02
		"diamond":
			return absf(x) + absf(y) <= 1.05
		"plus":
			return (absf(x) < 0.36 or absf(y) < 0.36) and maxf(absf(x), absf(y)) < 1.0
		"xcross":
			return absf(absf(x) - absf(y)) < 0.4 and maxf(absf(x), absf(y)) < 1.0
		"butterfly":
			if absf(x) < 0.13 and absf(y) < 0.8:
				return true
			var ax := absf(x)
			return _d(ax - 0.5, y + 0.28) < 0.5 or _d(ax - 0.42, y - 0.5) < 0.36
		"smiley":
			if r >= 1.02:
				return false
			if _d(absf(x) - 0.38, y + 0.3) < 0.17:
				return false
			if r > 0.42 and r < 0.68 and y > 0.2 and absf(x) < 0.62:
				return false
			return true
		"moon":
			return r < 1.02 and _d(x - 0.45, y + 0.12) > 0.78
		"tree":
			if y > 0.62:
				return absf(x) < 0.2 and y < 1.0
			var t3 := clampf((y + 1.0) / 1.62, 0.0, 0.999) * 3.0
			var k := floorf(t3)
			return absf(x) < 0.18 + 0.2 * k + (t3 - k) * 0.45
		"house":
			if y < -0.05:
				return absf(x) < (y + 1.0) * 0.95
			return absf(x) < 0.74 and y < 1.0 and not (absf(x) < 0.2 and y > 0.42)
		"arrow":
			if y < 0.05:
				return absf(x) < (y + 1.05) * 0.95
			return absf(x) < 0.32 and y < 1.0
		"hourglass":
			return absf(y) < 0.98 and absf(x) <= absf(y) * 0.85 + 0.18
		"mushroom":
			if y < 0.1:
				return x * x + pow((y - 0.1) / 1.0, 2) < 1.0
			return absf(x) < 0.34 and y < 1.0
		"paw":
			if pow(x / 0.56, 2) + pow((y - 0.38) / 0.46, 2) < 1.0:
				return true
			for c in [Vector2(-0.64, -0.18), Vector2(-0.25, -0.62), Vector2(0.25, -0.62), Vector2(0.64, -0.18)]:
				if _d(x - c.x, y - c.y) < 0.24:
					return true
			return false
		"cat":
			if _d(x, y - 0.18) < 0.8:
				return true
			return y < -0.3 and y > -1.0 and absf(absf(x) - 0.52) < (y + 1.0) * 0.42
		"fish":
			if pow((x + 0.18) / 0.72, 2) + pow(y / 0.58, 2) < 1.0:
				return true
			return x > 0.42 and x < 1.02 and absf(y) < (x - 0.42) * 1.5
		"clover":
			for c in [Vector2(-0.44, -0.1), Vector2(0.44, -0.1), Vector2(0, -0.52), Vector2(0, 0.32)]:
				if _d(x - c.x, y - c.y) < 0.42:
					return true
			return false
		"infinity":
			for c in [-0.5, 0.5]:
				var dd := _d(x - c, y * 1.1)
				if dd > 0.16 and dd < 0.52:
					return true
			return false
		"waves":
			for k in [-1, 0, 1]:
				if absf(y - k * 0.64 - 0.22 * sin(x * PI * 1.4)) < 0.2:
					return true
			return false
		"kite":
			var v := (-(y + 0.3)) / 0.7 if y < -0.3 else (y + 0.3) / 1.3
			return absf(x) / 0.72 + v <= 1.0
		"lattice":
			return r < 1.05
		"shield":
			if y < 0.15:
				return absf(x) < 0.86 and y > -0.96
			return absf(x) < 0.86 * (1.0 - (y - 0.15) / 0.86)
		"honeycomb":
			return r < 1.0
		"rainbow":
			return r > 0.45 and r < 1.02 and y < 0.3
		"crown":
			if y > 0.1:
				return y < 0.9 and absf(x) < 0.92
			for c in [-0.72, 0.0, 0.72]:
				if y > -0.95 and absf(x - c) < (y + 0.95) * 0.34:
					return true
			return false
		"sun":
			return r < 0.5 or (r > 0.62 and r < 1.02 and absf(sin(4.0 * th)) > 0.6)
		"raindrop":
			return _d(x, y - 0.28) < 0.7 or (y < 0.28 and y > -1.0 and absf(x) < (y + 1.0) * 0.56)
		"twinhearts":
			return inside("heart", (x + 0.45) * 2.0, (y + 0.42) * 2.0) or inside("heart", (x - 0.45) * 2.0, (y - 0.42) * 2.0)
		"frame":
			var m := maxf(absf(x), absf(y))
			return m < 1.02 and m > 0.42
		"bowtie":
			return absf(x) < 1.0 and absf(y) <= absf(x) * 0.9 + 0.14
		"bell":
			if y > 0.55:
				return absf(x) < 0.95 and y < 0.85 or _d(x, y - 0.9) < 0.16
			return _d(x, y + 0.1) < 0.65 and y < 0.2 or (y >= -0.2 and absf(x) < 0.55 + (y + 0.2) * 0.55)
		"teacup":
			if y > 0.72:
				return absf(x) < 0.9 and y < 0.95
			if y > -0.55 and absf(x + 0.18) < 0.62 - maxf(0.0, y) * 0.25:
				return true
			var hd := _d(x - 0.62, y + 0.05)
			return hd > 0.12 and hd < 0.34 and x > 0.5
	return false


# ------------------------------------------------------------ THANK YOU ♥

## Levels 100–108 spell THANK YOU and a heart. Each glyph is on a 7 x 9 cell block.
const MESSAGE := ["T", "H", "A", "N", "K", "Y", "O", "U", "♥"]
const FIRST_LETTER_LEVEL := 100

const GLYPHS := {
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "##..#", "#.#.#", "#..##", "#..##", "#...#"],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"♥": [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."],
}


static func letter_index(level: int) -> int:
	var i := level - FIRST_LETTER_LEVEL
	return i if i >= 0 and i < MESSAGE.size() else -1


## Cells of a glyph inside a 7 x 9 block, as [col, row].
static func glyph_cells(ch: String) -> Array:
	var rows: Array = GLYPHS[ch]
	var w: int = rows[0].length()
	var col0 := (7 - w) / 2
	var row0 := (9 - rows.size()) / 2
	var out: Array = []
	for r in rows.size():
		for c in w:
			if rows[r][c] == "#":
				out.append(Vector2i(col0 + c, row0 + r))
	return out
