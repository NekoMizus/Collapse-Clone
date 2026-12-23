class_name StoryBattleRound
extends ClassicRound

signal poison_removed_block(character: int)
signal ally_awake
signal party_member_hit(character: int, hp_lost: int)

enum Opening { NEUTRAL, PLAYER_FIRST, AMBUSH }

const SKILL_BY_SHAPE: Array[StringName] = [&"", StorySkills.ATTACK, &"speed", &"defence", &"hp"]
const SUIT_BY_SKILL := {&"attack": "♠", &"speed": "♦", &"defence": "♣", &"hp": "♥"}
const BLOCK_CRIT_ODDS := 100
const ENEMY_CRIT_ODDS := 50
const Ability := ClassicSettings.Ability
const POISON_ODDS := 5
const DOUBLE_STRIKE_ODDS := 5
const FLEE_ODDS := 5
const SLIME_ODDS := 20
const SLIME_DURATION := 3
const STEAL_ODDS := 5
const SAND_DURATION := 3
const SAND_PERIOD := 6
const Catalog := preload("res://game/story/battle/enemy_catalog.gd")
const CRAB_HP := Catalog.CRAB_HP
const SAND_CRAB := Catalog.FOES["Sand Crab"].rules
const HERMIT_CRAB := Catalog.FOES["Hermit Crab"].rules

class Bleed:
	var ticks := 5
	var until_tick := 1.0


var _bleeds: Dictionary[int, Bleed] = {}
var last_hit_bleed := false
var party: StoryParty
var difficulty: StoryDifficulty
var hp_lost := 0
var damage_dealt := 0
var clears := 0
var blocks_cleared := 0
var opening: Opening
var last_xp := 0
var last_xp_by_skill: Dictionary[StringName, int] = {}
var last_new_levels: Dictionary[StringName, int] = {}
var last_level_up: bool:
	get:
		return not last_new_levels.is_empty()
var earned_xp := 0
var earned_xp_by_member: Dictionary[int, Dictionary] = {}
var drops: Dictionary[StringName, int] = {}
var gold := 0
var stolen_item: StringName
var pinched := 0
var guarded := false
var sand_turns := 0
var sandcastle_column := -1
var boss_health := 0
var _boss_max_health := 0
var _boss_settings: ClassicSettings
var _summon_drops: Dictionary[StringName, int] = {}
var health: int
var max_health: int
var last_target := StoryParty.Character.NEUTRAL
var party_defeated := false
var rescue_pending := false
var _rescue_available := false
var _resume_state := State.PLAYING
var last_hit_received := 0
var split_target := StoryParty.Character.NEUTRAL
var split_damage := 0
var last_healed := 0
var last_hit_dealt := 0
var critical_blocks := 0
var enemy_critical := false
var last_escape_failed := false
# A character is slimed until this successful row number.
var _slimed_until: Dictionary[int, int] = {}


func _init(hp: int, encounter: ClassicSettings, random_seed := -1,
		story_party: StoryParty = null, first_hit := Opening.NEUTRAL, allow_rescue := false,
		tuning := StoryDifficulty.new()) -> void:
	super(random_seed, encounter, BlockSet.SUITS)
	drop_on_clear = settings.battle_mode == ClassicSettings.BattleMode.PANIC
	rise_on_clear = settings.battle_mode == ClassicSettings.BattleMode.STRATEGY
	party = story_party if story_party else StoryParty.new()
	difficulty = tuning
	max_health = difficulty.apply(settings, hp)
	health = max_health
	_rescue_available = allow_rescue and not party.skills_for(StoryParty.Character.RIKU)
	apply_opening(first_hit)


func apply_opening(first_hit: Opening) -> void:
	opening = first_hit
	if opening == Opening.AMBUSH:
		for character in StoryParty.ROSTER:
			hp_lost += party.take_damage(character, 1)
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
	_bleeds.erase(StoryParty.Character.RIKU)
	last_target = StoryParty.Character.NEUTRAL
	split_target = StoryParty.Character.NEUTRAL
	last_hit_bleed = false
	last_escape_failed = false
	party.return_to_cat()
	_refresh_hint()


func _hit_enemy(damage: int) -> void:
	last_hit_dealt = mini(health, damage)
	damage_dealt += last_hit_dealt
	health -= last_hit_dealt
	last_healed = 0
	if last_hit_dealt == 0:
		return
	if health == 0:
		_roll_loot()
		if _boss_settings:
			# The guard took the entire hit. Keep its loot pending until victory.
			for item in drops:
				_summon_drops[item] = _summon_drops.get(item, 0) + drops[item]
			drops.clear()
			settings = _boss_settings
			_boss_settings = null
			health = boss_health
			boss_health = 0
			max_health = _boss_max_health
			guarded = false
			return
		drops.merge(_summon_drops)
		state = State.WON
		_bleeds.clear()
		_refresh_hint()
		return
	match settings.ability:
		Ability.REGENERATE:
			last_healed = mini(2, max_health - health)
			health += last_healed
		Ability.SHELL_GUARD:
			# Each successful attack spends the old guard and arms the next one.
			guarded = true
		Ability.SUMMON_CRAB:
			_boss_settings = settings
			_boss_max_health = max_health
			boss_health = health
			settings = (SAND_CRAB if _roll_one_in(2) else HERMIT_CRAB).duplicate(true)
			max_health = difficulty.apply(settings, CRAB_HP, true)
			health = max_health


func _roll_loot() -> void:
	_roll_drop(settings.drop_item, settings.drop_chance_percent)
	for item in settings.extra_drop_percent:
		_roll_drop(item, settings.extra_drop_percent[item])
	if settings.ability == Ability.SANDCASTLE:
		gold = _rng.randi_range(100, 1000)
		var pool: Array[StringName] = []
		for item in StoryParty.ITEM_DATABASE:
			if not StoryParty.ITEM_DATABASE[item].key_item:
				pool.append(item)
		for i in _rng.randi_range(1, mini(4, pool.size())):
			drops[pool.pop_at(_rng.randi_range(0, pool.size() - 1))] = 1


func _roll_drop(item: StringName, percent: int) -> void:
	if StoryParty.ITEM_DATABASE.has(item) and _rng.randi_range(1, 100) <= percent:
		var maximum: int = settings.max_drop_quantity.get(item, 1)
		drops[item] = _rng.randi_range(1, maximum) if maximum > 1 else 1


func enemy_level(skill: StringName) -> int:
	return difficulty.enemy_level(settings, skill)


# Increasing the challenge mustn't also speed up skill progression per block.
func xp_per_block(skill: StringName) -> int:
	return settings.enemy_level(skill)


func enemy_defence() -> int:
	return enemy_level(&"defence") * (2 if guarded else 1)


# Equal levels give base damage. Round once for the whole attack.
static func attack_damage(base: int, attack: int, defence: int) -> int:
	return maxi(1, roundi(float(base) * attack / defence))


func _roll_one_in(odds: int) -> bool:
	return _rng.randi_range(1, odds) == 1


func slime_turns(character: int) -> int:
	return maxi(0, _slimed_until.get(character, 0) - bumps)


func _can_clear_kind(kind: int) -> bool:
	return slime_turns(kind) == 0


func _refresh_hint() -> void:
	super()
	if sand_turns > 0:
		# Hide the colored borders too, without changing matches or paid hints.
		horde_colors.fill(0)


func bleed_ticks(character: int) -> int:
	return _bleeds[character].ticks if _bleeds.has(character) else 0


func use_bandage(character: int) -> bool:
	if not bleed_ticks(character) or not party.spend_bandage():
		return false
	_bleeds.erase(character)
	return true


func _land_block(column: int, block: int) -> void:
	super(column, block)
	if settings.ability != Ability.BLEED:
		return
	var target := block_kind(block)
	if member_hp(target) > 0:
		# Refresh the duration without postponing the next point of damage.
		var bleed := Bleed.new()
		if _bleeds.has(target):
			bleed.until_tick = _bleeds[target].until_tick
		_bleeds[target] = bleed


func advance(seconds: float) -> void:
	# Stop at each status tick and snake attack so newly inflicted poison
	# never counts time that elapsed before the attack.
	if _bleeds.is_empty() and party.poison_timers.is_empty() and settings.ability != Ability.POISON:
		super(seconds)
		return
	while seconds > 0.0 and state == State.PLAYING:
		var step := seconds
		if settings.ability == Ability.POISON and not rise_on_clear:
			step = minf(step, row_seconds - elapsed)
		for character in _bleeds:
			step = minf(step, _bleeds[character].until_tick)
		for character in party.poison_timers:
			if member_hp(character) > 0:
				step = minf(step, party.poison_timers[character])
		for character in party.poison_timers:
			if member_hp(character) > 0:
				party.poison_timers[character] = maxf(0.0, party.poison_timers[character] - step)
		super(step)
		seconds -= step
		if state != State.PLAYING:
			return
		if not party.poison_timers.is_empty():
			_tick_poison()
		if not _bleeds.is_empty():
			_tick_bleeding(step)


func _tick_poison() -> void:
	for character in party.poison_timers:
		if member_hp(character) == 0 or party.poison_timers[character] > 0.000001:
			continue
		party.poison_timers[character] = StoryParty.POISON_INTERVAL
		var matches := _all_of_kind(character)
		if matches.is_empty():
			continue
		# Bypass clears entirely, including bombs, XP, special charge and Panic drops.
		cells[matches[_rng.randi_range(0, matches.size() - 1)]] = 0
		drop_index = -1
		_settle()
		_refresh_hint()
		poison_removed_block.emit(character)


func _tick_bleeding(step: float) -> void:
	for character in StoryParty.ROSTER:
		if not _bleeds.has(character):
			continue
		if state != State.PLAYING:
			return
		var bleed := _bleeds[character]
		bleed.until_tick -= step
		if bleed.until_tick > 0.000001:
			continue
		bleed.until_tick = 1.0
		bleed.ticks -= 1
		if not bleed.ticks:
			_bleeds.erase(character)
		last_target = character
		enemy_critical = false
		last_escape_failed = false
		_damage_target(1, true)


func has_special_target(character: int) -> bool:
	for block in cells:
		if block_kind(block) == character:
			return true
	return false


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
	return super._clear_blocks(group, source_kind)


func _finish_clear() -> void:
	clears += 1
	blocks_cleared += last_clear_size
	# Resolve the player's hit before a Strategy rise can trigger a counterattack.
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
	if state == State.PLAYING:
		super._finish_clear()


func _resolve_blocks(kind: int, blocks: PackedByteArray) -> int:
	party.charge_special(kind, blocks.size())
	var skills := party.skills_for_clear(kind)
	var xp: Dictionary[StringName, int] = {}
	var damage := blocks.size()
	for block in blocks:
		if _roll_one_in(BLOCK_CRIT_ODDS):
			critical_blocks += 1
			damage += 1
		var skill := SKILL_BY_SHAPE[shape_of(block)]
		if skills and skill != &"":
			xp[skill] = xp.get(skill, 0) + xp_per_block(skill)
	if member_hp(kind) > 0:
		var attack := skills.level(StorySkills.ATTACK) + party.gear_bonus(kind, StorySkills.ATTACK)
		damage = attack_damage(damage, attack, enemy_defence())
	elif guarded:
		damage = attack_damage(damage, 1, 2)
	if xp.is_empty():
		return damage
	var earned: Dictionary = earned_xp_by_member.get_or_add(kind, {})
	for skill in xp:
		var before := skills.level(skill)
		skills.earn(skill, xp[skill])
		earned[skill] = earned.get(skill, 0) + xp[skill]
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


func _random_living_target(exclude := StoryParty.Character.NEUTRAL) -> int:
	var targets: Array[int] = []
	for character in StoryParty.ROSTER:
		if character != exclude and member_hp(character) > 0:
			targets.append(character)
	if targets.is_empty():
		return StoryParty.Character.NEUTRAL
	return targets[_rng.randi_range(0, targets.size() - 1)]


func _damage_target(damage: int, bleeding := false) -> void:
	last_hit_bleed = bleeding
	last_hit_received = _apply_damage(last_target, damage)


func _apply_damage(character: int, damage: int) -> int:
	var lost := party.take_damage(character, damage)
	hp_lost += lost
	if member_hp(character) == 0:
		_slimed_until.erase(character)
		_bleeds.erase(character)
		if party.is_defeated():
			_party_fainted()
	if lost > 0:
		party_member_hit.emit(character, lost)
	return lost


func _enemy_attack() -> void:
	last_escape_failed = false
	stolen_item = &""
	pinched = 0
	if settings.ability == Ability.FLEE and _roll_one_in(FLEE_ODDS):
		state = State.FLED
		last_target = StoryParty.Character.NEUTRAL
		return
	last_target = _random_living_target()
	split_target = StoryParty.Character.NEUTRAL
	var power := enemy_level(&"attack")
	var odds := DOUBLE_STRIKE_ODDS if settings.ability == Ability.DOUBLE_STRIKE else ENEMY_CRIT_ODDS
	enemy_critical = _roll_one_in(odds)
	if settings.ability == Ability.SPLIT:
		split_target = _random_living_target(last_target)
		if split_target:
			# Divide the attack before applying each ally's own defence.
			var share := power >> 1
			power -= share
			split_damage = _apply_damage(split_target, _incoming_damage(split_target, share))
	_damage_target(_incoming_damage(last_target, power))
	match settings.ability:
		Ability.PINCH:
			_pinch_horde(last_target)
		Ability.STEAL:
			if _roll_one_in(STEAL_ODDS):
				stolen_item = party.steal_consumable(_rng)
		Ability.SANDCASTLE:
			_raise_sandcastle()
		Ability.SLIME:
			if member_hp(last_target) > 0 and _roll_one_in(SLIME_ODDS):
				_slimed_until[last_target] = bumps + SLIME_DURATION
		Ability.POISON:
			if member_hp(last_target) > 0 and _roll_one_in(POISON_ODDS):
				party.inflict_poison(last_target)


func _raise_sandcastle() -> void:
	# The item rides in the tray for one turn, leaving its underlying block intact.
	if sandcastle_column >= 0:
		sand_turns = SAND_DURATION
		sandcastle_column = -1
	elif sand_turns > 0:
		sand_turns -= 1
	elif bumps % SAND_PERIOD == 2:
		sandcastle_column = _rng.randi_range(0, settings.grid_x - 1)


func _pinch_horde(target: int) -> void:
	# Count connected pairs too. A stolen bomb disappears without detonating.
	var seen := PackedByteArray()
	seen.resize(cells.size())
	var largest := PackedInt32Array()
	for index in cells.size():
		if seen[index] or block_kind(cells[index]) != target:
			continue
		var group := _group_from(index, seen)
		if group.size() >= 2 and group.size() > largest.size():
			largest = group
	pinched = largest.size()
	if pinched:
		for index in largest:
			cells[index] = 0
		_settle()


func _incoming_damage(target: int, power: int) -> int:
	var defence := party.skills_for(target).level(&"defence") + party.gear_bonus(target, &"defence")
	var damage := attack_damage(1, power, defence)
	return damage * 2 if enemy_critical else damage


# Story encounters can run for any number of rows.
func bump() -> void:
	if state != State.PLAYING:
		return
	elapsed = 0.0
	if limit_row_occupied():
		state = State.LOST
	else:
		cells = cells.slice(settings.grid_x)
		cells.append_array(incoming)
		incoming = _new_row()
		bumps += 1
		drop_index = -1
		moved_from.clear()
		_enemy_attack()
	_refresh_hint()
