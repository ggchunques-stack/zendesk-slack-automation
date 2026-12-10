class_name Arena
extends Node2D
## Runs one match: builds both bases, spawns the heroes and minion waves,
## hands out XP and gold, and decides the winner.

signal match_ended(winner: int)

const HERO_SCENE := preload("res://scenes/units/hero.tscn")
const TOWER_SCENE := preload("res://scenes/units/tower.tscn")
const NEXUS_SCENE := preload("res://scenes/units/nexus.tscn")
const MELEE_MINION_SCENE := preload("res://scenes/units/minion_melee.tscn")
const RANGED_MINION_SCENE := preload("res://scenes/units/minion_ranged.tscn")

const FIRST_WAVE_DELAY := 4.0
const WAVE_INTERVAL := 22.0
## Minions get this much stronger every wave so matches cannot stall forever.
const WAVE_GROWTH := 0.04
## Heroes this close to a dying enemy share its XP even without the last hit.
const XP_SHARE_RANGE := 750.0
const NEARBY_GOLD_RATIO := 0.4
const CAMERA_LOOK_AHEAD := 110.0

## [scene, distance behind the spawn point, vertical lane offset]
const WAVE_LAYOUT := [
	[MELEE_MINION_SCENE, 0.0, -55.0],
	[MELEE_MINION_SCENE, 0.0, 0.0],
	[MELEE_MINION_SCENE, 0.0, 55.0],
	[RANGED_MINION_SCENE, 70.0, -28.0],
	[RANGED_MINION_SCENE, 70.0, 28.0],
]

var heroes := {Teams.BLUE: [], Teams.RED: []}
var towers := {}
var nexuses := {}
var score := {Teams.BLUE: 0, Teams.RED: 0}
var elapsed := 0.0
var wave_index := 0
var winner := -1
## Null in spectate mode.
var player_hero: Hero

var _wave_left := FIRST_WAVE_DELAY

@onready var world: Node2D = $World
@onready var camera: Camera2D = $Camera2D
@onready var hud: Hud = $UI/HUD


func _ready() -> void:
	get_tree().paused = false
	for team in [Teams.BLUE, Teams.RED]:
		_spawn_structures(team)

	var blue_data := Game.load_hero(Game.player_hero_path)
	var red_data := Game.load_hero(Game.bot_hero_path)
	var blue := _spawn_hero(blue_data, Teams.BLUE, not Game.spectate)
	_spawn_hero(red_data, Teams.RED, false)
	if not Game.spectate:
		player_hero = blue

	hud.bind(self, player_hero)
	if player_hero != null:
		var controller := player_hero.get_node("Controller") as PlayerController
		controller.attach_hud(hud)
	camera.position = Vector2(_camera_focus_x(), Lane.CENTER_Y)


func _physics_process(delta: float) -> void:
	if winner != -1:
		return
	elapsed += delta
	_wave_left -= delta
	if _wave_left <= 0.0:
		_wave_left += WAVE_INTERVAL
		_spawn_wave()
	if Game.quit_on_match_end and elapsed >= Game.botmatch_time_limit:
		print("BOTMATCH result=STALEMATE time=%.0f %s" % [elapsed, _summary()])
		get_tree().quit(1)


func _process(delta: float) -> void:
	var goal := Vector2(_camera_focus_x(), Lane.CENTER_Y)
	camera.position = camera.position.lerp(goal, 1.0 - exp(-8.0 * delta))


# --- Spawning ---------------------------------------------------------------

func _spawn_structures(team: int) -> void:
	var tower: Tower = TOWER_SCENE.instantiate()
	tower.team = team
	tower.position = Lane.tower(team)
	_add_unit(tower)
	towers[team] = tower

	var nexus: Nexus = NEXUS_SCENE.instantiate()
	nexus.team = team
	nexus.position = Lane.nexus(team)
	nexus.invulnerable = true
	_add_unit(nexus)
	nexuses[team] = nexus


func _spawn_hero(data: HeroData, team: int, is_player: bool) -> Hero:
	var hero: Hero = HERO_SCENE.instantiate()
	hero.setup(data, team)
	hero.position = Lane.fountain(team)
	hero.facing = Vector2(Teams.forward(team), 0.0)
	var controller: Node
	if is_player:
		controller = PlayerController.new()
	else:
		var brain := BotBrain.new()
		brain.difficulty = Game.bot_difficulty
		controller = brain
	controller.name = "Controller"
	hero.add_child(controller)
	hero.leveled_up.connect(_on_hero_leveled_up)
	_add_unit(hero)
	heroes[team].append(hero)
	return hero


func _spawn_wave() -> void:
	wave_index += 1
	var growth := 1.0 + WAVE_GROWTH * (wave_index - 1)
	for team in [Teams.BLUE, Teams.RED]:
		var origin := Lane.minion_spawn(team)
		var backward := -Teams.forward(team)
		for entry in WAVE_LAYOUT:
			var minion: Minion = entry[0].instantiate()
			minion.team = team
			minion.lane_offset = entry[2]
			minion.max_hp *= growth
			minion.attack_damage *= growth
			minion.position = origin + Vector2(backward * entry[1], entry[2])
			_add_unit(minion)


func _add_unit(unit: Unit) -> void:
	world.add_child(unit)
	unit.died.connect(_on_unit_died)


# --- Rewards and win condition ----------------------------------------------

func _on_unit_died(unit: Unit, killer: Unit) -> void:
	var enemy_team := Teams.enemy_of(unit.team)
	for hero: Hero in heroes[enemy_team]:
		var got_last_hit := killer == hero
		var nearby := hero.alive \
				and hero.global_position.distance_to(unit.global_position) <= XP_SHARE_RANGE
		if got_last_hit or nearby:
			hero.add_xp(unit.xp_bounty)
		if got_last_hit:
			hero.gold += unit.gold_bounty
		elif nearby:
			hero.gold += int(unit.gold_bounty * NEARBY_GOLD_RATIO)

	if unit is Hero:
		score[enemy_team] += 1
		var slayer := killer as Hero
		if slayer != null:
			slayer.kills += 1
		hud.announce("%s was slain" % (unit as Hero).data.display_name)
	elif unit is Tower:
		nexuses[unit.team].invulnerable = false
		hud.announce("%s tower destroyed" % Teams.name_of(unit.team))
	elif unit is Nexus:
		_end_match(enemy_team)


func _on_hero_leveled_up(hero: Hero) -> void:
	if hero == player_hero and hero.level == hero.ability(Hero.ULT_SLOT).unlock_level:
		hud.announce("Ultimate unlocked")


func _end_match(winning_team: int) -> void:
	winner = winning_team
	match_ended.emit(winner)
	if Game.quit_on_match_end:
		print("BOTMATCH result=%s time=%.0f %s" % [Teams.name_of(winner).to_upper(), elapsed, _summary()])
		get_tree().quit(0)
		return
	get_tree().paused = true


func _summary() -> String:
	var parts: Array[String] = ["score=%d-%d" % [score[Teams.BLUE], score[Teams.RED]], "waves=%d" % wave_index]
	for team in [Teams.BLUE, Teams.RED]:
		for hero: Hero in heroes[team]:
			parts.append("%s(%s)=lv%d" % [hero.data.display_name, Teams.name_of(team), hero.level])
	return " ".join(parts)


# --- Camera -----------------------------------------------------------------

func _camera_focus_x() -> float:
	var focus := Lane.LENGTH * 0.5
	if player_hero != null:
		focus = player_hero.global_position.x + Teams.forward(player_hero.team) * CAMERA_LOOK_AHEAD
	else:
		var total := 0.0
		var count := 0
		for team in heroes:
			for hero: Hero in heroes[team]:
				if hero.alive:
					total += hero.global_position.x
					count += 1
		if count > 0:
			focus = total / count
	var half_view := get_viewport_rect().size.x * 0.5
	if half_view * 2.0 >= Lane.LENGTH:
		return Lane.LENGTH * 0.5
	return clampf(focus, half_view, Lane.LENGTH - half_view)
