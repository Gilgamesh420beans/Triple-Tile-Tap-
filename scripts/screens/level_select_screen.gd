extends Control
## Level grid, 100 levels per page. Levels unlock one at a time.
## Gold buttons are the hidden-letter levels (100–108).

const PER_PAGE := 100

var main: Node
var _page := 0
var _grid: GridContainer
var _range_label: Label
var _scroll: ScrollContainer


func _ready() -> void:
	_page = (Settings.next_level() - 1) / PER_PAGE
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(col)

	var bar := HBoxContainer.new()
	var back := UI.button("‹", false, func(): main.show_menu())
	back.custom_minimum_size = Vector2(88, 88)
	bar.add_child(back)
	var t := UI.label("New Game+" if Settings.ngp_mode else "Levels", 48, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(t)
	col.add_child(bar)

	var pager := HBoxContainer.new()
	var prev := UI.button("‹ Prev", false, func(): _turn(-1))
	prev.custom_minimum_size = Vector2(170, 76)
	_range_label = UI.label("", 30, true)
	_range_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_range_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nxt := UI.button("Next ›", false, func(): _turn(1))
	nxt.custom_minimum_size = Vector2(170, 76)
	pager.add_child(prev)
	pager.add_child(_range_label)
	pager.add_child(nxt)
	col.add_child(pager)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	center.add_child(_grid)
	_fill()


func _turn(d: int) -> void:
	_page = clampi(_page + d, 0, LevelData.LEVEL_COUNT / PER_PAGE - 1)
	_fill()
	_scroll.scroll_vertical = 0


func _fill() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var first := _page * PER_PAGE + 1
	var last := first + PER_PAGE - 1
	_range_label.text = "%d – %d" % [first, last]
	var best := Settings.best()
	for n in range(first, last + 1):
		var b := Button.new()
		var li := Shapes.letter_index(n)
		b.text = str(n)
		b.custom_minimum_size = Vector2(112, 112)
		b.disabled = n > Settings.unlocked_up_to()
		var bg := UI.TILE
		if li >= 0:
			bg = Color("ffd75e")
			if n <= best:
				if Shapes.MESSAGE[li] == "♥":
					b.text = "%d\n " % n
					var h := HeartIcon.make(30, Color("e8445a"))
					h.position = Vector2(41, 62)
					h.size = Vector2(30, 30)
					b.add_child(h)
				else:
					b.text = "%d\n%s" % [n, Shapes.MESSAGE[li]]
		elif n <= best:
			bg = Color("ffe9b0")
		elif LevelData.tier_name(n) == "Very hard":
			bg = Color("f7b8a8")
		elif LevelData.tier_name(n) == "Hard":
			bg = Color("ffd9cc")
		b.add_theme_stylebox_override("normal", UI.box(bg, UI.TILE_EDGE, 20, 6))
		b.add_theme_font_size_override("font_size", 28)
		var level := n
		b.pressed.connect(func():
			Sfx.play("tap")
			main.start_level(level))
		_grid.add_child(b)
