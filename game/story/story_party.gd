class_name StoryParty
extends RefCounted

signal roster_changed
signal status_changed(character: int)

# Character IDs are also the color IDs carried by Classic board cells.
const HP_PER_LEVEL := 10
const SPECIAL_MAX := 100
const SPECIAL_PER_HP_LOST := 3
const STEPS_PER_SPECIAL_POINT := 50
const BAG_SLOTS := 25
const ITEM_DATABASE: Dictionary[StringName, StoryItem] = {
	&"gelatin": preload("res://game/story/items/gelatin.tres"),
	&"magical_girl_manga": preload("res://game/story/items/magical_girl_manga.tres"),
}
const Character := ClassicSettings.Favor
const ROSTER: Array[int] = [Character.YUI, Character.PATRICIA, Character.RIKU, Character.STOICA]
const NAMES := {
	Character.YUI: "Yui", Character.PATRICIA: "Patricia",
	Character.RIKU: "Riku", Character.STOICA: "Stoica",
}

var _hp: Dictionary[int, int] = {}
var _special: Dictionary[int, int] = {}
var _walk_steps := 0
var _members: Dictionary[int, StorySkills] = {}
var _items: Dictionary[StringName, int] = {}


func _init() -> void:
	unlock(Character.YUI)


func unlock(character: int) -> void:
	if NAMES.has(character) and not _members.has(character):
		_create_skills(character)
		_hp[character] = member_max_hp(character)
		_special[character] = 0
		roster_changed.emit()


func _create_skills(character: int) -> void:
	var skills := StorySkills.new()
	_members[character] = skills
	skills.hp_leveled_up.connect(_on_hp_leveled_up.bind(character))


func _on_hp_leveled_up(character: int) -> void:
	_hp[character] = member_max_hp(character)
	status_changed.emit(character)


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


func member_max_hp(character: int) -> int:
	var skills := skills_for(character)
	return skills.level(&"hp") * HP_PER_LEVEL if skills else 0


func special_charge(character: int) -> int:
	return _special.get(character, 0)


func charge_special(character: int, amount: int) -> void:
	if _special.has(character) and amount > 0 and _special[character] < SPECIAL_MAX:
		_special[character] = mini(SPECIAL_MAX, _special[character] + amount)
		status_changed.emit(character)


func special_ready(character: int) -> bool:
	return member_hp(character) > 0 and special_charge(character) == SPECIAL_MAX


func spend_special(character: int) -> bool:
	if not special_ready(character):
		return false
	_special[character] = 0
	status_changed.emit(character)
	return true


func record_walk_step() -> void:
	_walk_steps += 1
	if _walk_steps == STEPS_PER_SPECIAL_POINT:
		_walk_steps = 0
		for character: int in _members:
			charge_special(character, 1)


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
	return mini(ITEM_DATABASE[item].heal_hp, member_max_hp(character) - member_hp(character))


func use_item(item: StringName, character: int) -> int:
	var healed := item_healing(item, character)
	if healed > 0:
		_hp[character] += healed
		status_changed.emit(character)
		_items[item] -= 1
		if _items[item] == 0:
			_items.erase(item)
	return healed


func take_damage(character: int, amount: int) -> int:
	var lost := clampi(amount, 0, member_hp(character))
	if lost > 0:
		_hp[character] -= lost
		_special[character] = mini(SPECIAL_MAX, special_charge(character) + SPECIAL_PER_HP_LOST * lost)
		status_changed.emit(character)
	return lost


func is_defeated() -> bool:
	for hp: int in _hp.values():
		if hp > 0:
			return false
	return true


func rest_at_guild() -> void:
	for character: int in _members:
		var maximum := member_max_hp(character)
		if member_hp(character) == maximum and special_charge(character) == SPECIAL_MAX:
			continue
		_hp[character] = maximum
		_special[character] = SPECIAL_MAX
		status_changed.emit(character)


func recover_from_defeat() -> void:
	if is_defeated():
		for character: int in _hp:
			_hp[character] = member_max_hp(character)
			status_changed.emit(character)


func snapshot() -> Dictionary:
	var members := {}
	for character: int in _members:
		members[character] = {
			"hp": member_hp(character), "skills": _members[character].snapshot(),
			"special": special_charge(character),
		}
	return {"members": members, "items": _items.duplicate(), "walk_steps": _walk_steps}


func restore(saved: Dictionary) -> void:
	for character: int in _members:
		_members[character].hp_leveled_up.disconnect(_on_hp_leveled_up.bind(character))
	_members.clear()
	_hp.clear()
	_special.clear()
	_walk_steps = clampi(saved.get("walk_steps", 0), 0, STEPS_PER_SPECIAL_POINT - 1)
	_items.clear()
	var members: Dictionary = saved.get("members", {})
	for character in ROSTER:
		if character == Character.YUI or members.has(character):
			var member: Dictionary = members.get(character, {})
			_create_skills(character)
			_members[character].restore(member.get("skills", {}))
			var max_hp := member_max_hp(character)
			_hp[character] = clampi(member.get("hp", max_hp), 0, max_hp)
			_special[character] = clampi(member.get("special", 0), 0, SPECIAL_MAX)
	for item: StringName in ITEM_DATABASE:
		add_item(item, saved.get("items", {}).get(item, 0))
	roster_changed.emit()
