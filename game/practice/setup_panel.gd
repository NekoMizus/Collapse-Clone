extends Control

const Setup := preload("res://game/practice/practice_setup.gd")
const UI := preload("res://game/practice/practice_ui.gd")
const OPENINGS := ["Neutral", "Player first", "Ambush"]
const PRESETS := {1: "Beginner", 5: "Experienced", 10: "Veteran"}

var setup := Setup.new()
var seed_input := LineEdit.new()
var member_buttons: Dictionary[int, Button] = {}
var level_controls: Dictionary[int, Dictionary] = {}
var difficulty: Button
var opening: Button
var rescue: Button
var specials: Button
var inventory: Button


func _ready() -> void:
	for level in PRESETS:
		UI.button($Presets, "%s   ·   Lv. %d" % [PRESETS[level], level], UI.LILAC, _preset.bind(level))
	UI.label($Team, "Party").custom_minimum_size.x = 155
	for skill in StorySkills.NAMES:
		var title := "HP" if skill == &"hp" else String(skill).capitalize()
		UI.label($Team, "%s  %s" % [StoryBattleRound.SUIT_BY_SKILL[skill], title])
	for member in Setup.MEMBERS:
		var button := UI.button($Team, "", UI.PINK, _toggle_member.bind(member))
		button.custom_minimum_size.x = 155
		member_buttons[member] = button
		level_controls[member] = {}
		for skill in StorySkills.NAMES:
			_add_stepper(member, skill)

	difficulty = UI.button($Options, "", UI.MINT, _next_difficulty)
	opening = UI.button($Options, "", UI.LILAC, _next_opening)
	rescue = UI.button($Options, "", UI.MINT, _toggle_rescue)
	specials = UI.button($Options, "", UI.LILAC, _toggle_specials)
	inventory = UI.button($Options, "", UI.MINT, _toggle_inventory)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	$Options.add_child(row)
	UI.label(row, "Seed")
	seed_input.placeholder_text = "Random"
	seed_input.accessibility_name = "Battle seed, leave empty for random"
	seed_input.max_length = 9
	seed_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	seed_input.clear_button_enabled = true
	seed_input.custom_minimum_size.x = 240
	seed_input.add_theme_stylebox_override("normal", UI.Choice.paper(Color("#fffaf4"), UI.Choice.BORDERS[2]))
	seed_input.add_theme_color_override("font_color", UI.INK)
	seed_input.add_theme_color_override("caret_color", UI.INK)
	seed_input.add_theme_color_override("font_placeholder_color", UI.Choice.INK)
	seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_input.text_changed.connect(_clean_seed)
	seed_input.text_submitted.connect(func(_text): $Battle.grab_focus())
	row.add_child(seed_input)


func _add_stepper(member: int, skill: StringName) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	$Team.add_child(row)
	level_controls[member][skill] = row
	for delta in [-1, 1]:
		var action := _step.bind(member, skill, delta)
		var button := UI.button(row, "−" if delta < 0 else "+", UI.LILAC, action)
		button.accessibility_name = "%s %s %s" % ["Decrease" if delta < 0 else "Increase", StoryParty.NAMES[member], skill]
		if delta < 0:
			UI.label(row, "")


func refresh() -> void:
	for member in Setup.MEMBERS:
		var active := setup.included(member)
		var button := member_buttons[member]
		button.disabled = setup.required(member)
		button.text = ("✓  " if active else "+  ") + StoryParty.NAMES[member]
		button.tooltip_text = "Required for this battle" if button.disabled else "Add or remove companion"
		UI.style(button, UI.PINK if active else UI.LILAC)
		for skill in StorySkills.NAMES:
			var row: HBoxContainer = level_controls[member][skill]
			row.get_child(1).text = str(setup.levels[member][skill]) if active else "–"
			for index in [0, 2]:
				row.get_child(index).disabled = not active
			row.modulate.a = 1.0 if active else 0.5
	difficulty.text = "Difficulty   ·   " + StoryDifficulty.NAMES[setup.difficulty]
	if setup.difficulty == StoryDifficulty.Mode.ADAPTIVE:
		difficulty.text += " (%+d)" % setup.rating
	opening.text = "Opening   ·   " + OPENINGS[setup.opening]
	rescue.text = "Kuro rescue   ·   " + ("On" if setup.rescue else "Off")
	specials.text = "Special meters   ·   " + ("Full" if setup.full_specials else "Empty")
	inventory.text = "Bag   ·   " + ("3 of each consumable" if setup.stocked else "Empty")


func _clean_seed(value: String) -> void:
	var digits := ""
	for character in value:
		if character >= "0" and character <= "9":
			digits += character
	if digits != value:
		var caret := seed_input.caret_column
		seed_input.text = digits
		seed_input.caret_column = maxi(0, caret - (value.length() - digits.length()))


func selected_seed() -> int:
	# A paste and a click on Battle can arrive before the deferred text_changed signal.
	_clean_seed(seed_input.text)
	return randi_range(0, 999999999) if seed_input.text.is_empty() else seed_input.text.to_int()


func _toggle_member(member: int) -> void:
	if member in setup.companions:
		setup.companions.erase(member)
	else:
		setup.companions.append(member)
	refresh()


func _preset(level: int) -> void:
	for member in Setup.MEMBERS:
		if setup.included(member):
			for skill in StorySkills.NAMES:
				setup.levels[member][skill] = level
	refresh()


func _step(member: int, skill: StringName, delta: int) -> void:
	setup.levels[member][skill] = clampi(setup.levels[member][skill] + delta, 1, 99)
	level_controls[member][skill].get_child(1).text = str(setup.levels[member][skill])


func _next_difficulty() -> void:
	setup.difficulty = ((setup.difficulty + 1) % StoryDifficulty.NAMES.size()) as StoryDifficulty.Mode
	refresh()


func _next_opening() -> void:
	setup.opening = ((setup.opening + 1) % OPENINGS.size()) as StoryBattleRound.Opening
	refresh()


func _toggle_rescue() -> void:
	setup.rescue = not setup.rescue
	refresh()


func _toggle_specials() -> void:
	setup.full_specials = not setup.full_specials
	refresh()


func _toggle_inventory() -> void:
	setup.stocked = not setup.stocked
	refresh()
