class_name StoryParty
extends RefCounted

signal roster_changed

# Character IDs are also the color IDs carried by Classic board cells.
const STARTING_HP := 10
const BAG_SLOTS := 25
const ITEM_DATABASE: Dictionary[StringName, StoryItem] = {
	&"gelatin": preload("res://game/story/items/gelatin.tres"),
}
const Character := ClassicSettings.Favor
const ROSTER: Array[int] = [Character.YUI, Character.PATRICIA, Character.RIKU, Character.STOICA]
const NAMES := {
	Character.YUI: "Yui", Character.PATRICIA: "Patricia",
	Character.RIKU: "Riku", Character.STOICA: "Stoica",
}

var _hp: Dictionary[int, int] = {}
var _members: Dictionary[int, StorySkills] = {}
var _items: Dictionary[StringName, int] = {}


func _init() -> void:
	unlock(Character.YUI)


func unlock(character: int) -> void:
	if NAMES.has(character) and not _members.has(character):
		_members[character] = StorySkills.new()
		_hp[character] = STARTING_HP
		roster_changed.emit()


func skills_for(character: int) -> StorySkills:
	return _members.get(character)


func total_speed() -> int:
	var speed := 0
	for skills: StorySkills in _members.values():
		speed += skills.level(&"speed")
	return speed


func lowest_speed() -> int:
	var lowest := _members[Character.YUI].level(&"speed")
	for character: int in _members:
		lowest = mini(lowest, _members[character].level(&"speed"))
	return lowest


func member_hp(character: int) -> int:
	return _hp.get(character, 0)


func held_items() -> Array[StringName]:
	return _items.keys()


func item_count(item: StringName) -> int:
	return _items.get(item, 0)


func add_item(item: StringName, quantity := 1) -> bool:
	if quantity <= 0 or not ITEM_DATABASE.has(item):
		return false
	if not _items.has(item) and _items.size() >= BAG_SLOTS:
		return false
	_items[item] = item_count(item) + quantity
	return true


func item_healing(item: StringName, character: int) -> int:
	if item_count(item) == 0 or not _members.has(character):
		return 0
	return mini(ITEM_DATABASE[item].heal_hp, STARTING_HP - member_hp(character))


func use_item(item: StringName, character: int) -> int:
	var healed := item_healing(item, character)
	if healed > 0:
		_hp[character] += healed
		_items[item] -= 1
		if _items[item] == 0:
			_items.erase(item)
	return healed


func take_damage(character: int, amount: int) -> int:
	var lost := clampi(amount, 0, member_hp(character))
	if lost > 0:
		_hp[character] -= lost
	return lost


func is_defeated() -> bool:
	for hp: int in _hp.values():
		if hp > 0:
			return false
	return true


func recover_from_defeat() -> void:
	if is_defeated():
		for character: int in _hp:
			_hp[character] = STARTING_HP


func snapshot() -> Dictionary:
	var members := {}
	for character: int in _members:
		members[character] = {"hp": member_hp(character), "skills": _members[character].snapshot()}
	return {"members": members, "items": _items.duplicate()}


func restore(saved: Dictionary) -> void:
	_members.clear()
	_hp.clear()
	_items.clear()
	var members: Dictionary = saved.get("members", {})
	for character in ROSTER:
		if character == Character.YUI or members.has(character):
			var member: Dictionary = members.get(character, {})
			unlock(character)
			_hp[character] = clampi(member.get("hp", STARTING_HP), 0, STARTING_HP)
			_members[character].restore(member.get("skills", {}))
	for item: StringName in ITEM_DATABASE:
		add_item(item, saved.get("items", {}).get(item, 0))
