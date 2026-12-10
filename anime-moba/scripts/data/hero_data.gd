class_name HeroData
extends Resource
## Static definition of a hero. Create one .tres per hero in res://data/heroes
## and register its path in Game.HERO_PATHS.

@export var display_name := "Hero"
@export var title := ""
@export var color := Color.WHITE

@export_group("Base stats")
@export var max_hp := 700.0
@export var hp_per_level := 70.0
@export var hp_regen := 3.0
@export var attack_damage := 55.0
@export var ad_per_level := 5.0
@export var attack_range := 80.0
@export var attack_interval := 0.9
## 0 = melee (damage lands instantly), otherwise basic attacks are projectiles.
@export var projectile_speed := 0.0
@export var move_speed := 255.0

@export_group("Abilities")
## Slot 0 and 1 are regular skills, slot 2 is the ultimate.
@export var abilities: Array[AbilityData] = []
