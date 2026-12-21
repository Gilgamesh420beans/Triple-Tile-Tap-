class_name Overlay
extends Control
## A dimmed full-screen layer with a centred card: used for pause, win, lose and settings.

var box: VBoxContainer


static func make(title: String, message := "") -> Overlay:
	var o := Overlay.new()
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.08, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(center)
	var card := PanelContainer.new()
	var st := UI.box(UI.PANEL, UI.PANEL_EDGE, 36, 8)
	st.content_margin_left = 40
	st.content_margin_right = 40
	st.content_margin_top = 40
	st.content_margin_bottom = 40
	card.add_theme_stylebox_override("panel", st)
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	o.box = VBoxContainer.new()
	card.add_child(o.box)
	var t := UI.label(title, 52, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	o.box.add_child(t)
	if message != "":
		var m := UI.label(message, 28, false, UI.SOFT)
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o.box.add_child(m)
	return o


func add_button(text: String, cb: Callable, primary := false) -> Button:
	var b := UI.button(text, primary, cb)
	box.add_child(b)
	return b


func close() -> void:
	queue_free()
