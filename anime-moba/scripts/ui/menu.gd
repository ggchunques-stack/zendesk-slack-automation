extends Control
## Pre-match screen: pick a hero and a bot difficulty, then start.

var _hero_buttons := ButtonGroup.new()
var _difficulty_buttons := ButtonGroup.new()


func _ready() -> void:
	get_tree().paused = false
	if Game.skip_menu:
		# One-shot, so "Menu" on the end screen still brings the menu back.
		Game.skip_menu = false
		get_tree().change_scene_to_file.call_deferred(Game.MAIN_SCENE)
		return
	_build()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.09, 0.12, 0.16)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	centre.add_child(column)

	column.add_child(_label("ANIME MOBA", 56))
	column.add_child(_label("1v1 lane  ·  first nexus to fall loses", 18, Color(1, 1, 1, 0.6)))
	column.add_child(_label("Choose your hero", 22))

	var hero_row := _row()
	column.add_child(hero_row)
	for path in Game.HERO_PATHS:
		var data := Game.load_hero(path)
		var skills: Array[String] = []
		for info in data.abilities:
			skills.append(info.display_name)
		var button := _toggle("%s\n%s\n\n%s" % [data.display_name, data.title, "\n".join(skills)],
				_hero_buttons, Vector2(280.0, 190.0), 18)
		button.set_meta("path", path)
		button.button_pressed = path == Game.player_hero_path
		button.add_theme_color_override("font_color", data.color.lerp(Color.WHITE, 0.5))
		button.add_theme_color_override("font_pressed_color", data.color.lerp(Color.WHITE, 0.2))
		hero_row.add_child(button)

	column.add_child(_label("Bot difficulty", 22))
	var difficulty_row := _row()
	column.add_child(difficulty_row)
	for level in Game.DIFFICULTY_NAMES.size():
		var button := _toggle(Game.DIFFICULTY_NAMES[level], _difficulty_buttons, Vector2(150.0, 56.0), 20)
		button.set_meta("level", level)
		button.button_pressed = level == Game.bot_difficulty
		difficulty_row.add_child(button)

	var start_row := _row()
	column.add_child(start_row)
	start_row.add_child(_action("Start match", func(): _start(false)))
	start_row.add_child(_action("Watch bot vs bot", func(): _start(true)))


func _start(spectate: bool) -> void:
	var hero_button := _hero_buttons.get_pressed_button()
	var difficulty_button := _difficulty_buttons.get_pressed_button()
	if hero_button != null:
		Game.player_hero_path = hero_button.get_meta("path")
	if difficulty_button != null:
		Game.bot_difficulty = difficulty_button.get_meta("level")
	# The bot takes a random hero the player did not pick.
	var others: Array[String] = []
	for path in Game.HERO_PATHS:
		if path != Game.player_hero_path:
			others.append(path)
	Game.bot_hero_path = others.pick_random() if not others.is_empty() else Game.player_hero_path
	Game.spectate = spectate
	get_tree().change_scene_to_file.call_deferred(Game.MAIN_SCENE)


func _label(text: String, font_size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	return row


func _toggle(text: String, group: ButtonGroup, min_size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", font_size)
	# Make the current choice obvious.
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color(0.15, 0.22, 0.33)
	selected.border_color = Color(0.45, 0.72, 1.0)
	selected.set_border_width_all(3)
	selected.set_corner_radius_all(6)
	selected.set_content_margin_all(8.0)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	return button


func _action(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240.0, 68.0)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	return button
