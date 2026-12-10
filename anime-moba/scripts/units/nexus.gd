class_name Nexus
extends Unit
## The base. Destroying it wins the match. It cannot be damaged while the
## tower in front of it still stands (the Arena flips `invulnerable`).


func _ready() -> void:
	is_structure = true
	super()
	add_to_group("nexuses")


func _draw_body() -> void:
	var color := body_color()
	draw_circle(Vector2.ZERO, radius, color.darkened(0.4))
	draw_circle(Vector2.ZERO, radius * 0.65, color)
	if invulnerable:
		draw_arc(Vector2.ZERO, radius + 6.0, 0.0, TAU, 48, Color(1, 1, 1, 0.7), 3.0)
