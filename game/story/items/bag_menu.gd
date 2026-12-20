extends ColorRect

signal display_changed
signal close_requested
signal item_used(character: int, healed: int)

const Slot := preload("res://game/story/items/bag_slot.tscn")
const BoardView := preload("res://game/board.gd")

var at_bench := false
var party: StoryParty
var items: Array[StringName] = []
var selected: StringName
var targets: Dictionary[int, Button] = {}


func _ready() -> void:
	$Card/Sale/List.pressed.connect(_transfer.bind(true))
	$Card/Sale/Reclaim.pressed.connect(_transfer.bind(false))
	%Close.pressed.connect(close_requested.emit)
	for index in StoryParty.BAG_SLOTS:
		var slot: Button = Slot.instantiate()
		slot.pressed.connect(_select_slot.bind(index))
		%Slots.add_child(slot)
	for character in StoryParty.ROSTER:
		var button := Button.new()
		button.icon = BoardView.NORMAL[character - 1]
		button.custom_minimum_size.y = 40
		button.theme_type_variation = &"ItemSlot"
		button.pressed.connect(_use_on.bind(character))
		%Targets.add_child(button)
		targets[character] = button


func open_for(story_party: StoryParty, selling := false) -> void:
	at_bench = selling
	$Card/Title.text = "Bench" if at_bench else "Bag"
	$Card/Sale.hide()
	party = story_party
	selected = &""
	%Recovery.text = "%d coins" % party.coins if party.coins else ""
	show()
	_refresh()


func _refresh(preferred_target: Button = null) -> void:
	items = party.held_items()
	if at_bench:
		for item in party.display:
			if item not in items:
				items.append(item)
		%Recovery.text = "%d coins    •    Tonight +%d" % [party.coins, party.display_value()]
	for index in StoryParty.BAG_SLOTS:
		var slot: Button = %Slots.get_child(index)
		slot.disabled = index >= items.size()
		slot.focus_mode = FOCUS_NONE if slot.disabled else FOCUS_ALL
		slot.mouse_default_cursor_shape = CURSOR_ARROW if slot.disabled else CURSOR_POINTING_HAND
		slot.set_pressed_no_signal(false)
		if slot.disabled:
			slot.get_node("Icon").texture = null
			slot.get_node("Count").text = ""
			slot.accessibility_name = "Empty slot"
			slot.tooltip_text = ""
		else:
			var item := StoryParty.ITEM_DATABASE[items[index]]
			var count := party.item_count(items[index])
			slot.get_node("Icon").texture = item.icon
			slot.get_node("Count").text = "×%d" % count
			slot.accessibility_name = "%s, quantity %d" % [item.display_name, count]
			slot.tooltip_text = item.display_name
	if items.is_empty():
		selected = &""
		%ItemIcon.texture = null
		%ItemName.text = ""
		%Effect.text = "Your bag is empty."
		%UseOn.hide()
		%Targets.hide()
		%Close.grab_focus()
	else:
		var index := items.find(selected)
		_select_slot(maxi(0, index))
		if index >= 0 and preferred_target and not preferred_target.disabled:
			preferred_target.grab_focus()
		else:
			%Slots.get_child(maxi(0, index)).grab_focus()


func _select_slot(index: int) -> void:
	selected = items[index]
	var item := StoryParty.ITEM_DATABASE[selected]
	for i in items.size():
		%Slots.get_child(i).set_pressed_no_signal(i == index)
	%ItemIcon.texture = item.icon
	%ItemName.text = item.display_name
	var font: Font = %ItemName.get_theme_font("font")
	if font.get_string_size(item.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 182:
		%ItemName.add_theme_font_size_override("font_size", 16)
	else:
		%ItemName.add_theme_font_size_override("font_size", 22)
	if at_bench:
		%UseOn.hide()
		%Targets.hide()
		$Card/Sale.show()
		var count := party.item_count(selected)
		var listed: int = party.display.get(selected, 0)
		%Effect.text = "%d coins each" % item.sale_price if item.sale_price else "Keepsake • Not for sale"
		$Card/Sale/Stock.text = "Bag  %d     •     On display  %d" % [count, listed]
		$Card/Sale/List.disabled = count == 0 or not item.sale_price
		$Card/Sale/Reclaim.disabled = listed == 0
		return
	if item.heal_hp == 0:
		%Effect.text = item.description
		%UseOn.hide()
		%Targets.hide()
		return
	%Effect.text = "Restores %d HP." % item.heal_hp
	var can_use := false
	for character in StoryParty.ROSTER:
		var button := targets[character]
		button.visible = party.is_active(character)
		if button.visible:
			var hp := party.member_hp(character)
			button.text = "%s   ♥ %d" % [StoryParty.NAMES[character], hp]
			button.disabled = party.item_healing(selected, character) == 0
			button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
			button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
			button.accessibility_name = "Use %s on %s, %d HP" % [item.display_name, StoryParty.NAMES[character], hp]
			can_use = can_use or not button.disabled
	%UseOn.text = "Use on" if can_use else "Party at full HP"
	%UseOn.show()
	%Targets.show()


func _use_on(character: int) -> void:
	if visible:
		var healed := party.use_item(selected, character)
		if healed > 0:
			item_used.emit(character, healed)
			if visible:
				_refresh(targets[character])
				%Recovery.text = "%s recovered %d HP." % [StoryParty.NAMES[character], healed]


func _transfer(listing: bool) -> void:
	if not at_bench or not visible:
		return
	var moved := party.move_to_display(selected) if listing else party.reclaim(selected)
	if moved:
		display_changed.emit()
		_refresh($Card/Sale/List if listing else $Card/Sale/Reclaim)
