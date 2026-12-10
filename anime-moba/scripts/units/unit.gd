class_name Unit
extends Node2D
## Base class for everything with a team and hit points: heroes, minions,
## towers and the nexus. Subclasses put their behaviour in _tick().
##
## Units do not use the physics engine. They find each other through the
## "units" group, keep apart with a soft push and slide around structures,
## which is plenty for one open lane. Swap in CharacterBody2D +
## NavigationAgent2D once the map has walls or a jungle.

signal died(unit: Unit, killer: Unit)

const SEPARATION_STRENGTH := 8.0
## Share of its speed a unit keeps while slipping around a structure it walked
## straight into.
const SLIDE_SPEED_RATIO := 0.75

@export_group("Stats")
@export var team: int = Teams.BLUE
@export var max_hp := 100.0
@export var attack_damage := 10.0
## Measured from this unit's centre to the edge of the target.
@export var attack_range := 60.0
@export var attack_interval := 1.0
## 0 = melee (damage lands instantly), otherwise attacks are homing projectiles.
@export var projectile_speed := 0.0
@export var move_speed := 0.0
@export var radius := 16.0

@export_group("Bounty")
@export var xp_bounty := 0
@export var gold_bounty := 0

@export_group("Visuals")
## Turn off once the unit has a real sprite as a child node.
@export var draw_placeholder := true

var hp := 0.0
var alive := true
var invulnerable := false
var is_structure := false
var velocity := Vector2.ZERO

var _attack_cd := 0.0
var _slow_factor := 1.0
var _slow_left := 0.0
var _stun_left := 0.0
var _hit_flash := 0.0
## Direction the unit tried to walk this frame, used for sliding.
var _move_dir := Vector2.ZERO


func _ready() -> void:
	hp = max_hp
	add_to_group("units")
	if is_structure:
		add_to_group("structures")


func _physics_process(delta: float) -> void:
	if not alive:
		_tick_dead(delta)
		return
	_tick_timers(delta)
	var before := global_position
	_move_dir = Vector2.ZERO
	if not is_stunned():
		_tick(delta)
	if move_speed > 0.0:
		var pos := global_position + _separation() * delta
		pos = _slide_around_structures(pos, delta)
		global_position = Lane.clamp_point(pos, radius)
	velocity = (global_position - before) / delta
	queue_redraw()


# --- Overridables -----------------------------------------------------------

## Per-frame behaviour. Not called while stunned or dead.
func _tick(_delta: float) -> void:
	pass


func _tick_dead(_delta: float) -> void:
	pass


func _tick_timers(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_slow_left = maxf(0.0, _slow_left - delta)
	_stun_left = maxf(0.0, _stun_left - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)


func _on_damaged(_amount: float, _source: Unit) -> void:
	pass


func _on_death(_killer: Unit) -> void:
	queue_free()


# --- Queries ----------------------------------------------------------------

## Safe on null and on units that were already freed, so the argument is
## deliberately untyped.
static func is_valid_target(unit) -> bool:
	return is_instance_valid(unit) and unit.alive and not unit.invulnerable


func hp_ratio() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0


## Distance from this unit's centre to the edge of the other unit.
func distance_to_unit(other: Unit) -> float:
	return maxf(0.0, global_position.distance_to(other.global_position) - other.radius)


func in_attack_range(other: Unit) -> bool:
	return distance_to_unit(other) <= attack_range


## Living, targetable enemies whose edge is within r of the point.
func enemies_near(point: Vector2, r: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for node in get_tree().get_nodes_in_group("units"):
		var unit := node as Unit
		if unit == null or unit.team == team or not is_valid_target(unit):
			continue
		if point.distance_to(unit.global_position) - unit.radius <= r:
			found.append(unit)
	return found


func nearest_of(units: Array[Unit]) -> Unit:
	var best: Unit = null
	var best_dist := INF
	for unit in units:
		var dist := global_position.distance_squared_to(unit.global_position)
		if dist < best_dist:
			best_dist = dist
			best = unit
	return best


# --- Combat -----------------------------------------------------------------

func can_attack() -> bool:
	return alive and _attack_cd <= 0.0 and not is_stunned()


## Attacks if the cooldown is ready and the target is in range. The target is
## untyped so a stale reference to a freed unit is simply rejected.
func try_attack(target) -> bool:
	if not can_attack() or not is_valid_target(target) or not in_attack_range(target):
		return false
	_attack_cd = attack_interval
	if projectile_speed > 0.0:
		Projectile.spawn_homing(self, target, attack_damage, projectile_speed)
	else:
		target.take_damage(attack_damage, self)
	return true


func take_damage(amount: float, source: Unit = null) -> void:
	if not alive or invulnerable or amount <= 0.0:
		return
	hp -= amount
	_hit_flash = 0.12
	_on_damaged(amount, source)
	if hp <= 0.0:
		hp = 0.0
		alive = false
		_on_death(source)
		died.emit(self, source)


func apply_slow(factor: float, duration: float) -> void:
	if is_structure:
		return
	_slow_factor = minf(_slow_factor, factor) if _slow_left > 0.0 else factor
	_slow_left = maxf(_slow_left, duration)


func apply_stun(duration: float) -> void:
	if is_structure:
		return
	_stun_left = maxf(_stun_left, duration)


func is_stunned() -> bool:
	return _stun_left > 0.0


func is_slowed() -> bool:
	return _slow_left > 0.0


func clear_status() -> void:
	_slow_left = 0.0
	_stun_left = 0.0
	_hit_flash = 0.0


# --- Movement ---------------------------------------------------------------

func current_speed() -> float:
	return move_speed * (_slow_factor if _slow_left > 0.0 else 1.0)


## Move along a direction (length is capped at 1, so joystick tilt works).
func step_dir(direction: Vector2, delta: float) -> void:
	_move_dir = direction.normalized()
	global_position += direction.limit_length(1.0) * current_speed() * delta


## Move towards a point without overshooting it.
func step_toward(point: Vector2, delta: float) -> void:
	var to := point - global_position
	_move_dir = to.normalized()
	global_position += to.limit_length(current_speed() * delta)


## Soft push away from other mobile units so they do not stack.
func _separation() -> Vector2:
	var push := Vector2.ZERO
	for node in get_tree().get_nodes_in_group("units"):
		var other := node as Unit
		if other == null or other == self or not other.alive or other.is_structure:
			continue
		var offset := global_position - other.global_position
		var min_dist := radius + other.radius
		var dist := offset.length()
		if dist >= min_dist:
			continue
		if dist < 0.01:
			offset = Vector2.from_angle(randf() * TAU)
			dist = 1.0
		push += offset / dist * (min_dist - dist) * SEPARATION_STRENGTH
	return push


## Structures are solid. A unit that overlaps one is moved back to its edge,
## and if it was walking into the structure it slips sideways around it
## instead of standing still.
func _slide_around_structures(pos: Vector2, delta: float) -> Vector2:
	for node in get_tree().get_nodes_in_group("structures"):
		var structure := node as Unit
		if structure == null or not structure.alive:
			continue
		var offset := pos - structure.global_position
		var min_dist := radius + structure.radius
		var dist := offset.length()
		if dist >= min_dist:
			continue
		var normal := offset / dist if dist > 0.01 else Vector2.UP
		pos = structure.global_position + normal * min_dist
		if _move_dir.dot(normal) >= 0.0:
			continue
		var tangent := normal.orthogonal()
		var along := tangent.dot(_move_dir)
		var side := signf(along)
		if absf(along) < 0.05:
			# Dead centre: pick a side that depends only on the structure, so
			# the choice cannot flip from frame to frame. Structures at the
			# lane edge are passed on the open side.
			var room := Lane.CENTER_Y - structure.global_position.y
			side = signf(tangent.y * room)
			if side == 0.0:
				side = 1.0
		var missing := maxf(0.0, SLIDE_SPEED_RATIO - absf(along))
		pos += tangent * side * missing * current_speed() * delta
	return pos


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if draw_placeholder:
		_draw_body()
	_draw_health_bar()


func _draw_body() -> void:
	draw_circle(Vector2.ZERO, radius, body_color())


func body_color() -> Color:
	var base := Teams.color(team)
	return base.lerp(Color.WHITE, 0.65) if _hit_flash > 0.0 else base


func _draw_health_bar() -> void:
	var width := maxf(radius * 2.2, 34.0)
	var height := 5.0
	var top_left := Vector2(-width * 0.5, -radius - 13.0)
	draw_rect(Rect2(top_left - Vector2.ONE, Vector2(width + 2.0, height + 2.0)), Color(0, 0, 0, 0.7))
	var fill := Teams.color(team).lerp(Color.WHITE, 0.25)
	draw_rect(Rect2(top_left, Vector2(width * hp_ratio(), height)), fill)
