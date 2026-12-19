class_name StorySkills
extends RefCounted

signal hp_leveled_up

const ATTACK := &"attack"
const NAMES: Array[StringName] = [ATTACK, &"speed", &"defence", &"hp"]
const XP_PER_LEVEL := 10
const MAX_OVERWORLD_BONUS := 0.5
const LEVELS_TO_HALF_BONUS := 9.0

var _levels: Dictionary[StringName, int] = {}
var _experience: Dictionary[StringName, int] = {}


static func overworld_speed_multiplier(speed_level: int) -> float:
	var gained := maxi(0, speed_level - 1)
	return 1.0 + MAX_OVERWORLD_BONUS * gained / (gained + LEVELS_TO_HALF_BONUS)


func level(skill: StringName) -> int:
	return _levels.get(skill, 1)


func experience(skill: StringName) -> int:
	return _experience.get(skill, 0)


func next_level_cost(skill: StringName) -> int:
	return XP_PER_LEVEL * level(skill)


func earn(skill: StringName, amount: int) -> void:
	if amount <= 0 or skill not in NAMES:
		return
	var previous_level := level(skill)
	var remaining := experience(skill) + amount
	while remaining >= next_level_cost(skill):
		remaining -= next_level_cost(skill)
		_levels[skill] = level(skill) + 1
	_experience[skill] = remaining
	if skill == &"hp" and level(skill) > previous_level:
		hp_leveled_up.emit()


func snapshot() -> Dictionary:
	return {"levels": _levels.duplicate(), "experience": _experience.duplicate()}


func restore(saved: Dictionary) -> void:
	for skill in NAMES:
		_levels[skill] = maxi(1, saved.get("levels", {}).get(skill, 1))
		_experience[skill] = clampi(saved.get("experience", {}).get(skill, 0), 0, next_level_cost(skill) - 1)
