class_name AoeZone
extends Node2D
## A circle on the ground that fills up during its delay, then damages every
## enemy inside it. The fill is the telegraph players dodge.

const FADE_TIME := 0.25

var source: Unit
var team: int = Teams.BLUE
var ability: AbilityData
var damage := 0.0

var _elapsed := 0.0
var _detonated := false


static func spawn(from: Unit, point: Vector2, data: AbilityData) -> AoeZone:
	var zone := AoeZone.new()
	zone.source = from
	zone.team = from.team
	zone.ability = data
	zone.damage = data.damage_for(from)
	zone.z_index = -1
	from.get_parent().add_child(zone)
	zone.global_position = point
	return zone


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if not _detonated and _elapsed >= ability.delay:
		_detonated = true
		_detonate()
	if _detonated and _elapsed >= ability.delay + FADE_TIME:
		queue_free()
	queue_redraw()


func _detonate() -> void:
	var attacker: Unit = source if is_instance_valid(source) else null
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or unit.team == team or unit.is_structure:
			continue
		if not Unit.is_valid_target(unit):
			continue
		if global_position.distance_to(unit.global_position) <= ability.radius + unit.radius:
			ability.apply_effects(unit)
			unit.take_damage(damage, attacker)


func _draw() -> void:
	var color := ability.color
	if _detonated:
		var fade := 1.0 - (_elapsed - ability.delay) / FADE_TIME
		draw_circle(Vector2.ZERO, ability.radius, Color(color, 0.55 * fade))
		return
	var charge := 1.0 if ability.delay <= 0.0 else clampf(_elapsed / ability.delay, 0.0, 1.0)
	draw_circle(Vector2.ZERO, ability.radius, Color(color, 0.12))
	draw_circle(Vector2.ZERO, ability.radius * charge, Color(color, 0.22))
	draw_arc(Vector2.ZERO, ability.radius, 0.0, TAU, 48, Color(color, 0.8), 2.0)
