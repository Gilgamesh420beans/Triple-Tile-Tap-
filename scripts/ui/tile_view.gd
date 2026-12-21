class_name TileView
extends Control
## One tile: a cream rounded block with an animal on it.
## Equivalent of the Unity TileView (visual + click), without game logic.

signal tapped(id: int)

var id := -1
var animal := 0
var gold := false:  # part of a hidden letter (levels 100–108)
	set(v):
		gold = v
		queue_redraw()
var covered := false:
	set(v):
		covered = v
		# blocked tiles are clearly darker than free ones
		modulate = Color(0.5, 0.5, 0.49) if v else Color.WHITE

var _icon: TextureRect


static func make(tile_id: int, animal_index: int) -> TileView:
	var t := TileView.new()
	t.id = tile_id
	t.animal = animal_index
	return t


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_icon = TextureRect.new()
	_icon.texture = Animals.texture(animal)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var lip := _lip()
	var pad := size.x * 0.1
	_icon.position = Vector2(pad, pad)
	_icon.size = Vector2(size.x - pad * 2, size.y - lip - pad * 2)
	pivot_offset = size / 2.0
	queue_redraw()


func _lip() -> float:
	return maxf(3.0, size.y * 0.08)


func _draw() -> void:
	var lip := _lip()
	var r := size.x * 0.18
	# shadow cast down-right onto whatever is underneath (makes overlaps obvious),
	# then the wooden edge, then the face
	var sh := Vector2(size.x * 0.06, lip + size.y * 0.05)
	draw_style_box(_flat(Color(0.12, 0.08, 0.02, 0.32), r), Rect2(sh, size - Vector2(0, lip)))
	draw_style_box(_flat(Color("c48a00") if gold else UI.TILE_EDGE, r), Rect2(Vector2(0, lip), size - Vector2(0, lip)))
	if gold:
		draw_style_box(_flat(Color("ffe9a8"), r, Color("e0a800"), 4), Rect2(Vector2.ZERO, size - Vector2(0, lip)))
	else:
		draw_style_box(_flat(UI.TILE, r, Color("e3cfa6")), Rect2(Vector2.ZERO, size - Vector2(0, lip)))


func _flat(c: Color, r: float, border := Color.TRANSPARENT, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(r))
	s.anti_aliasing = true
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(bw)
	return s


## Taps on the see-through rounded corners go to whatever is underneath.
func _has_point(point: Vector2) -> bool:
	var r := size.x * 0.18
	if point.x < 0.0 or point.y < 0.0 or point.x > size.x or point.y > size.y:
		return false
	var c := Vector2(clampf(point.x, r, size.x - r), clampf(point.y, r, size.y - r))
	return point.distance_squared_to(c) <= r * r


func _gui_input(event: InputEvent) -> void:
	# Touches arrive as mouse events (Godot's "emulate mouse from touch" is on by default).
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(id)
