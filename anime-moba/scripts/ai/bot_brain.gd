class_name BotBrain
extends Node
## Lane AI for a hero. Two layers:
##   _think() runs a few times per second and picks a state (the bot's
##            "reaction time" is the think interval)
##   _act()   runs every frame and carries the state out through the same
##            Hero API the player uses
##
## State priority: RETREAT > FIGHT > FARM > PUSH > LANE.
## The one hard rule is tower safety: the bot never stands in range of the
## enemy tower unless allied minions are there to take the shots.

enum State { LANE, FARM, FIGHT, PUSH, RETREAT }

## One entry per difficulty (0 easy, 1 normal, 2 hard).
##   think        seconds between decisions
##   aim_error    max skillshot aim error in radians
##   retreat_hp   health ratio that triggers a retreat
##   aggression   above 1 takes fights at a health disadvantage
##   skill_chance chance per decision that abilities may be used
const PROFILES := [
	{"think": 0.45, "aim_error": 0.30, "retreat_hp": 0.40, "aggression": 0.75, "skill_chance": 0.35},
	{"think": 0.22, "aim_error": 0.12, "retreat_hp": 0.30, "aggression": 1.00, "skill_chance": 0.75},
	{"think": 0.10, "aim_error": 0.03, "retreat_hp": 0.25, "aggression": 1.20, "skill_chance": 1.00},
]

const SIGHT_RANGE := 650.0
const FARM_RANGE := 620.0
const PUSH_RANGE := 900.0
const RETREAT_UNTIL_HP := 0.85
const TOWER_SAFETY_MARGIN := 45.0

var hero: Hero
var difficulty := 1
var state: State = State.LANE

var _profile: Dictionary
var _think_left := 0.0
var _skills_allowed := true
var _target: Unit
var _enemy_hero: Hero
var _enemy_tower: Tower
var _covered := true


func _ready() -> void:
	hero = get_parent() as Hero
	_profile = PROFILES[clampi(difficulty, 0, PROFILES.size() - 1)]
	# Stagger bots so they do not all think on the same frame.
	_think_left = randf() * float(_profile["think"])


func _physics_process(delta: float) -> void:
	hero.move_input = Vector2.ZERO
	if not hero.alive:
		state = State.LANE
		return
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = float(_profile["think"])
		_think()
	_act()


# --- Deciding ---------------------------------------------------------------

func _think() -> void:
	_skills_allowed = randf() < float(_profile["skill_chance"])
	_enemy_hero = _nearest_enemy_hero()
	_enemy_tower = _structure("towers", Teams.enemy_of(hero.team)) as Tower
	_covered = _has_tower_cover()
	_target = null

	var health := hero.hp_ratio()
	if state == State.RETREAT and health < RETREAT_UNTIL_HP:
		return
	if health < float(_profile["retreat_hp"]):
		state = State.RETREAT
		return
	if _should_fight(health):
		state = State.FIGHT
		return

	var minions := _enemy_minions_near(FARM_RANGE)
	if not minions.is_empty():
		state = State.FARM
		_target = _best_minion(minions)
		return

	var structure := _attackable_structure()
	if structure != null and hero.global_position.distance_to(structure.global_position) <= PUSH_RANGE:
		state = State.PUSH
		_target = structure
		return

	state = State.LANE


func _should_fight(health: float) -> bool:
	if _enemy_hero == null:
		return false
	if hero.global_position.distance_to(_enemy_hero.global_position) > SIGHT_RANGE:
		return false
	# No tower diving without a minion wave to tank.
	if not _covered and _in_enemy_tower_range(_enemy_hero.global_position, TOWER_SAFETY_MARGIN):
		return false
	var their_health := _enemy_hero.hp_ratio()
	if their_health < 0.25 and health > 0.35:
		return true
	return health * float(_profile["aggression"]) >= their_health - 0.1


# --- Acting -----------------------------------------------------------------

func _act() -> void:
	match state:
		State.RETREAT:
			_act_retreat()
		State.FIGHT:
			_act_fight()
		State.FARM:
			_act_hit()
			_waveclear()
		State.PUSH:
			_act_hit()
		State.LANE:
			_move_to(_rally_point())


func _act_retreat() -> void:
	var home := Lane.fountain(hero.team)
	_move_to(home)
	if not Unit.is_valid_target(_enemy_hero):
		return
	if hero.global_position.distance_to(_enemy_hero.global_position) > 420.0:
		return
	# Being chased: dash home, and throw whatever slows the chaser down.
	for slot in hero.data.abilities.size():
		if hero.can_cast(slot) and hero.ability(slot).kind == AbilityData.Kind.DASH:
			hero.cast(slot, home)
			return
	_use_abilities_on(_enemy_hero, false)


func _act_fight() -> void:
	var enemy := _enemy_hero
	if not Unit.is_valid_target(enemy):
		_think_left = 0.0
		return
	_use_abilities_on(enemy, true)
	if hero.in_attack_range(enemy):
		hero.try_attack(enemy)
		# Ranged heroes back off from anything that gets too close.
		var is_ranged := hero.attack_range > 200.0
		if is_ranged and hero.distance_to_unit(enemy) < hero.attack_range * 0.55:
			var away := (hero.global_position - enemy.global_position).normalized()
			_move_to(hero.global_position + away * 120.0)
	else:
		_move_to(enemy.global_position)


func _act_hit() -> void:
	if not Unit.is_valid_target(_target):
		_think_left = 0.0
		return
	if hero.in_attack_range(_target):
		hero.try_attack(_target)
	else:
		_move_to(_target.global_position)


func _use_abilities_on(enemy: Hero, allow_gap_close: bool) -> void:
	if not _skills_allowed:
		return
	var me := hero.global_position
	var distance := me.distance_to(enemy.global_position)
	for slot in hero.data.abilities.size():
		if not hero.can_cast(slot):
			continue
		var info := hero.ability(slot)
		match info.kind:
			AbilityData.Kind.SKILLSHOT:
				if distance <= info.cast_range * 0.9:
					hero.cast(slot, _lead(enemy, distance / info.projectile_speed))
					return
			AbilityData.Kind.DASH:
				if allow_gap_close and distance <= info.cast_range + hero.attack_range:
					hero.cast(slot, enemy.global_position)
					return
			AbilityData.Kind.AOE:
				if info.cast_range <= 0.0:
					if distance <= info.radius * 0.8:
						hero.cast(slot, me)
						return
				elif distance <= info.cast_range + info.radius * 0.4:
					hero.cast(slot, _lead(enemy, info.delay * 0.7))
					return


## Uses area abilities on the minion wave when no enemy hero is around.
## The ultimate is always saved for fights.
func _waveclear() -> void:
	if not _skills_allowed or difficulty < 1:
		return
	if Unit.is_valid_target(_enemy_hero) \
			and hero.global_position.distance_to(_enemy_hero.global_position) < SIGHT_RANGE:
		return
	var minions := _enemy_minions_near(FARM_RANGE)
	if minions.size() < 3:
		return
	var centre := Vector2.ZERO
	for minion in minions:
		centre += minion.global_position
	centre /= minions.size()
	var distance := hero.global_position.distance_to(centre)
	for slot in hero.data.abilities.size():
		if slot == Hero.ULT_SLOT or not hero.can_cast(slot):
			continue
		var info := hero.ability(slot)
		if info.kind == AbilityData.Kind.AOE:
			var reach := info.cast_range if info.cast_range > 0.0 else info.radius * 0.6
			if distance <= reach:
				hero.cast(slot, centre)
				return
		elif info.kind == AbilityData.Kind.SKILLSHOT and info.pierce:
			if distance <= info.cast_range * 0.7:
				hero.cast(slot, centre)
				return


# --- Movement helpers -------------------------------------------------------

func _move_to(point: Vector2) -> void:
	var to := _safe_point(point) - hero.global_position
	hero.move_input = to.normalized() if to.length() > 10.0 else Vector2.ZERO


## Pulls a destination out of the enemy tower's range when nothing is tanking
## the tower. Also walks the bot back out if its cover just died.
func _safe_point(point: Vector2) -> Vector2:
	if _covered or not _in_enemy_tower_range(point, TOWER_SAFETY_MARGIN):
		return point
	var keep_out := _enemy_tower.attack_range + TOWER_SAFETY_MARGIN + hero.radius
	var safe_x := _enemy_tower.global_position.x - Teams.forward(hero.team) * keep_out
	return Vector2(safe_x, point.y)


## Where to stand when there is nothing to hit: just behind the front of the
## allied wave, or in front of the own tower while waiting for one.
func _rally_point() -> Vector2:
	var forward := Teams.forward(hero.team)
	var front := _front_allied_minion()
	if front != null:
		var behind := 70.0 if hero.attack_range <= 200.0 else 220.0
		return Vector2(front.global_position.x - forward * behind, Lane.CENTER_Y + 40.0)
	var own_tower := _structure("towers", hero.team)
	if own_tower != null:
		return Vector2(own_tower.global_position.x + forward * 90.0, Lane.CENTER_Y + 40.0)
	return Lane.nexus(hero.team) + Vector2(forward * 220.0, 40.0)


## Aim ahead of a moving target, with a difficulty-based error.
func _lead(enemy: Unit, seconds: float) -> Vector2:
	var predicted := enemy.global_position + enemy.velocity * seconds
	var error := float(_profile["aim_error"])
	var offset := (predicted - hero.global_position).rotated(randf_range(-error, error))
	return hero.global_position + offset


# --- World queries ----------------------------------------------------------

func _nearest_enemy_hero() -> Hero:
	var best: Hero = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("heroes"):
		var other := node as Hero
		if other == null or other.team == hero.team or not Unit.is_valid_target(other):
			continue
		var dist := hero.global_position.distance_squared_to(other.global_position)
		if dist < best_dist:
			best_dist = dist
			best = other
	return best


func _structure(group: String, team: int) -> Unit:
	for node in get_tree().get_nodes_in_group(group):
		var unit := node as Unit
		if unit != null and unit.team == team and unit.alive:
			return unit
	return null


func _enemy_minions_near(search_range: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for unit in hero.enemies_near(hero.global_position, search_range):
		if unit is Minion:
			found.append(unit)
	return found


func _front_allied_minion() -> Minion:
	var best: Minion = null
	var best_progress := -INF
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion == null or minion.team != hero.team or not minion.alive:
			continue
		var progress := Lane.progress(minion.global_position, hero.team)
		if progress > best_progress:
			best_progress = progress
			best = minion
	return best


## Prefer minions a single attack will kill, then the weakest, then the closest.
func _best_minion(minions: Array[Unit]) -> Unit:
	var best: Unit = null
	var best_score := -INF
	for minion in minions:
		var score := -minion.hp_ratio() * 100.0 - hero.distance_to_unit(minion) * 0.1
		if minion.hp <= hero.attack_damage:
			score += 200.0
		if score > best_score:
			best_score = score
			best = minion
	return best


func _in_enemy_tower_range(point: Vector2, margin: float) -> bool:
	if not Unit.is_valid_target(_enemy_tower):
		return false
	return point.distance_to(_enemy_tower.global_position) <= _enemy_tower.attack_range + margin


## True when the enemy tower is gone or has allied minions to shoot at.
func _has_tower_cover() -> bool:
	if not Unit.is_valid_target(_enemy_tower):
		return true
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion == null or minion.team != hero.team or not minion.alive:
			continue
		if _enemy_tower.in_attack_range(minion):
			return true
	return false


## The enemy tower while it stands (only with minion cover), then the nexus.
func _attackable_structure() -> Unit:
	if Unit.is_valid_target(_enemy_tower):
		return _enemy_tower if _covered else null
	var nexus := _structure("nexuses", Teams.enemy_of(hero.team))
	return nexus if Unit.is_valid_target(nexus) else null
