extends ColorRect

signal slot_requested(character: int, slot: StoryItem.GearSlot)

const GearButton := preload("res://game/story/party/gear_slot.tscn")

var character: int
var slots: Dictionary[int, Button] = {}


func _ready() -> void:
	for slot in StoryItem.SLOT_NAMES:
		var button: Button = GearButton.instantiate()
		button.name = StoryItem.SLOT_NAMES[slot]
		button.get_node("Category").text = button.name
		button.pressed.connect(_request_slot.bind(slot))
		$Sheet/Gear.add_child(button)
		slots[slot] = button


func _request_slot(slot: StoryItem.GearSlot) -> void:
	slot_requested.emit(character, slot)


func open_for(party: StoryParty, member: int, focus_slot := StoryItem.GearSlot.NONE) -> void:
	character = member
	$Sheet.show_member(party, character)
	$Sheet/Carapace.visible = party.shield_bonus() > 0
	$Sheet/GearRule.visible = not $Sheet/Carapace.visible
	for slot in slots:
		var button := slots[slot]
		var item := party.equipped(character, slot)
		var gear := StoryParty.ITEM_DATABASE.get(item) as StoryItem
		button.get_node("Icon").texture = gear.icon if gear else null
		button.get_node("Item").text = gear.display_name if gear else "Empty"
		button.get_node("Bonus").text = "+%d" % gear.gear_bonus if gear else ""
		button.tooltip_text = "Change %s" % button.name.to_lower()
		if gear:
			button.tooltip_text += " • " + gear.bonus_text()
		button.accessibility_name = "%s, %s" % [button.tooltip_text, button.get_node("Item").text]
	show()
	if slots.has(focus_slot):
		slots[focus_slot].grab_focus()
	else:
		$Close.grab_focus()
