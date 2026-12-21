class_name HeartIcon
extends Control
## A drawn heart (the font has no heart symbol).

var color := Color("ff6b81")


static func make(size_px: float, col := Color("ff6b81")) -> HeartIcon:
	var h := HeartIcon.new()
	h.custom_minimum_size = Vector2(size_px, size_px)
	h.color = col
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size / 2.0
	var pts := PackedVector2Array()
	for i in 72:
		var t := TAU * i / 72.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y + 1.5) * (s / 36.0))
	draw_colored_polygon(pts, color)
