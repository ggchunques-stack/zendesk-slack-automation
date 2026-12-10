class_name Hud
extends Control
## In-match overlay: scoreboard, hero status, touch controls and the end
## screen. Everything is laid out in code relative to the screen edges so it
## adapts to any phone aspect ratio.

signal cast_requested(slot: int, aim: Vector2, aimed: bool)
signal aim_changed(slot: int, aim: Vector2, active: bool)

const MARGIN := 30.0
const ATTACK_RADIUS := 72.0
const ABILITY_RADIUS := 46.0
## Ability buttons sit on an arc around the attack button (degrees, y down).
const ABILITY_ARC_RADIUS := 156.0
const ABILITY_ANGLES: Array[float] = [186.0, 231.0, 276.0]
const ANNOUNCE_TIME := 2.5

var arena: Arena
var hero: Hero
var joystick: VirtualJoystick
var attack_button: AbilityButton
var ability_buttons: Array[AbilityButton] = []

var _announcement := ""
var _announce_left := 0.0
var _end_screen: CenterContainer
var _end_title: Label
var _end_detail: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)


## Called by the Arena once the heroes exist. `player` is null when spectating.
func bind(new_arena: Arena, player: Hero) -> void:
	arena = new_arena
	hero = player
	arena.match_ended.connect(_on_match_ended)
	if hero != null:
		_build_controls()
	_build_end_screen()
	_layout()


func move_vector() -> Vector2:
	return joystick.vector if joystick != null else Vector2.ZERO


func attack_held() -> bool:
	return attack_button != null and attack_button.held


func announce(text: String) -> void:
	_announcement = text
	_announce_left = ANNOUNCE_TIME


func _process(delta: float) -> void:
	_announce_left = maxf(0.0, _announce_left - delta)
	queue_redraw()


# --- Construction -----------------------------------------------------------

func _build_controls() -> void:
	joystick = VirtualJoystick.new()
	joystick.anchor_right = 0.45
	joystick.anchor_top = 0.25
	joystick.anchor_bottom = 1.0
	add_child(joystick)

	attack_button = AbilityButton.new()
	attack_button.configure(AbilityButton.ATTACK_SLOT, hero, ATTACK_RADIUS)
	add_child(attack_button)

	for slot in mini(hero.data.abilities.size(), ABILITY_ANGLES.size()):
		var button := AbilityButton.new()
		button.configure(slot, hero, ABILITY_RADIUS)
		button.cast_requested.connect(func(s: int, aim: Vector2, aimed: bool): cast_requested.emit(s, aim, aimed))
		button.aim_changed.connect(func(s: int, aim: Vector2, active: bool): aim_changed.emit(s, aim, active))
		add_child(button)
		ability_buttons.append(button)


func _build_end_screen() -> void:
	_end_screen = CenterContainer.new()
	_end_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_screen.visible = false
	add_child(_end_screen)

	var panel := PanelContainer.new()
	_end_screen.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 54)
	column.add_child(_end_title)

	_end_detail = Label.new()
	_end_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_detail.add_theme_font_size_override("font_size", 20)
	column.add_child(_end_detail)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	# Deferred so the scene is not swapped while the tap is still being handled.
	row.add_child(_make_button("Play again", func(): get_tree().reload_current_scene.call_deferred()))
	row.add_child(_make_button("Menu", func(): get_tree().change_scene_to_file.call_deferred(Game.MENU_SCENE)))


func _make_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(190.0, 64.0)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	return button


func _layout() -> void:
	if attack_button == null:
		return
	var anchor := size - Vector2.ONE * (MARGIN + ATTACK_RADIUS)
	attack_button.set_centre(anchor)
	for i in ability_buttons.size():
		var offset := Vector2.from_angle(deg_to_rad(ABILITY_ANGLES[i])) * ABILITY_ARC_RADIUS
		ability_buttons[i].set_centre(anchor + offset)


func _on_match_ended(winner: int) -> void:
	if hero != null:
		_end_title.text = "VICTORY" if winner == hero.team else "DEFEAT"
		_end_detail.text = "%d kills   %d deaths   level %d   %s" % [
			hero.kills, hero.deaths, hero.level, _clock()]
	else:
		_end_title.text = "%s wins" % Teams.name_of(winner)
		_end_detail.text = _clock()
	_end_title.add_theme_color_override("font_color", Teams.color(winner))
	_end_screen.visible = true
	for control in [joystick, attack_button] + ability_buttons:
		if control != null:
			control.visible = false
			control.set_process_input(false)


# --- Drawing ----------------------------------------------------------------

func _clock() -> String:
	var seconds := int(arena.elapsed)
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _draw() -> void:
	if arena == null:
		return
	var font := ThemeDB.fallback_font
	var mid := size.x * 0.5

	# Scoreboard.
	draw_rect(Rect2(mid - 150.0, 10.0, 300.0, 46.0), Color(0, 0, 0, 0.55))
	_text(font, Vector2(mid - 150.0, 43.0), 100.0, str(arena.score[Teams.BLUE]), 28, Teams.color(Teams.BLUE))
	_text(font, Vector2(mid - 50.0, 41.0), 100.0, _clock(), 22, Color.WHITE)
	_text(font, Vector2(mid + 50.0, 43.0), 100.0, str(arena.score[Teams.RED]), 28, Teams.color(Teams.RED))

	if _announce_left > 0.0:
		var alpha := clampf(_announce_left / 0.5, 0.0, 1.0)
		_text(font, Vector2(mid - 400.0, 110.0), 800.0, _announcement, 30, Color(1, 0.92, 0.6, alpha))

	if hero == null:
		_text(font, Vector2(mid - 200.0, size.y - 30.0), 400.0, "Bot vs Bot", 20, Color(1, 1, 1, 0.7))
		return

	# Player status bar.
	var bar := Rect2(mid - 180.0, size.y - 58.0, 360.0, 20.0)
	draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * hero.hp_ratio(), bar.size.y)), Color(0.35, 0.85, 0.45))
	_text(font, bar.position + Vector2(0.0, 16.0), bar.size.x, "%d / %d" % [ceilf(hero.hp), hero.max_hp], 15, Color.WHITE)
	var xp_bar := Rect2(bar.position + Vector2(0.0, 26.0), Vector2(bar.size.x, 6.0))
	var xp_ratio := 1.0 if hero.level >= Hero.MAX_LEVEL else float(hero.xp) / hero.xp_to_next()
	draw_rect(xp_bar.grow(1.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(xp_bar.position, Vector2(xp_bar.size.x * xp_ratio, xp_bar.size.y)), Color(0.75, 0.6, 1.0))
	draw_string(font, bar.position + Vector2(0.0, -10.0), "%s   Lv %d" % [hero.data.display_name, hero.level],
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17)
	draw_string(font, bar.position + Vector2(0.0, -10.0), "%d gold" % hero.gold,
			HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x, 17, Color(1.0, 0.85, 0.35))

	if not hero.alive and arena.winner == -1:
		_text(font, Vector2(mid - 400.0, size.y * 0.42), 800.0,
				"Respawning in %d" % ceili(hero.respawn_left), 40, Color.WHITE)


func _text(font: Font, baseline_left: Vector2, width: float, text: String, font_size: int, color: Color) -> void:
	draw_string(font, baseline_left, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
