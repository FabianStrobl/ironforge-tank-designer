class_name TouchJoystick
extends Control

signal value_changed(value: Vector2)

var value := Vector2.ZERO
var active_touch := -1
var mouse_active := false
var base_color := Color(0.75, 0.78, 0.8)
var knob_color := Color(0.95, 0.55, 0.2)
var opacity := 0.55
var show_base := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180, 180)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			active_touch = event.index
			_update_from_position(event.position)
			accept_event()
		elif event.index == active_touch:
			active_touch = -1
			_set_value(Vector2.ZERO)
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_touch:
		_update_from_position(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_active = event.pressed
		if mouse_active:
			_update_from_position(event.position)
		else:
			_set_value(Vector2.ZERO)
		accept_event()
	elif event is InputEventMouseMotion and mouse_active:
		_update_from_position(event.position)
		accept_event()

func _update_from_position(point: Vector2) -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.34
	var delta := point - center
	if delta.length() > radius:
		delta = delta.normalized() * radius
	_set_value(Vector2(delta.x / radius, -delta.y / radius))

func _set_value(next_value: Vector2) -> void:
	value = next_value.limit_length(1.0)
	value_changed.emit(value)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	if show_base:
		draw_circle(center, radius, _alpha(base_color, opacity * 0.22))
		draw_arc(center, radius, 0.0, TAU, 64, _alpha(base_color, opacity), 2.0, true)
	var knob := center + Vector2(value.x, -value.y) * radius * 0.55
	draw_circle(knob, radius * 0.22, _alpha(knob_color, opacity))

func _alpha(color: Color, alpha: float) -> Color:
	var result := color
	result.a = clampf(alpha, 0.0, 1.0)
	return result
