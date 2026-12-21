class_name Animals
## The tile art. Each entry is one animal type; add or remove files here.
## Images live in res://art/animals (512x512 PNGs with transparency).

const NAMES := [
	"monkey", "chicken", "panda", "cat", "penguin", "koalas", "tiger", "elephants",
	"mouse", "zebra", "sheep", "deer", "squirrel", "crocodile", "turtle", "crab",
	"octopus", "dolphins", "jellyfish", "toucan", "macaw", "butterfly", "caterpillar",
	"dragon-fly", "gallic-rooster", "panda-bear",
]
## The last LOOKALIKES entries are kept out of play by default: gallic-rooster looks
## like chicken and panda-bear looks like panda, which would be confusing on one board.
## Set LOOKALIKES to 0 to use them too.
const LOOKALIKES := 2

static var _tex: Array[Texture2D] = []


## How many animals the generator may pick from.
static func pool_size() -> int:
	return NAMES.size() - LOOKALIKES


static func texture(i: int) -> Texture2D:
	if _tex.is_empty():
		for n in NAMES:
			_tex.append(load("res://art/animals/%s.png" % n))
	return _tex[i]


const _LABELS := {"koalas": "Koala", "elephants": "Elephant", "dolphins": "Dolphin", "dragon-fly": "Dragonfly",
	"gallic-rooster": "Rooster", "panda-bear": "Panda bear"}


static func label(i: int) -> String:
	var n: String = NAMES[i]
	return _LABELS.get(n, n.capitalize())
