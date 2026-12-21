extends ColorRect

signal slot_requested(character: int, slot: StoryItem.GearSlot)

const GearButton := preload("res://game/story/party/gear_slot.tscn")
const EMPTY_ICONS := {
	StoryItem.GearSlot.WEAPON: preload("res://assets/ui/icons/weapon_slot.png"),
	StoryItem.GearSlot.SHIELD: preload("res://assets/ui/icons/shield_slot.png"),
	StoryItem.GearSlot.ARMOR: preload("res://assets/ui/icons/armor_slot.png"),
}

var character: int
var slots: Dictionary[int, Button] = {}


func _ready() -> void:
	for slot in StoryItem.SLOT_NAMES:
		var button: Button = GearButton.instantiate()
		button.name = StoryItem.SLOT_NAMES[slot]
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
		button.get_node("Icon").texture = gear.icon if gear else EMPTY_ICONS[slot]
		button.get_node("Bonus").text = "+%d" % gear.gear_bonus if gear else ""
		var details := "%s  •  %s" % [gear.display_name, gear.bonus_text()] if gear else "Empty"
		button.tooltip_text = "%s\n%s" % [button.name, details]
		button.accessibility_name = "Change %s, %s" % [button.name.to_lower(), details]
	show()
	if slots.has(focus_slot):
		slots[focus_slot].grab_focus()
	else:
		$Close.grab_focus()
