extends Control

signal joystick_changed(direction: Vector2)

const RADIUS := 78.0
const KNOB_RADIUS := 31.0
var _touching := false
var _knob := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touching = event.pressed
		_update_stick(event.position if event.pressed else size * 0.5)
	elif event is InputEventScreenDrag and _touching:
		_update_stick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_touching = event.pressed
		_update_stick(event.position if event.pressed else size * 0.5)
	elif event is InputEventMouseMotion and _touching:
		_update_stick(event.position)

func _update_stick(point: Vector2) -> void:
	var center := size * 0.5
	var offset := point - center
	if offset.length() > RADIUS:
		offset = offset.normalized() * RADIUS
	_knob = offset
	joystick_changed.emit(Vector2(offset.x / RADIUS, offset.y / RADIUS))
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, RADIUS, Color(0.04, 0.10, 0.08, 0.48))
	draw_arc(center, RADIUS, 0.0, TAU, 64, Color(0.85, 1.0, 0.88, 0.75), 4.0)
	draw_circle(center + _knob, KNOB_RADIUS, Color(0.30, 0.78, 0.43, 0.95))
	draw_arc(center + _knob, KNOB_RADIUS, 0.0, TAU, 48, Color.WHITE, 3.0)
