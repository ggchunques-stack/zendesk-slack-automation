class_name AbilityButton
extends Control
## Round touch button for the basic attack (slot -1) or an ability slot.
##   tap          cast with auto-aim
##   drag         aim, a preview is drawn on the hero, release to cast
## Shows the cooldown as a dark pie and the unlock level while locked.

signal cast_requested(slot: int, aim: Vector2, aimed: bool)
signal aim_changed(slot: int, aim: Vector2, active: bool)

const ATTACK_SLOT := -1
const DRAG_THRESHOLD := 14.0
## Finger travel that maps to the ability's full range.
const AIM_RADIUS := 90.0

var slot := ATTACK_SLOT
var hero: Hero
var button_radius := 46.0
## True while a finger rests on the button.
var held := false

var _touch := -1
var _press_position := Vector2.ZERO
var _aim := Vector2.ZERO
var _aiming := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(new_slot: int, new_hero: Hero, new_radius: float) -> void:
	slot = new_slot
	hero = new_hero
	button_radius = new_radius
	size = Vector2.ONE * button_radius * 2.0


func set_centre(point: Vector2) -> void:
	position = point - size * 0.5


func _process(_delta: float) -> void:
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var centre := global_position + size * 0.5
			if _touch == -1 and centre.distance_to(event.position) <= button_radius:
				_touch = event.index
				_press_position = event.position
				_aim = Vector2.ZERO
				_aiming = false
				held = true
		elif event.index == _touch:
			_release()
	elif event is InputEventScreenDrag and event.index == _touch and slot != ATTACK_SLOT:
		var drag: Vector2 = event.position - _press_position
		if drag.length() >= DRAG_THRESHOLD:
			_aiming = true
		if _aiming:
			_aim = drag.limit_length(AIM_RADIUS) / AIM_RADIUS
			aim_changed.emit(slot, _aim, true)


func _release() -> void:
	_touch = -1
	held = false
	if slot == ATTACK_SLOT:
		return
	aim_changed.emit(slot, Vector2.ZERO, false)
	cast_requested.emit(slot, _aim, _aiming)
	_aiming = false


func _draw() -> void:
	if hero == null:
		return
	var font := ThemeDB.fallback_font
	var centre := size * 0.5
	var r := button_radius
	var info := hero.ability(slot)
	var accent := Color(1, 1, 1) if info == null else info.color
	var usable := hero.alive and (slot == ATTACK_SLOT or hero.is_unlocked(slot))

	draw_circle(centre, r, Color(0.05, 0.07, 0.10, 0.78 if held else 0.62))
	draw_arc(centre, r - 2.0, 0.0, TAU, 48, Color(accent, 0.95 if usable else 0.3), 3.0)

	var label := "ATK"
	var caption := ""
	if info != null:
		label = "ULT" if slot == Hero.ULT_SLOT else str(slot + 1)
		caption = info.display_name
	var text_color := Color(1, 1, 1, 0.95 if usable else 0.4)
	var label_size := int(r * 0.5)
	_draw_centred(font, centre + Vector2(0.0, label_size * 0.35), label, label_size, text_color)
	if caption != "":
		_draw_centred(font, centre + Vector2(0.0, r + 16.0), caption, 12, Color(1, 1, 1, 0.75))

	if info == null:
		return
	if not hero.is_unlocked(slot):
		_draw_centred(font, centre + Vector2(0.0, r * 0.72), "Lv %d" % info.unlock_level, 13, Color(1, 0.85, 0.4))
		return
	var ratio := hero.cooldown_ratio(slot)
	if ratio > 0.01:
		_draw_pie(centre, r - 4.0, ratio, Color(0, 0, 0, 0.6))
		var seconds := "%.0f" % ceilf(hero.cooldowns[slot])
		_draw_centred(font, centre + Vector2(0.0, r * 0.25), seconds, int(r * 0.7), Color.WHITE)


func _draw_centred(font: Font, baseline: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := 220.0
	draw_string(font, baseline - Vector2(width * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw_pie(centre: Vector2, r: float, ratio: float, color: Color) -> void:
	var steps := maxi(3, int(48.0 * ratio))
	var points := PackedVector2Array([centre])
	for i in steps + 1:
		var angle := -PI * 0.5 + TAU * ratio * float(i) / float(steps)
		points.append(centre + Vector2.from_angle(angle) * r)
	draw_colored_polygon(points, color)
