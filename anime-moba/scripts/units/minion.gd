class_name Minion
extends Unit
## Walks down the lane and fights whatever enemy comes close first.

@export var aggro_range := 280.0
## Drawn as a diamond instead of a circle. Purely cosmetic.
@export var ranged_look := false

## Vertical slot inside the lane so a wave walks in formation.
var lane_offset := 0.0
var target: Unit


func _ready() -> void:
	super()
	add_to_group("minions")


func _tick(delta: float) -> void:
	if not _keep_target():
		target = nearest_of(enemies_near(global_position, aggro_range))
	if target == null:
		var goal := Vector2(Lane.nexus(Teams.enemy_of(team)).x, Lane.CENTER_Y + lane_offset)
		step_toward(goal, delta)
	elif in_attack_range(target):
		try_attack(target)
	else:
		step_toward(target.global_position, delta)


func _keep_target() -> bool:
	if Unit.is_valid_target(target) and distance_to_unit(target) <= aggro_range * 1.2:
		return true
	target = null
	return false


func _draw_body() -> void:
	if ranged_look:
		var r := radius
		var points := PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
		draw_colored_polygon(points, body_color())
	else:
		draw_circle(Vector2.ZERO, radius, body_color())
	draw_circle(Vector2.ZERO, radius * 0.35, Color(0, 0, 0, 0.35))
