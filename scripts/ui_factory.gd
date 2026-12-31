class_name UIFactory
extends RefCounted

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", Color(0.88, 0.89, 0.88))
	theme.set_color("font_color", "Button", Color(0.92, 0.92, 0.9))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.75, 0.35))
	theme.set_color("font_pressed_color", "Button", Color(1.0, 0.65, 0.25))
	theme.set_stylebox("normal", "Button", style_box(Color(0.11, 0.12, 0.13, 0.96), Color(0.35, 0.37, 0.38)))
	theme.set_stylebox("hover", "Button", style_box(Color(0.17, 0.18, 0.18, 0.98), Color(0.85, 0.52, 0.22)))
	theme.set_stylebox("pressed", "Button", style_box(Color(0.25, 0.18, 0.1, 1.0), Color(1.0, 0.6, 0.25)))
	theme.set_stylebox("disabled", "Button", style_box(Color(0.09, 0.09, 0.1, 0.8), Color(0.22, 0.22, 0.23)))
	theme.set_stylebox("panel", "PanelContainer", style_box(Color(0.07, 0.08, 0.09, 0.96), Color(0.32, 0.34, 0.35)))
	return theme

static func style_box(background: Color, border: Color, border_width: int = 1, radius: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

static func label(text: String, font_size: int = 20, color: Color = Color(0.88, 0.89, 0.88)) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

static func button(text: String, min_size: Vector2 = Vector2(300, 60)) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = min_size
	node.size = min_size
	node.add_theme_font_size_override("font_size", 20)
	return node

static func panel(background: Color = Color(0.07, 0.08, 0.09, 0.96)) -> PanelContainer:
	var node := PanelContainer.new()
	var style := style_box(background, Color(0.32, 0.34, 0.35))
	node.add_theme_stylebox_override("panel", style)
	return node

static func vbox(separation: int = 10) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	return node

static func hbox(separation: int = 10) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	return node

static func full_rect(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func place(node: Control, point: Vector2, node_size: Vector2) -> void:
	node.position = point
	node.size = node_size
