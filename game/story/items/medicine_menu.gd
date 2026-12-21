extends ColorRect

signal medicine_made
signal close_requested

const Row := preload("res://game/story/items/medicine_row.tscn")
const Ingredient := preload("res://game/story/items/medicine_ingredient.tscn")
const SOURCES := {
	&"gelatin": "Alderfall slimes",
	&"white_wolf_pelt": "White wolves",
	&"bat_wings": "Cave bats",
	&"feather": "Beach seagulls",
	&"snake_venom": "Cave snakes",
	&"silver_whisker": "White wolves",
}
const NOTES := {
	&"mint_salve": "I picked the mint this morning.",
	&"bandage": "I brushed out all the burrs.",
	&"mana_potion": "See the little spark inside?",
	&"star_elixir": "Shake it for a meteor shower!",
}

@onready var close: Button = $Paper/Close
@onready var recipes: VBoxContainer = $Paper/Recipes
var party: StoryParty


func _ready() -> void:
	close.pressed.connect(close_requested.emit)
	for medicine: StringName in StoryParty.MEDICINES:
		var row := Row.instantiate()
		var item := StoryParty.ITEM_DATABASE[medicine]
		row.name = medicine
		row.get_node("Title").text = item.display_name
		row.get_node("Effect").text = item.effect_text()
		row.get_node("Icon").texture = item.icon
		row.get_node("Make").pressed.connect(_make.bind(medicine))
		recipes.add_child(row)
		for ingredient: StringName in StoryParty.MEDICINES[medicine]:
			var entry := Ingredient.instantiate()
			var material := StoryParty.ITEM_DATABASE[ingredient]
			entry.name = ingredient
			entry.get_node("Icon").texture = material.icon
			entry.get_node("Title").text = material.display_name
			entry.get_node("Source").text = SOURCES[ingredient]
			row.get_node("Ingredients").add_child(entry)


func open_for(story_party: StoryParty) -> void:
	party = story_party
	show()
	_refresh()
	$Paper/Message.text = "Bring the ingredients and I’ll make your medicine for free!"
	for row in recipes.get_children():
		var button: Button = row.get_node("Make")
		if not button.disabled:
			button.grab_focus()
			return
	close.grab_focus()


func _refresh() -> void:
	for row in recipes.get_children():
		var item := StoryParty.ITEM_DATABASE[row.name]
		var recipe: Dictionary = StoryParty.MEDICINES[row.name]
		var details := PackedStringArray()
		for entry in row.get_node("Ingredients").get_children():
			var have := party.item_count(entry.name)
			var need: int = recipe[entry.name]
			var count: Label = entry.get_node("Count")
			count.text = "%d / %d" % [have, need]
			count.add_theme_color_override("font_color", Color("#26654d") if have >= need else Color("#ac3656"))
			details.append("%s, have %d of %d" % [entry.get_node("Title").text, have, need])
		row.get_node("Stock").text = "In bag  ×%d" % party.item_count(row.name)
		var button: Button = row.get_node("Make")
		button.disabled = not party.can_make_medicine(row.name)
		button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		button.accessibility_name = "Make one %s" % item.display_name
		button.accessibility_description = "%s %s." % [item.effect_text(), ". ".join(details)]


func _make(medicine: StringName) -> void:
	if not visible or not party.make_medicine(medicine):
		return
	_refresh()
	$Paper/Message.text = "One %s in your bag! %s" % [StoryParty.ITEM_DATABASE[medicine].display_name, NOTES[medicine]]
	$Chime.play()
	medicine_made.emit()
	# After the last dose, a second press should never spend a different ingredient.
	if not party.can_make_medicine(medicine):
		close.grab_focus()


func handle_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event is InputEventKey else KEY_NONE
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var focus := get_viewport().gui_get_focus_owner() as Button
	if pad == JOY_BUTTON_B:
		close_requested.emit()
	elif not focus or not is_ancestor_of(focus):
		return
	elif key in [KEY_X, KEY_Z] or pad == JOY_BUTTON_A:
		focus.pressed.emit()
	elif key == KEY_W or pad == JOY_BUTTON_DPAD_UP:
		focus.find_prev_valid_focus().grab_focus()
	elif key == KEY_S or pad == JOY_BUTTON_DPAD_DOWN:
		focus.find_next_valid_focus().grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()
