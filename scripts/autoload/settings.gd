extends Node
## Saved preferences and progress (user://settings.cfg).

signal changed

const PATH := "user://settings.cfg"

var music_on := true
var music_vol := 0.5
var sfx_on := true
var sfx_vol := 0.8
var haptics_on := true

var best_level := 0          # highest level finished in the normal game
var player_name := ""        # printed on the certificate

# New Game+ (unlocked by finishing level 1000)
var ngp_unlocked := false
var ngp_mode := false        # true while playing New Game+
var ngp_best := 0
var ngp_minus_slot := false  # play with one fewer tray slot
var ngp_clears := 0          # how many times New Game+ has been finished

# Boosters and purchases
var slot6_owned := false          # bought the 6th tray slot (one-time purchase, kept forever)
var adfree_year_until := 0.0      # unix time; from the yearly subscription
var adfree_ten_until := 0.0       # unix time; from the 10-year purchase

# Developer mode: every level unlocked, unlimited boosters, no ads, "win now".
# Only exists in the editor and in exports that have the custom feature tag
# "dev_tools" (the "iOS TestFlight (dev)" preset). In the App Store export it
# can't be turned on at all, because Apple doesn't allow hidden features.
# In a dev_tools build, tap the Settings title 7 times to show the switch.
var dev_mode := false
var dev_visible := false

# Developer panel (Godot editor only): "Beginner view" swaps in a brand-new
# player's state so you see exactly what a first-time player sees. Nothing is
# saved while it's on, and your own state comes back when it's turned off.
var beginner_view := false
var _snapshot := {}
const PLAYER_STATE := ["best_level", "player_name", "ngp_unlocked", "ngp_mode", "ngp_best", "ngp_minus_slot",
	"ngp_clears", "slot6_owned", "adfree_year_until", "adfree_ten_until", "dev_mode"]


func _notification(what: int) -> void:
	# iPhone: the app can be closed from the app switcher at any time after it
	# goes to the background, so write anything unsaved right away.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _save_pending:
			save_now()


func _ready() -> void:
	var c := ConfigFile.new()
	var editor := OS.has_feature("editor")
	dev_visible = editor
	dev_mode = editor
	if not dev_allowed():
		dev_visible = false
		dev_mode = false
	if c.load(PATH) != OK:
		return
	music_on = c.get_value("audio", "music_on", music_on)
	music_vol = c.get_value("audio", "music_vol", music_vol)
	sfx_on = c.get_value("audio", "sfx_on", sfx_on)
	sfx_vol = c.get_value("audio", "sfx_vol", sfx_vol)
	haptics_on = c.get_value("audio", "haptics_on", haptics_on)
	best_level = c.get_value("progress", "best_level", 0)
	player_name = c.get_value("progress", "player_name", "")
	ngp_unlocked = c.get_value("ngp", "unlocked", false)
	ngp_mode = c.get_value("ngp", "mode", false)
	ngp_best = c.get_value("ngp", "best", 0)
	ngp_minus_slot = c.get_value("ngp", "minus_slot", false)
	ngp_clears = c.get_value("ngp", "clears", 0)
	adfree_year_until = c.get_value("purchases", "year_until", 0.0)
	adfree_ten_until = c.get_value("purchases", "ten_until", 0.0)
	slot6_owned = c.get_value("purchases", "slot6", false)
	dev_visible = dev_allowed() and (editor or c.get_value("dev", "visible", false))
	dev_mode = dev_visible and c.get_value("dev", "mode", editor)


## Saving is batched: dragging a volume slider calls save() dozens of times a
## second, but the file is written at most once every half second. save_now()
## writes immediately (used when the app goes to the background or closes).
var _save_pending := false


func save() -> void:
	changed.emit()
	if _save_pending:
		return
	_save_pending = true
	get_tree().create_timer(0.5).timeout.connect(save_now)


func save_now() -> void:
	_save_pending = false
	if beginner_view:
		return  # trying things out as a new player: don't touch the real save
	var c := ConfigFile.new()
	c.set_value("audio", "music_on", music_on)
	c.set_value("audio", "music_vol", music_vol)
	c.set_value("audio", "sfx_on", sfx_on)
	c.set_value("audio", "sfx_vol", sfx_vol)
	c.set_value("audio", "haptics_on", haptics_on)
	c.set_value("progress", "best_level", best_level)
	c.set_value("progress", "player_name", player_name)
	c.set_value("ngp", "unlocked", ngp_unlocked)
	c.set_value("ngp", "mode", ngp_mode)
	c.set_value("ngp", "best", ngp_best)
	c.set_value("ngp", "minus_slot", ngp_minus_slot)
	c.set_value("ngp", "clears", ngp_clears)
	c.set_value("purchases", "year_until", adfree_year_until)
	c.set_value("purchases", "ten_until", adfree_ten_until)
	c.set_value("purchases", "slot6", slot6_owned)
	c.set_value("dev", "visible", dev_visible)
	c.set_value("dev", "mode", dev_mode)
	c.save(PATH)


## Highest finished level in the mode being played.
func best() -> int:
	return ngp_best if ngp_mode else best_level


func next_level() -> int:
	return mini(best() + 1, LevelData.LEVEL_COUNT)


## The developer panel only exists when running inside the Godot editor.
static func dev_panel_allowed() -> bool:
	return OS.has_feature("editor")


func set_beginner_view(on: bool) -> void:
	if on == beginner_view:
		return
	if on:
		_snapshot.clear()
		for k in PLAYER_STATE:
			_snapshot[k] = get(k)
		best_level = 0
		player_name = ""
		ngp_unlocked = false
		ngp_mode = false
		ngp_best = 0
		ngp_minus_slot = false
		ngp_clears = 0
		slot6_owned = false
		adfree_year_until = 0.0
		adfree_ten_until = 0.0
		dev_mode = false
		beginner_view = true
		changed.emit()
	else:
		beginner_view = false
		for k in _snapshot:
			set(k, _snapshot[k])
		_snapshot.clear()
		save()


static func dev_allowed() -> bool:
	return OS.has_feature("editor") or OS.has_feature("dev_tools")


## Highest level the player may open (all of them in dev mode).
func unlocked_up_to() -> int:
	return LevelData.LEVEL_COUNT if dev_mode else mini(best() + 1, LevelData.LEVEL_COUNT)


func reset_progress() -> void:
	best_level = 0
	ngp_unlocked = false
	ngp_mode = false
	ngp_best = 0
	ngp_clears = 0
	save()  # purchases are kept: they belong to the player's Apple account


func complete_level(n: int) -> void:
	if ngp_mode:
		ngp_best = maxi(ngp_best, n)
		if n >= LevelData.LEVEL_COUNT:
			ngp_clears += 1
	else:
		best_level = maxi(best_level, n)
		if n >= LevelData.LEVEL_COUNT:
			ngp_unlocked = true
	save()


func start_new_game_plus() -> void:
	ngp_mode = true
	if ngp_best >= LevelData.LEVEL_COUNT:
		ngp_best = 0  # finished it before: go round again
	save()


func buzz(ms: int = 15) -> void:
	if haptics_on:
		Input.vibrate_handheld(ms)
