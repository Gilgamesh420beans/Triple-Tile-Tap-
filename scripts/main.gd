extends Control
## Root of the app: draws the meadow background, keeps content inside the
## iPhone safe area, and swaps between the menu, level select and game screens.

var _safe: Control
var _current: Control


func _ready() -> void:
	theme = UI.make_theme()
	_safe = Control.new()
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe)
	resized.connect(_on_resized)
	_on_resized()
	show_menu()


func _on_resized() -> void:
	queue_redraw()
	# Keep UI clear of the notch / Dynamic Island and the home indicator.
	var m := Vector4(24, 24, 24, 24)  # left, top, right, bottom
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var win := Vector2(DisplayServer.window_get_size())
		if win.x > 0 and win.y > 0:
			var k := size / win
			m.x = maxf(24, safe.position.x * k.x)
			m.y = maxf(24, safe.position.y * k.y)
			m.z = maxf(24, (win.x - safe.end.x) * k.x)
			m.w = maxf(24, (win.y - safe.end.y) * k.y)
	_safe.offset_left = m.x
	_safe.offset_top = m.y
	_safe.offset_right = -m.z
	_safe.offset_bottom = -m.w


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h * 0.38), UI.SKY)
	draw_rect(Rect2(0, h * 0.38, w, h * 0.62), UI.GRASS)
	_ellipse(Vector2(w * 0.2, h * 1.0), Vector2(w * 0.65, h * 0.55), UI.GRASS_DARK)
	_ellipse(Vector2(w * 0.95, h * 1.05), Vector2(w * 0.6, h * 0.5), Color(UI.GRASS_DARK, 0.7))


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 64:
		var a := TAU * i / 64.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and _current and _current.has_method("trim_memory"):
		_current.trim_memory()


func _switch(screen: Control) -> void:
	if _current:
		_safe.remove_child(_current)  # leaves the tree now (runs its clean-up), freed at end of frame
		_current.queue_free()
	for c in get_children():
		if c is Overlay:
			c.queue_free()
	_current = screen
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.add_child(screen)


func show_menu() -> void:
	var s := preload("res://scripts/screens/menu_screen.gd").new()
	s.main = self
	_switch(s)


func show_levels() -> void:
	var s := preload("res://scripts/screens/level_select_screen.gd").new()
	s.main = self
	_switch(s)


func start_level(n: int) -> void:
	var s := preload("res://scripts/screens/game_screen.gd").new()
	s.main = self
	s.level = clampi(n, 1, LevelData.LEVEL_COUNT)
	_switch(s)


func show_credits() -> void:
	var s := preload("res://scripts/screens/credits_screen.gd").new()
	s.main = self
	_switch(s)


func open_settings() -> void:
	SettingsPanel.open(self)


## Overlays go on the root so they cover the safe-area margins too.
func add_overlay(o: Overlay) -> void:
	add_child(o)
