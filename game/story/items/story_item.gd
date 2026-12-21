class_name StoryItem
extends Resource

enum GearSlot { NONE, WEAPON, SHIELD, ARMOR }
const SLOT_NAMES := {
	GearSlot.WEAPON: "Weapon", GearSlot.SHIELD: "Shield", GearSlot.ARMOR: "Armor",
}

@export var display_name: String
@export var icon: Texture2D
@export var description: String
@export_range(0, 1000) var heal_hp := 1
@export_range(0, 100) var restore_special := 0

@export_group("Gear")
@export var gear_slot := GearSlot.NONE
## Weapons add Attack. Shields and armor add Defence.
@export_range(1, 99) var gear_bonus := 1

@export_group("Guild Bench")
## Key items stay in the bag regardless of their sale price.
@export var key_item := false
## Coins paid overnight for each copy on display.
@export_range(1, 1000, 1, "or_greater", "suffix:coins") var sale_price := 5


func bonus_text() -> String:
	return "+%d %s" % [gear_bonus, "Attack" if gear_slot == GearSlot.WEAPON else "Defence"]


func effect_text() -> String:
	if gear_slot != GearSlot.NONE:
		return "%s  •  %s" % [SLOT_NAMES[gear_slot], bonus_text()]
	if heal_hp > 0 and restore_special > 0:
		return "+%d HP and +%d%% special." % [heal_hp, restore_special]
	if heal_hp > 0:
		return "Restores %d HP." % heal_hp
	if restore_special > 0:
		return "Special attack +%d%%." % restore_special
	return description
