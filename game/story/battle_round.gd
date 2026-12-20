class_name StoryBattleRound
extends ClassicRound

signal ally_awake
signal party_member_hit(character: int, hp_lost: int)

enum Opening { NEUTRAL, PLAYER_FIRST, AMBUSH }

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
var rescue_pending := false
var _rescue_available := false
var _resume_state := State.PLAYING
var last_hit_received := 0
var last_hit_dealt := 0
var critical_blocks := 0
var enemy_critical := false
var last_escape_failed := false
# A character is slimed until this successful row number.
var _slimed_until: Dictionary[int, int] = {}


func _init(hp: int, encounter: ClassicSettings, random_seed := -1,
		story_party: StoryParty = null, first_hit := Opening.NEUTRAL, allow_rescue := false) -> void:
	super(random_seed, encounter, BlockSet.SUITS)
	party = story_party if story_party else StoryParty.new()
	max_health = maxi(1, hp)
	health = max_health
	_rescue_available = allow_rescue and not party.skills_for(StoryParty.Character.RIKU)
	opening = first_hit
	if opening == Opening.AMBUSH:
		for character in StoryParty.ROSTER:
			party.take_damage(character, 1)
	if party.is_defeated():
		_party_fainted()
		_refresh_hint()
	elif opening == Opening.PLAYER_FIRST:
		_hit_enemy(1)


func _party_fainted() -> void:
	if _rescue_available:
		_rescue_available = false
		rescue_pending = true
		_resume_state = state
		state = State.PAUSED
	else:
		party_defeated = true
		state = State.LOST


func finish_rescue() -> void:
	if not rescue_pending:
		return
	rescue_pending = false
	party.transform_kuro()
	party.status_changed.connect(_check_recovery)
	state = _resume_state


func _check_recovery(character: int) -> void:
	if character != StoryParty.Character.RIKU and member_hp(character) > 0:
		dismiss_riku()
		ally_awake.emit()


func dismiss_riku() -> void:
	if not party.kuro_transformed:
		return
	party.status_changed.disconnect(_check_recovery)
	_slimed_until.erase(StoryParty.Character.RIKU)
	last_target = StoryParty.Character.NEUTRAL
	last_escape_failed = false
	party.return_to_cat()
	_refresh_hint()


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


func _can_clear_kind(kind: int) -> bool:
	return slime_turns(kind) == 0


func use_special(character: int) -> int:
	if state != State.PLAYING:
		return 0
	var matches := _all_of_kind(character)
	if matches.is_empty() or not party.spend_special(character):
		return 0
	return _clear_blocks(matches)


func bomb_targets(item: StringName, cell: Vector2i) -> PackedInt32Array:
	var kind := StoryParty.BOMBS.find(item) + 1
	if not kind or not party.item_count(item) or not _can_clear_kind(kind):
		return PackedInt32Array()
	if kind == BLACK_KIND:
		if not Rect2i(0, 0, settings.grid_x, settings.grid_y).has_point(cell):
			return PackedInt32Array()
		return _blast_at(cell.y * settings.grid_x + cell.x)
	return _all_of_kind(kind)


func use_bomb(item: StringName, cell: Vector2i) -> int:
	if state != State.PLAYING:
		return 0
	var targets := bomb_targets(item, cell)
	if targets.is_empty() or not party.spend_bomb(item):
		return 0
	return _clear_blocks(targets, StoryParty.BOMBS.find(item) + 1)


func _clear_blocks(group: PackedInt32Array, source_kind := 0) -> int:
	last_xp = 0
	last_xp_by_skill.clear()
	last_new_levels.clear()
	critical_blocks = 0
	last_hit_dealt = 0
	var points := super._clear_blocks(group, source_kind)
	if points == 0:
		return 0
	var damage := 0
	if last_cleared_kind == BLACK_KIND:
		# Resolve each color with its own stats, then apply one hit.
		var by_kind: Dictionary[int, PackedByteArray] = {}
		for block in last_cleared_blocks:
			var kind := block_kind(block)
			if not by_kind.has(kind):
				by_kind[kind] = PackedByteArray()
			by_kind[kind].append(block)
		for kind in by_kind:
			damage += _resolve_blocks(kind, by_kind[kind])
	else:
		damage = _resolve_blocks(last_cleared_kind, last_cleared_blocks)
	earned_xp += last_xp
	_hit_enemy(damage)
	return points


func _resolve_blocks(kind: int, blocks: PackedByteArray) -> int:
	party.charge_special(kind, blocks.size())
	var has_face := member_hp(kind) > 0
	var xp: Dictionary[StringName, int] = {}
	var damage := blocks.size()
	for block in blocks:
		if _roll_one_in(BLOCK_CRIT_ODDS):
			critical_blocks += 1
			damage += 1
		var skill := SKILL_BY_SHAPE[shape_of(block)]
		if has_face and skill != &"":
			xp[skill] = xp.get(skill, 0) + enemy_level(skill)
	if not has_face:
		return damage
	var skills := party.skills_for(kind)
	damage = attack_damage(damage, skills.level(StorySkills.ATTACK), enemy_level(&"defence"))
	for skill in xp:
		var before := skills.level(skill)
		skills.earn(skill, xp[skill])
		last_xp += xp[skill]
		last_xp_by_skill[skill] = last_xp_by_skill.get(skill, 0) + xp[skill]
		if skills.level(skill) > before:
			last_new_levels[skill] = skills.level(skill)
	return damage


func member_hp(character: int) -> int:
	return party.member_hp(character) if party.is_active(character) else 0


func try_escape() -> bool:
	if rescue_pending or state not in [State.PLAYING, State.PAUSED]:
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
			_party_fainted()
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
		bumps += 1
		moved_from.clear()
		_enemy_attack()
	_refresh_hint()
