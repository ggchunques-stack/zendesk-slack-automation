class_name Hero
extends Unit
## A hero does not know who drives it. A controller child node (the
## PlayerController or a BotBrain) sets `move_input` every frame and calls
## try_attack() / cast(). That keeps the player and the AI on equal terms and
## makes it easy to add more bots later.

signal leveled_up(hero: Hero)
signal respawned(hero: Hero)

const MAX_LEVEL := 10
const ULT_SLOT := 2
const DASH_TIME := 0.16
const MIN_DASH_DISTANCE := 120.0
const FOUNTAIN_REGEN_RATIO := 0.18

@export var data: HeroData

## Desired movement, length 0..1. Written by the controller.
var move_input := Vector2.ZERO
var facing := Vector2.RIGHT

var level := 1
var xp := 0
var gold := 0
var kills := 0
var deaths := 0
var respawn_left := 0.0
var cooldowns: Array[float] = []

## Aim preview while the player drags an ability button (-1 = hidden).
var aim_slot := -1
var aim_vector := Vector2.ZERO

var _dash_left := 0.0
var _dash_velocity := Vector2.ZERO
var _dash_ability: AbilityData
var _dash_hit: Array = []


## Call before adding the hero to the tree.
func setup(hero_data: HeroData, hero_team: int) -> void:
	data = hero_data
	team = hero_team
	max_hp = data.max_hp
	attack_damage = data.attack_damage
	attack_range = data.attack_range
	attack_interval = data.attack_interval
	projectile_speed = data.projectile_speed
	move_speed = data.move_speed
	cooldowns.resize(data.abilities.size())
	cooldowns.fill(0.0)


func _ready() -> void:
	super()
	add_to_group("heroes")


# --- Frame update -----------------------------------------------------------

func _tick_timers(delta: float) -> void:
	super(delta)
	for slot in cooldowns.size():
		cooldowns[slot] = maxf(0.0, cooldowns[slot] - delta)
	var regen := data.hp_regen
	if in_fountain():
		regen += max_hp * FOUNTAIN_REGEN_RATIO
	hp = minf(max_hp, hp + regen * delta)


func _tick(delta: float) -> void:
	if _dash_left > 0.0:
		_tick_dash(delta)
	elif move_input.length_squared() > 0.01:
		facing = move_input.normalized()
		step_dir(move_input, delta)


func _tick_dead(delta: float) -> void:
	respawn_left -= delta
	if respawn_left <= 0.0:
		_respawn()


func _tick_dash(delta: float) -> void:
	global_position += _dash_velocity * delta
	_dash_left -= delta
	for unit in enemies_near(global_position, _dash_ability.radius):
		if unit.is_structure or _dash_hit.has(unit):
			continue
		_dash_hit.append(unit)
		_dash_ability.apply_effects(unit)
		unit.take_damage(_dash_ability.damage_for(self), self)


# --- Abilities --------------------------------------------------------------

func ability(slot: int) -> AbilityData:
	if slot < 0 or slot >= data.abilities.size():
		return null
	return data.abilities[slot]


func is_unlocked(slot: int) -> bool:
	var info := ability(slot)
	return info != null and level >= info.unlock_level


func can_cast(slot: int) -> bool:
	return alive and is_unlocked(slot) and cooldowns[slot] <= 0.0 \
			and not is_stunned() and not is_dashing()


func is_dashing() -> bool:
	return _dash_left > 0.0


## 1 right after casting, 0 when ready.
func cooldown_ratio(slot: int) -> float:
	var info := ability(slot)
	if info == null or info.cooldown <= 0.0:
		return 0.0
	return clampf(cooldowns[slot] / info.cooldown, 0.0, 1.0)


## Turns a 0..1 drag vector from an ability button into a world position.
func aim_to_point(slot: int, aim: Vector2) -> Vector2:
	var info := ability(slot)
	if info == null:
		return global_position
	if info.kind == AbilityData.Kind.SKILLSHOT:
		return global_position + aim.normalized() * info.cast_range
	return global_position + aim.limit_length(1.0) * info.cast_range


func cast(slot: int, aim_point: Vector2) -> bool:
	if not can_cast(slot):
		return false
	var info := ability(slot)
	var to_aim := aim_point - global_position
	var direction := to_aim.normalized() if to_aim.length() > 1.0 else facing
	facing = direction
	cooldowns[slot] = info.cooldown
	match info.kind:
		AbilityData.Kind.SKILLSHOT:
			Projectile.spawn_linear(self, direction, info)
		AbilityData.Kind.DASH:
			var distance := clampf(to_aim.length(), MIN_DASH_DISTANCE, info.cast_range)
			_dash_ability = info
			_dash_left = DASH_TIME
			_dash_velocity = direction * distance / DASH_TIME
			_dash_hit.clear()
		AbilityData.Kind.AOE:
			var point := global_position
			if info.cast_range > 0.0:
				point += to_aim.limit_length(info.cast_range)
			AoeZone.spawn(self, point, info)
	return true


# --- Basic attacks ----------------------------------------------------------

## Best basic-attack target within search_range: heroes first, then the
## closest unit, with a nudge towards low-health minions for last hits.
func pick_attack_target(search_range: float) -> Unit:
	var best: Unit = null
	var best_score := -INF
	for unit in enemies_near(global_position, search_range):
		var score := -distance_to_unit(unit)
		if unit is Hero:
			score += 150.0
		elif unit is Minion:
			score += (1.0 - unit.hp_ratio()) * 60.0
		if score > best_score:
			best_score = score
			best = unit
	return best


func _on_damaged(_amount: float, source: Unit) -> void:
	# Towers defend allied heroes that get attacked next to them.
	if source is Hero and source.team != team:
		get_tree().call_group("towers", "on_ally_hero_attacked", self, source)


# --- Progression ------------------------------------------------------------

func xp_to_next() -> int:
	return 60 + 40 * level


func add_xp(amount: int) -> void:
	if level >= MAX_LEVEL:
		return
	xp += amount
	while level < MAX_LEVEL and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		max_hp += data.hp_per_level
		hp += data.hp_per_level
		attack_damage += data.ad_per_level
		leveled_up.emit(self)
	if level >= MAX_LEVEL:
		xp = 0


func in_fountain() -> bool:
	return global_position.distance_to(Lane.fountain(team)) <= Lane.FOUNTAIN_RADIUS


func respawn_time() -> float:
	return 4.0 + 1.5 * level


func _on_death(_killer: Unit) -> void:
	# Heroes are never freed, they wait out the timer and come back.
	deaths += 1
	respawn_left = respawn_time()
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector2.ZERO
	aim_slot = -1
	_dash_left = 0.0
	clear_status()


func _respawn() -> void:
	global_position = Lane.fountain(team)
	facing = Vector2(Teams.forward(team), 0.0)
	hp = max_hp
	alive = true
	visible = true
	respawned.emit(self)


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if aim_slot >= 0:
		_draw_aim_preview()
	super()
	_draw_nameplate()


func _draw_body() -> void:
	draw_circle(Vector2.ZERO, radius, body_color())
	draw_circle(Vector2.ZERO, radius - 5.0, data.color if _hit_flash <= 0.0 else Color.WHITE)
	# Facing marker.
	var tip := facing * (radius + 9.0)
	var side := facing.orthogonal() * 7.0
	var base := facing * (radius - 2.0)
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color.WHITE)
	if is_stunned():
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.2), 3.0)
	elif is_slowed():
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 32, Color(0.5, 0.8, 1.0), 2.0)


func _draw_nameplate() -> void:
	var font := ThemeDB.fallback_font
	var text := "%s  Lv %d" % [data.display_name, level]
	draw_string(font, Vector2(-80.0, -radius - 19.0), text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 13)


func _draw_aim_preview() -> void:
	var info := ability(aim_slot)
	if info == null or aim_vector == Vector2.ZERO:
		return
	var tint := Color(info.color, 0.3)
	var target := to_local(aim_to_point(aim_slot, aim_vector))
	match info.kind:
		AbilityData.Kind.SKILLSHOT:
			draw_line(Vector2.ZERO, target, tint, info.radius * 2.0)
		AbilityData.Kind.DASH:
			if target.length() < MIN_DASH_DISTANCE:
				target = target.normalized() * MIN_DASH_DISTANCE
			draw_line(Vector2.ZERO, target, tint, info.radius * 2.0)
		AbilityData.Kind.AOE:
			if info.cast_range <= 0.0:
				target = Vector2.ZERO
			else:
				draw_arc(Vector2.ZERO, info.cast_range, 0.0, TAU, 64, Color(info.color, 0.25), 1.5)
			draw_circle(target, info.radius, tint)
