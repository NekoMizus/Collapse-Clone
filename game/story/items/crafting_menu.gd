extends ColorRect

signal item_crafted
signal close_requested

const Row := preload("res://game/story/items/crafting_row.tscn")
const Ingredient := preload("res://game/story/items/crafting_ingredient.tscn")
const Shop := StoryParty.Shop
const ENOUGH := Color("#26654d")
const SHORT := Color("#ac3656")
const SOURCES := {
	&"gelatin": "Alderfall slimes",
	&"white_wolf_pelt": "White wolves",
	&"bat_wings": "Cave bats",
	&"feather": "Beach seagulls",
	&"snake_venom": "Cave snakes",
	&"silver_whisker": "White wolves",
	&"crab_claw": "Beach crabs",
	&"shell": "Hermit crabs",
	&"snake_hide": "Cave snakes",
	&"bear_hide": "Cave bears",
	&"frostfang": "White wolves",
	&"bear_claw": "Cave bears",
}
const NOTES := {
	&"mint_salve": "I picked the mint this morning.",
	&"bandage": "I brushed out all the burrs.",
	&"mana_potion": "See the little spark inside?",
	&"star_elixir": "Shake it for a meteor shower!",
	&"coral_axe": "Mind the other edge, too!",
	&"tide_shield": "Hold it up to your ear.",
	&"scale_mail": "I lined it with the soft side in.",
	&"frost_saber": "Keep it away from the soup!",
}

@onready var close: Button = $Paper/Close
@onready var recipes: VBoxContainer = $Paper/Recipes
var party: StoryParty
var shop: Shop


func _ready() -> void:
	close.pressed.connect(close_requested.emit)


func _set_up_counter() -> void:
	for row in recipes.get_children():
		row.free()
	var forge := shop == Shop.BLACKSMITH
	$Paper/Title.text = "Flint’s Forge" if forge else "Ivy’s Apothecary"
	$Paper/Product.text = "GEAR" if forge else "MEDICINE"
	$Paper/Ingredients.text = "MATERIALS" if forge else "INGREDIENTS"
	for product: StringName in StoryParty.RECIPES[shop]:
		var row := Row.instantiate()
		var item := StoryParty.ITEM_DATABASE[product]
		var recipe: Dictionary = StoryParty.RECIPES[shop][product]
		row.name = product
		row.get_node("Title").text = item.display_name
		row.get_node("Effect").text = item.effect_text()
		row.get_node("Icon").texture = item.icon
		row.get_node("Price/Fee").text = str(recipe.fee)
		row.get_node("Make").text = "Forge one" if forge else "Make one"
		row.get_node("Make").pressed.connect(_make.bind(product))
		recipes.add_child(row)
		for ingredient: StringName in recipe.ingredients:
			var entry := Ingredient.instantiate()
			var material := StoryParty.ITEM_DATABASE[ingredient]
			entry.name = ingredient
			entry.get_node("Icon").texture = material.icon
			entry.get_node("Title").text = material.display_name
			entry.get_node("Source").text = SOURCES[ingredient]
			row.get_node("Ingredients").add_child(entry)


func open_for(story_party: StoryParty, counter: Shop, portrait: Texture2D) -> void:
	party = story_party
	if shop != counter or recipes.get_child_count() == 0:
		shop = counter
		_set_up_counter()
	$Paper/Stamp/Host.texture = portrait
	if shop == Shop.BLACKSMITH:
		$Paper/Message.text = "I’ll use the spares in your bag. What shall we forge?"
	else:
		$Paper/Message.text = "Bring me the ingredients and I’ll mix up a dose."
	show()
	_refresh()
	var can_afford := false
	for row in recipes.get_children():
		var button: Button = row.get_node("Make")
		if party.coins >= StoryParty.RECIPES[shop][row.name].fee:
			can_afford = true
		if not button.disabled:
			button.grab_focus()
			return
	if not can_afford:
		$Paper/Message.text = "Short on coins? Sell spare items on the Guild bench overnight."
	close.grab_focus()


func _refresh() -> void:
	$Paper/Wallet/Balance.text = StoryParty.coin_text(party.coins)
	for row in recipes.get_children():
		var item := StoryParty.ITEM_DATABASE[row.name]
		var recipe: Dictionary = StoryParty.RECIPES[shop][row.name]
		var fee: Label = row.get_node("Price/Fee")
		fee.add_theme_color_override("font_color", ENOUGH if party.coins >= recipe.fee else SHORT)
		var details := PackedStringArray()
		for entry in row.get_node("Ingredients").get_children():
			var have := party.item_count(entry.name)
			var need: int = recipe.ingredients[entry.name]
			var count: Label = entry.get_node("Count")
			count.text = "%d / %d" % [have, need]
			count.add_theme_color_override("font_color", ENOUGH if have >= need else SHORT)
			details.append("%s, have %d of %d" % [entry.get_node("Title").text, have, need])
		row.get_node("Stock").text = "In bag  ×%d" % party.item_count(row.name)
		var button: Button = row.get_node("Make")
		button.disabled = not party.can_craft(shop, row.name)
		button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		button.accessibility_name = "%s %s for %s" % [button.text, item.display_name, StoryParty.coin_text(recipe.fee)]
		button.accessibility_description = "%s. You have %s. %s." % [
			item.effect_text().trim_suffix("."), StoryParty.coin_text(party.coins), ". ".join(details)]
		var shortfall: int = recipe.fee - party.coins
		button.tooltip_text = "Short by %s" % StoryParty.coin_text(shortfall) if shortfall > 0 else ""


func _make(product: StringName) -> void:
	if not visible or not party.craft(shop, product):
		return
	_refresh()
	$Paper/Message.text = "One %s in your bag! %s" % [StoryParty.ITEM_DATABASE[product].display_name, NOTES[product]]
	$Chime.play()
	item_crafted.emit()
	# A second press should never buy a different item.
	if not party.can_craft(shop, product):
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
