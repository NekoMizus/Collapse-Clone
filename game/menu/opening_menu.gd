extends Control

const Choice := preload("res://game/menu/menu_choice.gd")
const Puzzles := preload("res://game/arcade/puzzle_levels.gd")
const ChoiceScene := preload("res://game/menu/menu_choice.tscn")
const DeleteButton := preload("res://game/menu/delete_button.tscn")
const SERIF := preload("res://assets/fonts/DejaVuSerif-Bold.ttf")
const VolumeRow := preload("res://game/menu/volume_row.tscn")
const SELECT_CHIME := preload("res://assets/audio/menu/menu_select.wav")
const BACK_CHIME := preload("res://assets/audio/menu/menu_back.wav")
const VOLUME_LABELS := {&"Master": "Master", &"Music": "Music", &"SFX": "Sound effects"}
const STYLE_COLUMNS := 3
const DIFFICULTIES := {
	StoryDifficulty.Mode.EASY: {
		"detail": "Original enemy stats and row speed.",
		"monster": preload("res://assets/overworld/monsters/slime_green.tres"), "accent": 1,
	},
	StoryDifficulty.Mode.NORMAL: {
		"detail": "1.5× enemy HP and row speed in most battles.",
		"monster": preload("res://assets/overworld/monsters/slime_blue.tres"), "accent": 2,
	},
	StoryDifficulty.Mode.HARD: {
		"detail": "3× enemy HP and row speed in most battles.",
		"monster": preload("res://assets/overworld/monsters/slime_red.tres"), "accent": 0,
	},
	StoryDifficulty.Mode.SCALED: {
		"detail": "Foes and row speed track your team’s levels.",
		"monster": preload("res://assets/overworld/monsters/wolf.tres"), "accent": 1,
	},
	StoryDifficulty.Mode.ADAPTIVE: {
		"detail": "Scales with your team and how well you play.",
		"monster": preload("res://assets/overworld/monsters/alpha.tres"), "accent": 2,
	},
}
enum Page { HOME, SLOTS, STYLES, LEVELS, SETTINGS, DIFFICULTY }

@export var styles: Array[ArcadeStyle]

@onready var choices: VBoxContainer = %Choices
@onready var confirm_delete: ConfirmationDialog = $ConfirmDelete
var profile := PlayerProfile
var page := Page.HOME
var style: ArcadeStyle
var game: Control
var _slot_to_delete := 0
var _difficulty_slot := 0


func _ready() -> void:
	$Page/Back.pressed.connect(_back)
	$Page/Back.mouse_entered.connect($HoverSparkle.play)
	$BeamTimer.timeout.connect($MagicBeam.play)
	profile.save_failed.connect(_show_save_error)
	confirm_delete.confirmed.connect(_confirm_deletion)
	$ConfirmExit.confirmed.connect(_exit_game)
	_show_page(Page.HOME)


func _show_page(next: Page, focus_index := 0) -> void:
	if page == Page.SETTINGS:
		$EffectPreview.stop()
		profile.flush()
	page = next
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	var home := page == Page.HOME
	$Page.home = home
	$Page/Keys.visible = home
	$Page/Back.text = "Exit game" if home else "‹   Back"
	$Page/Subtitle.visible = not home
	$Page/Title.add_theme_font_size_override("font_size", 68 if home else 54)
	var compact := page in [Page.SETTINGS, Page.DIFFICULTY, Page.STYLES]
	var inset := 80 if page == Page.STYLES else 190
	$Page/Body.offset_left = inset
	$Page/Body.offset_right = $Page.size.x - inset
	$Page/Body.offset_top = 296 if home else (232 if compact else 260)
	choices.add_theme_constant_override("separation", 8 if compact or home else 14)
	$Page/Body.scroll_vertical = 0
	var targets: Array[Control] = []
	match page:
		Page.HOME:
			$Page/Title.text = "Pocket Parade"
			targets.append(_choice(choices, "Story mode", "Explore Alderfall Wood with Yui and Kuro.",
					Choice.Motif.STORY, 0, _show_page.bind(Page.SLOTS)))
			targets.append(_choice(choices, "Arcade mode", "Clear blocks and unlock new levels.",
					Choice.Motif.ARCADE, 1, _show_page.bind(Page.STYLES)))
			var practice := _choice(choices, "Battle mode", "Practice against any enemy or boss.",
					Choice.Motif.DIFFICULTY, 0, _start_practice)
			practice.set_monster(preload("res://assets/overworld/monsters/slime_red.tres"))
			targets.append(practice)
			targets.append(_choice(choices, "Settings", "Adjust volume, Story difficulty and save data.",
					Choice.Motif.SETTINGS, 2, _show_page.bind(Page.SETTINGS)))
			for card in targets:
				card.use_compact_layout()
		Page.SLOTS:
			_heading("Story mode", "Choose a save slot")
			for i in profile.SLOT_COUNT:
				targets.append(_story_slot_row(i + 1))
		Page.DIFFICULTY:
			var saved := profile.story_slot(_difficulty_slot)
			focus_index = StoryDifficulty.saved_mode(saved)
			var action := "Choose a difficulty to start" if saved.is_empty() else "Change difficulty"
			_heading("Story difficulty", "Slot %d   ·   %s" % [_difficulty_slot, action])
			for mode in StoryDifficulty.Mode.values():
				var title: String = StoryDifficulty.NAMES[mode]
				if mode == focus_index:
					title += "  ·  Default" if saved.is_empty() else "  ·  Current"
				var option: Dictionary = DIFFICULTIES[mode]
				var card := _choice(choices, title, option.detail, Choice.Motif.DIFFICULTY,
						option.accent, _select_difficulty.bind(mode))
				card.set_monster(option.monster)
				targets.append(card)
		Page.STYLES:
			_heading("Arcade mode", "Choose a game style")
			var cards := HFlowContainer.new()
			cards.alignment = FlowContainer.ALIGNMENT_CENTER
			cards.add_theme_constant_override("h_separation", 14)
			cards.add_theme_constant_override("v_separation", 14)
			choices.add_child(cards)
			for series in styles:
				var pace := "Row per clear" if series.rise_on_clear else "Timed rows"
				if series.drop_on_clear:
					pace = "Timed rows + drops"
				elif series.is_puzzle:
					pace = "Limited clicks"
				elif series.two_sided:
					pace = "Top + bottom rows"
				elif series.id == &"slider":
					pace = "Sliding rows"
				elif series.flip_gravity:
					pace = "Flip every %d turns" % ClassicRound.TURNS_PER_FLIP
				elif series.id == &"shuffle":
					pace = "Mix after each clear"
				var detail := "%s\n%d of %d levels cleared" % [pace, profile.levels_cleared(series.id), series.level_count]
				var card := _choice(cards, series.title, detail, Choice.Motif.ARCADE, 1, _select_style.bind(series))
				card.use_style_layout()
				# Centered rows can put a diagonal card closer than the next card across.
				card.focus_neighbor_left = ^"."
				card.focus_neighbor_right = ^"."
				if targets.size() % STYLE_COLUMNS != 0:
					var previous := targets.back() as Control
					previous.focus_neighbor_right = previous.get_path_to(card)
					card.focus_neighbor_left = card.get_path_to(previous)
				targets.append(card)
		Page.LEVELS:
			var cleared := mini(profile.levels_cleared(style.id), style.level_count)
			_heading(style.title, "Choose a level   ·   %d of %d cleared" % [cleared, style.level_count])
			var grid := GridContainer.new()
			grid.columns = 4
			grid.add_theme_constant_override("h_separation", 12)
			grid.add_theme_constant_override("v_separation", 12)
			choices.add_child(grid)
			for level in range(1, style.level_count + 1):
				targets.append(_level_tile(grid, level, cleared))
			focus_index = mini(cleared, style.level_count - 1)
		Page.SETTINGS:
			_heading("Settings", "Volume and save data")
			for bus: StringName in VOLUME_LABELS:
				targets.append(_volume_control(bus))
			_difficulty_controls(targets)
			var delete_all := DeleteButton.instantiate() as Button
			delete_all.text = "Delete all save data"
			delete_all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			delete_all.custom_minimum_size.x = 226
			delete_all.pressed.connect(_request_deletion)
			choices.add_child(delete_all)
			targets.append(delete_all)
	for target in targets:
		if target is BaseButton and target.disabled:
			continue
		target.mouse_entered.connect($HoverSparkle.play)
	if not targets.is_empty():
		targets[clampi(focus_index, 0, targets.size() - 1)].grab_focus()


func _heading(title: String, subtitle: String) -> void:
	$Page/Title.text = title
	$Page/Subtitle.text = subtitle


func _play_navigation_chime(chime: AudioStream) -> void:
	$HoverSparkle.stop()
	$NavigationSound.stream = chime
	$NavigationSound.play()


func _choice(parent: Container, heading: String, detail: String, motif: Choice.Motif, accent: int, action: Callable) -> Choice:
	var button := ChoiceScene.instantiate() as Choice
	button.theme_type_variation = &"RaiseButton"
	button.configure(heading, detail, motif, accent)
	button.pressed.connect(_play_navigation_chime.bind(SELECT_CHIME))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _story_slot_row(slot: int) -> Choice:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	choices.add_child(row)
	var saved := profile.story_slot(slot)
	var heading := "Start a new story"
	var action := _open_difficulty.bind(slot)
	if not saved.is_empty():
		heading = "Continue story · " + StoryDifficulty.NAMES[StoryDifficulty.saved_mode(saved)]
		action = _start_story.bind(slot)
	var detail := "Empty save slot"
	if saved.get("rescue_seen", false):
		var guild: Dictionary = saved.get("guild", {})
		detail = "Adventurers’ Guild  ·  " + guild.get("room", "Yui’s Room")
		if saved.get("location") == "town":
			detail = "Southgate"
		elif saved.get("location") in ["house", "holt", "bakery"]:
			detail = "Southgate  ·  " + guild.room
		elif saved.get("location") == "den":
			detail = "Bear Cave"
		elif saved.get("location") == "beach":
			detail = "Shellbell Beach"
		elif saved.get("location") == "mountain":
			detail = "White Wolf Mountain"
		elif saved.get("location") == "wood":
			detail = "Alderfall Wood"
	elif not saved.is_empty():
		var forest: Dictionary = saved.get("forest", {})
		var cleared: int = forest.get("cleared_slimes", forest.get("defeated", []).size())
		var total: int = forest.get("total_slimes", cleared + forest.get("enemies", {}).size())
		detail = "Alderfall Wood  ·  %d/%d cleared" % [cleared, total]
	var button := _choice(row, heading, detail, Choice.Motif.SLOT, slot - 1, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.slot_number = slot
	button.accessibility_name = "Slot %d. %s. %s" % [slot, heading, detail]
	if not saved.is_empty():
		button.get_node("Heading").add_theme_font_size_override("font_size", 18)
		var delete := DeleteButton.instantiate() as Button
		delete.accessibility_name = "Delete story in slot %d" % slot
		delete.pressed.connect(_request_deletion.bind(slot))
		delete.mouse_entered.connect($HoverSparkle.play)
		row.add_child(delete)
	return button


func _request_deletion(slot := 0) -> void:
	_slot_to_delete = slot
	if slot > 0:
		confirm_delete.title = "Delete story in slot %d?" % slot
		confirm_delete.dialog_text = "All story progress in slot %d will be permanently deleted." % slot
		confirm_delete.ok_button_text = "Delete story"
	else:
		confirm_delete.title = "Delete all save data?"
		confirm_delete.dialog_text = "Permanently delete every Story save and all Arcade progress?\nAll volume settings will return to 100%."
		confirm_delete.ok_button_text = "Delete all save data"
	_show_confirmation(confirm_delete)


func _show_confirmation(dialog: ConfirmationDialog) -> void:
	_play_navigation_chime(SELECT_CHIME)
	dialog.reset_size()
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()


func _confirm_deletion() -> void:
	if page == Page.SLOTS and profile.delete_story(_slot_to_delete):
		_show_page(Page.SLOTS, _slot_to_delete - 1)
	elif page == Page.SETTINGS and _slot_to_delete == 0 and profile.delete_all_save_data():
		_show_page(Page.SETTINGS)
		$Page/Subtitle.text = "All save data deleted"


func _select_style(selected: ArcadeStyle) -> void:
	style = selected
	_show_page(Page.LEVELS)


func _level_tile(grid: GridContainer, level: int, cleared: int) -> Button:
	var tile := Button.new()
	var locked := level > cleared + 1
	var status := "Locked" if locked else ("Cleared" if level <= cleared else "Play")
	tile.custom_minimum_size = Vector2(0, 88)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.theme_type_variation = &"RaiseButton"
	tile.disabled = locked
	if locked:
		tile.focus_mode = Control.FOCUS_NONE
	var tutorial := level == 1 and not style.is_puzzle
	tile.accessibility_name = "Level 1 tutorial. %s" % status if tutorial else "Level %d. %s" % [level, status]
	tile.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	tile.add_theme_stylebox_override("disabled", Choice.paper(Color("#eee8e6"), Color("#d7cbcd")))
	tile.add_theme_stylebox_override("normal", Choice.paper(Choice.FILLS[1], Choice.BORDERS[1]))
	tile.add_theme_stylebox_override("hover", Choice.paper(Color("#f0f7ea"), Choice.INK))
	tile.pressed.connect(_play_navigation_chime.bind(SELECT_CHIME))
	tile.pressed.connect(_start_level.bind(level))
	grid.add_child(tile)
	var number := Label.new()
	number.text = "%02d" % level
	number.add_theme_font_override("font", SERIF)
	number.add_theme_font_size_override("font_size", 28)
	number.add_theme_color_override("font_color", Color("#867681") if locked else Choice.INK)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(number)
	number.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	number.offset_top = 8
	var caption := Label.new()
	caption.text = ("Tutorial ✓" if cleared else "Tutorial") if tutorial else status
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("#776775") if locked else Color("#466354"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 51
	if style.is_puzzle:
		var picture: Dictionary = Puzzles.LEVELS[level - 1]
		tile.tooltip_text = "%s  ·  %d clicks" % [picture.title, picture.clicks]
		tile.accessibility_name += ". " + tile.tooltip_text
		var preview := TextureRect.new()
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.texture = Puzzles.thumbnail(level)
		preview.position = Vector2(11, 20)
		preview.size = Vector2(36, 48)
		preview.modulate.a = 0.55 if locked else 1.0
		tile.add_child(preview)
		number.offset_left = 44
		caption.offset_left = 44
	return tile


func _volume_control(bus: StringName) -> HSlider:
	var row := VolumeRow.instantiate()
	choices.add_child(row)
	row.get_node("Heading").text = VOLUME_LABELS[bus]
	var percent: Label = row.get_node("Percent")
	var slider: HSlider = row.get_node("Slider")
	slider.accessibility_name = VOLUME_LABELS[bus] + " volume"
	slider.value = profile.volume(bus)
	percent.text = "%d%%" % int(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		profile.set_volume(bus, roundi(value))
		percent.text = "%d%%" % roundi(value)
		if bus == &"SFX" and not $EffectPreview.playing:
			$EffectPreview.play()
	)
	return slider


func _difficulty_controls(targets: Array[Control]) -> void:
	var title := Label.new()
	title.text = "Story difficulty"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", SERIF)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Choice.INK)
	choices.add_child(title)
	var slots := HBoxContainer.new()
	slots.name = "Difficulty"
	slots.add_theme_constant_override("separation", 10)
	choices.add_child(slots)
	for i in profile.SLOT_COUNT:
		var slot := i + 1
		var saved := profile.story_slot(slot)
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 46
		button.theme_type_variation = &"RaiseButton"
		button.disabled = saved.is_empty()
		var label: String = "Empty" if button.disabled else StoryDifficulty.NAMES[StoryDifficulty.saved_mode(saved)]
		button.text = "Slot %d · %s" % [slot, label]
		button.accessibility_name = "Story difficulty, slot %d, %s" % [slot, label]
		button.add_theme_stylebox_override("disabled", Choice.paper(Color("#eee8e6"), Color("#d7cbcd")))
		button.add_theme_color_override("font_disabled_color", Color("#806f78"))
		button.add_theme_stylebox_override("normal", Choice.paper(Choice.FILLS[i], Choice.BORDERS[i]))
		button.add_theme_stylebox_override("hover", Choice.paper(Choice.FILLS[i].lightened(0.28), Choice.INK))
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			button.add_theme_color_override(state, Choice.INK)
		if button.disabled:
			button.focus_mode = Control.FOCUS_NONE
		else:
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.pressed.connect(_play_navigation_chime.bind(SELECT_CHIME))
			button.pressed.connect(_open_difficulty.bind(slot))
		slots.add_child(button)
		targets.append(button)


func _open_difficulty(slot: int) -> void:
	_difficulty_slot = slot
	_show_page(Page.DIFFICULTY)


func _select_difficulty(mode: StoryDifficulty.Mode) -> void:
	var saved := profile.story_slot(_difficulty_slot)
	if saved.is_empty():
		_start_story(_difficulty_slot, mode)
		return
	profile.save_story(_difficulty_slot, saved.merged({"difficulty": mode}, true))
	_show_page(Page.SETTINGS, VOLUME_LABELS.size() + _difficulty_slot - 1)


func _start_story(slot: int, mode := StoryDifficulty.Mode.NORMAL) -> void:
	var story = load("res://game/story/story.tscn").instantiate()
	story.slot_number = slot
	story.difficulty = mode
	story.profile = profile
	story.return_requested.connect(_return_from_game.bind(Page.SLOTS, slot - 1))
	_enter_game(story)


func _start_level(level: int) -> void:
	if level < 1 or level > mini(style.level_count, profile.levels_cleared(style.id) + 1):
		return
	var arcade = style.scene.instantiate()
	arcade.style = style
	arcade.level = level
	arcade.level_cleared.connect(profile.record_clear.bind(style.id, level))
	arcade.return_requested.connect(_return_from_game.bind(Page.LEVELS, 0))
	_enter_game(arcade)


func _start_practice() -> void:
	var practice = load("res://game/practice/practice_mode.tscn").instantiate()
	practice.return_requested.connect(_return_from_game.bind(Page.HOME, 2))
	practice.fighting_changed.connect($MenuMusic.set_stream_paused)
	_enter_game(practice, true)


func _enter_game(scene: Control, keep_music := false) -> void:
	$BeamTimer.stop()
	$MagicBeam.stop()
	$HoverSparkle.stop()
	if not keep_music:
		$MenuMusic.stop()
	$Page.hide()
	$Paper.hide()
	game = scene
	add_child(game)


func _return_from_game(destination: Page, focus_index: int) -> void:
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.hide()
	game.queue_free()
	game = null
	$Paper.show()
	$Page.show()
	_show_page(destination, focus_index)
	_play_navigation_chime(BACK_CHIME)
	if not $MenuMusic.playing:
		$MenuMusic.play()
	$BeamTimer.start()


func _back() -> void:
	match page:
		Page.HOME:
			_show_confirmation($ConfirmExit)
			return
		Page.SLOTS: _show_page(Page.HOME, 0)
		Page.STYLES: _show_page(Page.HOME, 1)
		Page.SETTINGS: _show_page(Page.HOME, 3)
		Page.DIFFICULTY:
			if profile.story_slot(_difficulty_slot).is_empty():
				_show_page(Page.SLOTS, _difficulty_slot - 1)
			else:
				_show_page(Page.SETTINGS, VOLUME_LABELS.size() + _difficulty_slot - 1)
		Page.LEVELS: _show_page(Page.STYLES, styles.find(style))
		_: return
	_play_navigation_chime(BACK_CHIME)


func _exit_game() -> void:
	if not profile.flush():
		return
	# Let the audio mixer release the menu sounds while the page fades out.
	process_mode = Node.PROCESS_MODE_DISABLED
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
	var fade := get_tree().create_tween()
	fade.tween_property($Page, "modulate:a", 0.0, 0.15)
	fade.tween_callback(get_tree().quit)


func _unhandled_input(event: InputEvent) -> void:
	if not game and page != Page.HOME and event.is_action_pressed(&"ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _show_save_error(message: String) -> void:
	$SaveError.dialog_text = message
	$SaveError.popup_centered()
