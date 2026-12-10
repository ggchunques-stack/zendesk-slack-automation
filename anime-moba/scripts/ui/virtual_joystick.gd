class_name VirtualJoystick
extends Control
## Floating joystick: touch anywhere inside this control's rectangle and the
## stick appears under the finger. Read `vector` (length 0..1) every frame.
##
## Touches are handled in _input and tracked by finger index so the joystick
## and the ability buttons work at the same time (Control gui input only
## follows one pointer).

const BASE_RADIUS := 80.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.15

var vector := Vector2.ZERO

var _touch := -1
var _origin := Vector2.ZERO
var _raw := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _touch == -1 and get_global_rect().has_point(event.position):
				_touch = event.index
				_origin = event.position
				_set_raw(Vector2.ZERO)
		elif event.index == _touch:
			_touch = -1
			_set_raw(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == _touch:
		_set_raw((event.position - _origin).limit_length(BASE_RADIUS) / BASE_RADIUS)


func _set_raw(value: Vector2) -> void:
	_raw = value
	vector = value if value.length() >= DEADZONE else Vector2.ZERO
	queue_redraw()


func _rest_position() -> Vector2:
	return Vector2(BASE_RADIUS + 70.0, size.y - BASE_RADIUS - 60.0)


func _draw() -> void:
	var active := _touch != -1
	var base := _origin - global_position if active else _rest_position()
	var alpha := 1.0 if active else 0.55
	draw_circle(base, BASE_RADIUS, Color(1, 1, 1, 0.10 * alpha))
	draw_arc(base, BASE_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.40 * alpha), 2.0)
	draw_circle(base + _raw * BASE_RADIUS, KNOB_RADIUS, Color(1, 1, 1, 0.45 * alpha))
