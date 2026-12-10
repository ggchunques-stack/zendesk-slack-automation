extends Node2D
## Placeholder ground art. Replace with a TileMapLayer or a painted
## background once the layout settles.

const GRASS := Color(0.13, 0.22, 0.17)
const LANE := Color(0.20, 0.31, 0.24)
const PATH := Color(0.42, 0.38, 0.29)
const RIVER := Color(0.25, 0.48, 0.62, 0.45)


func _draw() -> void:
	var top := Lane.CENTER_Y - Lane.HALF_WIDTH
	var height := Lane.HALF_WIDTH * 2.0
	draw_rect(Rect2(-2000.0, -2000.0, Lane.LENGTH + 4000.0, 4720.0), GRASS)
	draw_rect(Rect2(0.0, top, Lane.LENGTH, height), LANE)
	draw_rect(Rect2(0.0, Lane.CENTER_Y - 75.0, Lane.LENGTH, 150.0), PATH)
	draw_rect(Rect2(Lane.LENGTH * 0.5 - 80.0, top, 160.0, height), RIVER)
	draw_line(Vector2(0.0, top), Vector2(Lane.LENGTH, top), Color(0, 0, 0, 0.35), 4.0)
	draw_line(Vector2(0.0, top + height), Vector2(Lane.LENGTH, top + height), Color(0, 0, 0, 0.35), 4.0)
	for team in [Teams.BLUE, Teams.RED]:
		var color := Teams.color(team)
		var fountain := Lane.fountain(team)
		draw_circle(fountain, Lane.FOUNTAIN_RADIUS, Color(color, 0.18))
		draw_arc(fountain, Lane.FOUNTAIN_RADIUS, 0.0, TAU, 64, Color(color, 0.6), 2.0)
