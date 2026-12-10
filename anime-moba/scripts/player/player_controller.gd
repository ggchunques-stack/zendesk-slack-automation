class_name PlayerController
extends Node
## Drives the parent Hero from the touch HUD. On desktop it also accepts
## WASD + Space, and Q / E / R cast towards the mouse cursor.

## While the attack button is held the hero walks up to targets this far
## beyond its attack range.
const ATTACK_CHASE_RANGE := 170.0
const KEY_SLOTS := {KEY_Q: 0, KEY_E: 1, KEY_R: 2}

var hero: Hero
var hud: Hud


func _ready() -> void:
	hero = get_parent() as Hero


func attach_hud(new_hud: Hud) -> void:
	hud = new_hud
	hud.cast_requested.connect(_on_cast_requested)
	hud.aim_changed.connect(_on_aim_changed)


func _physics_process(_delta: float) -> void:
	if not hero.alive:
		return
	var move := hud.move_vector() if hud != null else Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	if keys != Vector2.ZERO:
		move = keys.normalized()
	hero.move_input = move

	var attacking := Input.is_physical_key_pressed(KEY_SPACE) or (hud != null and hud.attack_held())
	if attacking:
		var target := hero.pick_attack_target(hero.attack_range + ATTACK_CHASE_RANGE)
		if target != null:
			if hero.in_attack_range(target):
				hero.try_attack(target)
			elif move == Vector2.ZERO:
				hero.move_input = (target.global_position - hero.global_position).normalized()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if KEY_SLOTS.has(key.physical_keycode):
		hero.cast(KEY_SLOTS[key.physical_keycode], hero.get_global_mouse_position())


func _on_cast_requested(slot: int, aim: Vector2, aimed: bool) -> void:
	var point := hero.aim_to_point(slot, aim) if aimed else _auto_aim(slot)
	hero.cast(slot, point)


func _on_aim_changed(slot: int, aim: Vector2, active: bool) -> void:
	hero.aim_slot = slot if active else -1
	hero.aim_vector = aim


## A tap without dragging aims at the nearest enemy hero in reach, then at the
## nearest other enemy, then straight ahead.
func _auto_aim(slot: int) -> Vector2:
	var info := hero.ability(slot)
	if info == null:
		return hero.global_position
	var reach := info.cast_range + info.radius + 40.0
	var heroes: Array[Unit] = []
	var others: Array[Unit] = []
	for unit in hero.enemies_near(hero.global_position, reach):
		if unit is Hero:
			heroes.append(unit)
		elif not unit.is_structure:
			others.append(unit)
	var target := hero.nearest_of(heroes) if not heroes.is_empty() else hero.nearest_of(others)
	if target != null:
		return target.global_position
	return hero.global_position + hero.facing * maxf(info.cast_range, 1.0)
