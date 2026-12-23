extends RefCounted

const Choice := preload("res://game/menu/menu_choice.gd")
const INK := Color("#573e53")
const PINK := 0
const MINT := 1
const LILAC := 2


static func style(button: Button, accent: int, font_size := 17, inset := 0) -> void:
	button.theme_type_variation = &"RaiseButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	var normal := Choice.paper(Choice.FILLS[accent], Choice.BORDERS[accent], 10)
	var active := Choice.paper(Choice.STAMPS[accent], Choice.INK, 10)
	var hover := Choice.paper(normal.bg_color.lightened(0.4), Choice.INK, 10)
	if inset:
		for box in [normal, active, hover]:
			box.content_margin_left = inset
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", active)
	button.add_theme_stylebox_override("hover_pressed", active)
	button.add_theme_stylebox_override("disabled", normal)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)


static func button(parent: Control, caption: String, accent: int, action: Callable, inset := 0) -> Button:
	var control := Button.new()
	control.text = caption
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	style(control, accent, 17, inset)
	control.pressed.connect(action)
	parent.add_child(control)
	return control


static func label(parent: Control, caption: String) -> Label:
	var control := Label.new()
	control.text = caption
	control.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_color_override("font_color", INK)
	parent.add_child(control)
	return control
