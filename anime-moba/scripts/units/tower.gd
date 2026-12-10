class_name Tower
extends Unit
## Shoots enemy minions first. Switches to an enemy hero when there are no
## minions in range, or when that hero attacks an allied hero under the tower.

var target: Unit


func _ready() -> void:
	is_structure = true
	super()
	add_to_group("towers")


func _tick(_delta: float) -> void:
	if not (Unit.is_valid_target(target) and in_attack_range(target)):
		target = _pick_target()
	if target != null:
		try_attack(target)


func _pick_target() -> Unit:
	var minions: Array[Unit] = []
	var others: Array[Unit] = []
	for unit in enemies_near(global_position, attack_range):
		if unit is Minion:
			minions.append(unit)
		else:
			others.append(unit)
	return nearest_of(minions) if not minions.is_empty() else nearest_of(others)


## Called through the "towers" group by a hero that was hit by an enemy hero.
func on_ally_hero_attacked(victim: Unit, attacker: Unit) -> void:
	if not alive or victim.team != team:
		return
	if Unit.is_valid_target(attacker) and in_attack_range(attacker):
		target = attacker


func is_targeting_hero() -> bool:
	return Unit.is_valid_target(target) and target is Hero


func _draw_body() -> void:
	var aiming_at_hero := is_targeting_hero()
	var ring := Color(1.0, 0.3, 0.2, 0.55) if aiming_at_hero else Color(Teams.color(team), 0.16)
	draw_arc(Vector2.ZERO, attack_range, 0.0, TAU, 96, ring, 2.0)
	if aiming_at_hero:
		draw_line(Vector2.ZERO, to_local(target.global_position), Color(1.0, 0.3, 0.2, 0.5), 2.0)
	var r := radius
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), body_color().darkened(0.35))
	draw_rect(Rect2(-r * 0.6, -r * 0.6, r * 1.2, r * 1.2), body_color())
