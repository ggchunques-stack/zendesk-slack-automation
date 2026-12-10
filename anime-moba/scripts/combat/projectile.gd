class_name Projectile
extends Node2D
## Two flavours in one script:
##   homing - basic attacks, always reach their target
##   linear - skillshots, fly straight and hit the first enemy they touch

var source: Unit
var team: int = Teams.BLUE
var damage := 0.0
var speed := 600.0
var hit_radius := 7.0
var color := Color.WHITE
## Set for skillshots so slows and stuns are applied on hit.
var ability: AbilityData

var _homing_target: Unit
var _direction := Vector2.ZERO
var _range_left := 0.0
var _pierce := false
var _already_hit: Array = []


static func spawn_homing(from: Unit, target: Unit, dmg: float, spd: float) -> Projectile:
	var shot := Projectile.new()
	shot.source = from
	shot.team = from.team
	shot.damage = dmg
	shot.speed = spd
	shot.color = Teams.color(from.team).lerp(Color.WHITE, 0.5)
	shot._homing_target = target
	from.get_parent().add_child(shot)
	shot.global_position = from.global_position
	return shot


static func spawn_linear(from: Unit, direction: Vector2, data: AbilityData) -> Projectile:
	var shot := Projectile.new()
	shot.source = from
	shot.team = from.team
	shot.ability = data
	shot.damage = data.damage_for(from)
	shot.speed = data.projectile_speed
	shot.hit_radius = data.radius
	shot.color = data.color
	shot._direction = direction.normalized()
	shot._range_left = data.cast_range
	shot._pierce = data.pierce
	from.get_parent().add_child(shot)
	shot.global_position = from.global_position
	return shot


func _physics_process(delta: float) -> void:
	if _direction == Vector2.ZERO:
		_fly_homing(delta)
	else:
		_fly_linear(delta)


func _fly_homing(delta: float) -> void:
	if not Unit.is_valid_target(_homing_target):
		queue_free()
		return
	var to := _homing_target.global_position - global_position
	var step := speed * delta
	if to.length() <= step + _homing_target.radius:
		_hit(_homing_target)
		queue_free()
	else:
		global_position += to.normalized() * step


func _fly_linear(delta: float) -> void:
	var step := minf(speed * delta, _range_left)
	global_position += _direction * step
	_range_left -= step
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or unit.team == team or unit.is_structure:
			continue
		if not Unit.is_valid_target(unit) or _already_hit.has(unit):
			continue
		if global_position.distance_to(unit.global_position) <= hit_radius + unit.radius:
			_already_hit.append(unit)
			_hit(unit)
			if not _pierce:
				queue_free()
				return
	if _range_left <= 0.0:
		queue_free()


func _hit(unit: Unit) -> void:
	# The shooter may have died and been freed while the shot was in the air.
	var attacker: Unit = source if is_instance_valid(source) else null
	if ability != null:
		ability.apply_effects(unit)
	unit.take_damage(damage, attacker)


func _draw() -> void:
	draw_circle(Vector2.ZERO, hit_radius, color)
	draw_circle(Vector2.ZERO, hit_radius * 0.5, Color.WHITE)
