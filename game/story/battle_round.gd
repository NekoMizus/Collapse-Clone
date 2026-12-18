class_name StoryBattleRound
extends ClassicRound

signal party_member_hit(character: int, hp_lost: int)

enum Opening { NEUTRAL, PLAYER_FIRST, AMBUSH }
enum Shape { SQUARE, SPADE, DIAMOND, CLUB, HEART }

const SKILL_BY_SHAPE: Array[StringName] = [&"", StorySkills.ATTACK, &"speed", &"defence", &"hp"]
const SUIT_BY_SKILL := {&"attack": "♠", &"speed": "♦", &"defence": "♣", &"hp": "♥"}
const BLOCK_CRIT_ODDS := 100
const ENEMY_CRIT_ODDS := 50
const SLIME_ODDS := 20
const SLIME_DURATION := 3

var party: StoryParty
var opening: Opening
var last_xp := 0
var last_xp_by_skill: Dictionary[StringName, int] = {}
var last_new_levels: Dictionary[StringName, int] = {}
var last_level_up: bool:
	get:
		return not last_new_levels.is_empty()
var earned_xp := 0
var dropped_item: StringName
var health: int
var max_health: int
var last_target := StoryParty.Character.NEUTRAL
var party_defeated := false
var last_hit_received := 0
var last_hit_dealt := 0
var critical_blocks := 0
var enemy_critical := false
var last_escape_failed := false
# A character is slimed until this successful row number.
var _slimed_until: Dictionary[int, int] = {}
var _shape_rng := RandomNumberGenerator.new()


func _init(hp: int, encounter: ClassicSettings, random_seed := -1, story_party: StoryParty = null, first_hit := Opening.NEUTRAL) -> void:
	super(random_seed, encounter)
	_shape_rng.seed = _rng.state
	_deal_shapes(cells)
	_deal_shapes(incoming)
	party = story_party if story_party else StoryParty.new()
	max_health = maxi(1, hp)
	health = max_health
	opening = first_hit
	if opening == Opening.AMBUSH:
		for character in StoryParty.ROSTER:
			party.take_damage(character, 1)
	if party.is_defeated():
		party_defeated = true
		state = State.LOST
		_refresh_hint()
	elif opening == Opening.PLAYER_FIRST:
		_hit_enemy(1)


static func shaped_block(kind: int, shape: Shape) -> int:
	return (shape << KIND_BITS) | kind


static func shape_of(block: int) -> Shape:
	return (block >> KIND_BITS) as Shape


func _deal_shapes(blocks: PackedByteArray) -> void:
	for i in blocks.size():
		if blocks[i] != 0:
			var shape := _shape_rng.randi_range(Shape.SQUARE, Shape.HEART) as Shape
			blocks[i] = shaped_block(blocks[i], shape)


func _hit_enemy(damage: int) -> void:
	last_hit_dealt = mini(health, damage)
	health -= last_hit_dealt
	if health == 0:
		state = State.WON
		if StoryParty.ITEM_DATABASE.has(settings.drop_item) and _rng.randi_range(1, 100) <= settings.drop_chance_percent:
			dropped_item = settings.drop_item
		_refresh_hint()


func enemy_level(skill: StringName) -> int:
	return settings.enemy_level(skill)


# Equal levels give base damage. Round once for the whole attack.
static func attack_damage(base: int, attack: int, defence: int) -> int:
	return maxi(1, roundi(float(base) * attack / defence))


func _roll_one_in(odds: int) -> bool:
	return _rng.randi_range(1, odds) == 1


func slime_turns(character: int) -> int:
	return maxi(0, _slimed_until.get(character, 0) - bumps)


# Both pointer clears and the hint search use the same group eligibility.
func _group_from(start: int, seen: PackedByteArray) -> PackedInt32Array:
	if slime_turns(block_kind(cells[start])) > 0:
		seen[start] = 1
		return PackedInt32Array()
	return super._group_from(start, seen)


func clear_at(cell: Vector2i) -> int:
	last_xp = 0
	last_xp_by_skill.clear()
	last_new_levels.clear()
	critical_blocks = 0
	last_hit_dealt = 0
	var points := super.clear_at(cell)
	if points == 0:
		return 0
	var has_face := member_hp(last_cleared_kind) > 0
	for block in last_cleared_blocks:
		if _roll_one_in(BLOCK_CRIT_ODDS):
			critical_blocks += 1
		var skill := SKILL_BY_SHAPE[shape_of(block)]
		if has_face and skill != &"":
			last_xp_by_skill[skill] = last_xp_by_skill.get(skill, 0) + enemy_level(skill)
	var damage := last_clear_size + critical_blocks
	if has_face:
		var skills := party.skills_for(last_cleared_kind)
		damage = attack_damage(damage, skills.level(StorySkills.ATTACK), enemy_level(&"defence"))
		for skill: StringName in last_xp_by_skill:
			var before := skills.level(skill)
			var amount := last_xp_by_skill[skill]
			skills.earn(skill, amount)
			last_xp += amount
			if skills.level(skill) > before:
				last_new_levels[skill] = skills.level(skill)
	earned_xp += last_xp
	_hit_enemy(damage)
	return points


func member_hp(character: int) -> int:
	return party.member_hp(character)


func try_escape() -> bool:
	if state != State.PLAYING and state != State.PAUSED:
		return false
	var party_speed := party.total_speed()
	if _rng.randi_range(1, party_speed + enemy_level(&"speed")) <= party_speed:
		return true
	last_escape_failed = true
	enemy_critical = false
	last_target = _random_living_target()
	var was_slimed := slime_turns(last_target) > 0
	_damage_target(1)
	if party_defeated or (was_slimed and member_hp(last_target) == 0):
		_refresh_hint()
	return false


func _random_living_target() -> int:
	var targets: Array[int] = []
	for character in StoryParty.ROSTER:
		if member_hp(character) > 0:
			targets.append(character)
	return targets[_rng.randi_range(0, targets.size() - 1)]


func _damage_target(damage: int) -> void:
	last_hit_received = party.take_damage(last_target, damage)
	if member_hp(last_target) == 0:
		_slimed_until.erase(last_target)
		if party.is_defeated():
			party_defeated = true
			state = State.LOST
	if last_hit_received > 0:
		party_member_hit.emit(last_target, last_hit_received)


func _enemy_attack() -> void:
	last_escape_failed = false
	last_target = _random_living_target()
	var defence := party.skills_for(last_target).level(&"defence")
	var damage := attack_damage(1, enemy_level(&"attack"), defence)
	enemy_critical = _roll_one_in(ENEMY_CRIT_ODDS)
	if enemy_critical:
		damage *= 2
	_damage_target(damage)
	var apply_slime := _roll_one_in(SLIME_ODDS)
	if apply_slime and member_hp(last_target) > 0:
		_slimed_until[last_target] = bumps + SLIME_DURATION


# Story encounters can run for any number of rows.
func bump() -> void:
	if state != State.PLAYING:
		return
	elapsed = 0.0
	if top_row_occupied():
		state = State.LOST
	else:
		cells = cells.slice(settings.grid_x)
		cells.append_array(incoming)
		incoming = _new_row()
		_deal_shapes(incoming)
		bumps += 1
		moved_from.clear()
		_enemy_attack()
	_refresh_hint()
