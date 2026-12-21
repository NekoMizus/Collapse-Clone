class_name StoryDifficulty
extends RefCounted

enum Mode { EASY, NORMAL, HARD, SCALED, ADAPTIVE }
const NAMES := ["Easy", "Normal", "Hard", "Scaled", "Adaptive"]
const NORMAL_MULTIPLIER := 1.5
const HARD_MULTIPLIER := 2.0 * NORMAL_MULTIPLIER
const MIN_RATING := -4
const MAX_RATING := 6
# Spread the extra damage needed to exhaust a growing party across this many rises.
const PARTY_HITS := 24.0

# Take one reading for the whole encounter, including any summoned guards.
var _pace := 1.0
var _strength := 1.0
var _bonus: Dictionary[StringName, float] = {}
var _party_hp := 0
var _rating := 0


static func saved_mode(slot: Dictionary) -> Mode:
	# Players who started before difficulty selection keep their original rules.
	var value: Variant = slot.get("difficulty", Mode.NORMAL if slot.is_empty() else Mode.EASY)
	return value if value is int and value in Mode.values() else Mode.NORMAL


static func saved_rating(slot: Dictionary) -> int:
	var value: Variant = slot.get("adaptive_rating", 0)
	return clampi(value, MIN_RATING, MAX_RATING) if value is int else 0


func _init(mode := Mode.EASY, team: StoryParty = null, rating := 0) -> void:
	if mode in [Mode.EASY, Mode.NORMAL, Mode.HARD]:
		_pace = [1.0, NORMAL_MULTIPLIER, HARD_MULTIPLIER][mode]
		return

	# Weight by maximum HP so an injured veteran still counts at full strength.
	var levels := 0
	var members := 0
	var attack := 0
	var durability := 0
	for character in StoryParty.ROSTER:
		if not team.is_active(character):
			continue
		var skills := team.skills_for(character)
		var hp := team.member_max_hp(character)
		members += 1
		_party_hp += hp
		attack += hp * skills.level(&"attack")
		durability += hp * skills.level(&"defence")
		for skill in StorySkills.NAMES:
			levels += skills.level(skill)
	var level := float(levels) / (members * StorySkills.NAMES.size())
	if mode == Mode.ADAPTIVE:
		_rating = clampi(rating, MIN_RATING, MAX_RATING)
	var adjustment := 1.0 + 0.05 * _rating
	# The clock approaches Hard as the team grows. Combat keeps tracking skills.
	_pace = lerpf(1.75, HARD_MULTIPLIER, (level - 1.0) / (level + 4.0)) * adjustment
	_strength = 1.1 * adjustment
	_bonus = {
		&"defence": float(attack) / _party_hp - 1.0,
		&"attack": (durability - StoryParty.HP_PER_LEVEL) / PARTY_HITS,
		&"speed": float(team.total_speed()) / members - 1.0,
		&"hp": float(_party_hp) / (members * StoryParty.HP_PER_LEVEL) - 1.0,
	}


func apply(settings: ClassicSettings, hp: int, summoned := false) -> int:
	var factor := _pace
	if settings.ability == ClassicSettings.Ability.TIME:
		# Femme already matches party stats and forces rises during a three-second freeze.
		factor = 1.0 + (_pace - 1.0) * 0.1
	settings.rise_speed *= factor
	settings.rise_increase *= factor
	if summoned or settings.ability == ClassicSettings.Ability.SUMMON_CRAB:
		# More boss HP means more hits, more guards and more forced Strategy rises.
		factor = pow(factor, 1.0 / 3.0)
	return maxi(1, roundi(hp * factor))


func enemy_level(settings: ClassicSettings, skill: StringName) -> int:
	var base := settings.enemy_level(skill)
	if settings.ability == ClassicSettings.Ability.TIME:
		return base
	if _bonus.is_empty():
		# Keep level-one attacks and defence intact so Yui can beat the first
		# slime before levelling up. Each extra level gets the full multiplier.
		if skill in [&"attack", &"defence"]:
			return 1 + roundi((base - 1) * _pace)
		return roundi(base * _pace)
	return maxi(1, roundi((base + _bonus.get(skill, 0.0)) * _strength))


func next_rating(battle: StoryBattleRound) -> int:
	var change := 0
	if battle.state == ClassicRound.State.LOST:
		change = -2
	elif battle.state == ClassicRound.State.WON:
		if battle.hp_lost >= _party_hp:
			change = -1
		elif battle.hp_lost * 2 < _party_hp:
			change = 1
			if battle.clears > 0 and battle.blocks_cleared >= 6 * battle.clears:
				change += 1
	# Neither an escape nor a fleeing rabbit indicates a win or a loss.
	return clampi(_rating + change, MIN_RATING, MAX_RATING)
