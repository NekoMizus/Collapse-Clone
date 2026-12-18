extends Control

const Choice := preload("res://game/menu/menu_choice.gd")
const ChoiceScene := preload("res://game/menu/menu_choice.tscn")
const SERIF := preload("res://assets/fonts/DejaVuSerif-Bold.ttf")
const VolumeRow := preload("res://game/menu/volume_row.tscn")
const SELECT_CHIME := preload("res://assets/audio/menu_select.wav")
const BACK_CHIME := preload("res://assets/audio/menu_back.wav")
const VOLUME_LABELS := {&"Master": "Master", &"Music": "Music", &"SFX": "Sound effects"}
enum Page { HOME, SLOTS, STYLES, LEVELS, SETTINGS }

@export var styles: Array[ArcadeStyle]

@onready var choices: VBoxContainer = %Choices
var profile := PlayerProfile
var page := Page.HOME
var style: ArcadeStyle
var game: Control


func _ready() -> void:
	$Page/Back.pressed.connect(_back)
	$Page/Back.mouse_entered.connect($HoverSparkle.play)
	$BeamTimer.timeout.connect($MagicBeam.play)
	profile.save_failed.connect(_show_save_error)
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
	$Page/Back.visible = not home
	$Page/Subtitle.visible = not home
	$Page/Title.add_theme_font_size_override("font_size", 68 if home else 54)
	$Page/Body.offset_top = 309 if home else 260
	$Page/Body.scroll_vertical = 0
	var targets: Array[Control] = []
	match page:
		Page.HOME:
			$Page/Title.text = "Pocket Parade"
			targets.append(_choice("Story mode", "Explore Alderfall Wood with Yui and Kuro.",
					Choice.Motif.STORY, 0, _show_page.bind(Page.SLOTS)))
			targets.append(_choice("Arcade mode", "Clear rising rows and unlock new levels.",
					Choice.Motif.ARCADE, 1, _show_page.bind(Page.STYLES)))
			targets.append(_choice("Settings", "Adjust music and sound effects.",
					Choice.Motif.SETTINGS, 2, _show_page.bind(Page.SETTINGS)))
		Page.SLOTS:
			_heading("Story mode", "Choose a save slot")
			for i in profile.SLOT_COUNT:
				var slot := i + 1
				var saved := profile.story_slot(slot)
				var heading := "Start a new story" if saved.is_empty() else "Continue story"
				var detail := "Empty save slot"
				if not saved.is_empty():
					var forest: Dictionary = saved.get("forest", {})
					var cleared: int = forest.get("defeated", []).size()
					var total: int = cleared + forest.get("enemies", {}).size()
					detail = "Alderfall Wood  ·  %d/%d encounters cleared" % [cleared, total]
				var button := _choice(heading, detail, Choice.Motif.SLOT, i, _start_story.bind(slot))
				button.slot_number = slot
				button.accessibility_name = "Slot %d. %s. %s" % [slot, heading, detail]
				targets.append(button)
		Page.STYLES:
			_heading("Arcade mode", "Choose a game style")
			for series in styles:
				var detail := "%d levels  ·  %d cleared" % [series.level_count, profile.levels_cleared(series.id)]
				targets.append(_choice(series.title, detail, Choice.Motif.ARCADE, 1, _select_style.bind(series)))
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
			_heading("Settings", "Volume")
			for bus: StringName in VOLUME_LABELS:
				targets.append(_volume_control(bus))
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


func _choice(heading: String, detail: String, motif: Choice.Motif, accent: int, action: Callable) -> Choice:
	var button := ChoiceScene.instantiate() as Choice
	button.theme_type_variation = &"RaiseButton"
	button.configure(heading, detail, motif, accent)
	button.pressed.connect(_play_navigation_chime.bind(SELECT_CHIME))
	button.pressed.connect(action)
	choices.add_child(button)
	return button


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
	tile.accessibility_name = "Level %d. %s" % [level, status]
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
	caption.text = status
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("#776775") if locked else Color("#466354"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 51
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


func _start_story(slot: int) -> void:
	var story = load("res://game/story/story.tscn").instantiate()
	story.slot_number = slot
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


func _enter_game(scene: Control) -> void:
	$BeamTimer.stop()
	$MagicBeam.stop()
	$HoverSparkle.stop()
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
	$MenuMusic.play()
	$BeamTimer.start()


func _back() -> void:
	match page:
		Page.SLOTS: _show_page(Page.HOME, 0)
		Page.STYLES: _show_page(Page.HOME, 1)
		Page.SETTINGS: _show_page(Page.HOME, 2)
		Page.LEVELS: _show_page(Page.STYLES, styles.find(style))
		_: return
	_play_navigation_chime(BACK_CHIME)


func _unhandled_input(event: InputEvent) -> void:
	if not game and page != Page.HOME and event.is_action_pressed(&"ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _show_save_error(message: String) -> void:
	$SaveError.dialog_text = message
	$SaveError.popup_centered()
