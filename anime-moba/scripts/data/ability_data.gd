class_name AbilityData
extends Resource
## Data-driven ability. Three kinds cover most MOBA skills:
##   SKILLSHOT - a projectile flying in a straight line
##   DASH      - the caster dashes and hits everything on the way
##   AOE       - a circle that detonates after a delay (cast_range 0 = around self)

enum Kind { SKILLSHOT, DASH, AOE }

@export var display_name := "Ability"
@export_multiline var description := ""
@export var kind: Kind = Kind.SKILLSHOT
@export var color := Color(1.0, 0.9, 0.5)
## Hero level needed before the ability can be cast.
@export var unlock_level := 1
@export var cooldown := 6.0

@export_group("Shape")
## Max distance from the caster. 0 on an AOE means "centred on the caster".
@export var cast_range := 500.0
## Projectile half-width, dash hit radius or AOE radius.
@export var radius := 30.0
## SKILLSHOT only.
@export var projectile_speed := 900.0
## SKILLSHOT only: keep flying after the first hit.
@export var pierce := false
## AOE only: seconds between the cast and the detonation.
@export var delay := 0.0

@export_group("Damage and effects")
@export var base_damage := 80.0
## Extra damage per point of the caster's attack damage.
@export var ad_ratio := 0.5
## Movement speed multiplier applied on hit (1 = no slow).
@export_range(0.0, 1.0) var slow_factor := 1.0
@export var slow_duration := 0.0
@export var stun_duration := 0.0


func damage_for(caster: Unit) -> float:
	return base_damage + ad_ratio * caster.attack_damage


func apply_effects(target: Unit) -> void:
	if slow_duration > 0.0 and slow_factor < 1.0:
		target.apply_slow(slow_factor, slow_duration)
	if stun_duration > 0.0:
		target.apply_stun(stun_duration)
