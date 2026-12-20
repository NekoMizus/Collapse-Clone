extends GutTest

const CHAR := StoryParty.Character

# Record each denominator and choose precisely which rolls succeed.
class ScriptedBattle extends StoryBattleRound:
	var rolls: Array[int] = []
	var successes: Array[int] = []

	func _roll_one_in(odds: int) -> bool:
		rolls.append(odds)
		return rolls.size() in successes


func set_bottom_group(battle: StoryBattleRound, kind: int) -> Vector2i:
	battle.cells.fill(0)
	for i in 4:
		battle.cells[-1 - i] = StoryBattleRound.shaped_block(kind, StoryBattleRound.Shape.SPADE)
	return Vector2i(battle.settings.grid_x - 1, battle.settings.grid_y - 1)


func test_each_critical_block_counts_twice_for_damage_only() -> void:
	var battle := ScriptedBattle.new(60, preload("res://game/story/battle/encounters/ember_encounter.tres"), 31)
	var skills := battle.party.skills_for(CHAR.YUI)
	skills.earn(&"attack", 30) # Attack 3 against Defence 2.
	battle.successes.assign([1, 3])
	var points := battle.clear_at(set_bottom_group(battle, CHAR.YUI))
	assert_eq(battle.rolls, [100, 100, 100, 100])
	assert_eq(battle.critical_blocks, 2)
	assert_eq(battle.last_hit_dealt, 9, "(4 blocks + 2 crits) × 3 / 2")
	assert_eq(points, 1400)
	assert_eq(battle.last_xp, 12)
	battle.successes.append(7)
	battle.clear_at(set_bottom_group(battle, CHAR.PATRICIA))
	assert_eq(battle.rolls.size(), 8)
	assert_eq(battle.critical_blocks, 1)
	assert_eq(battle.last_hit_dealt, 5)
	assert_eq(battle.last_xp, 0)


func test_enemy_crit_and_slime_can_land_together_and_lock_existing_and_new_blocks() -> void:
	var battle := ScriptedBattle.new(60, preload("res://game/story/battle/encounters/dew_encounter.tres"), 5)
	var bottom := set_bottom_group(battle, CHAR.YUI)
	battle.incoming.fill(CHAR.YUI)
	battle.successes.assign([1, 2])
	battle.bump()
	assert_eq(battle.rolls, [50, 20])
	assert_true(battle.enemy_critical)
	assert_eq(battle.last_hit_received, 4)
	assert_eq(battle.slime_turns(CHAR.YUI), 3)
	assert_eq(battle.group_at(bottom - Vector2i.DOWN).size(), 0)
	assert_eq(battle.clear_at(bottom), 0)
	assert_eq(battle.rolls.size(), 2)
	assert_eq(battle.score, 0)
	assert_eq(battle.health, 60)
	assert_eq(battle.earned_xp, 0)
	assert_eq(battle.hint_price, 0)
	assert_false(battle.buy_hint())
	battle.toggle_pause()
	battle.advance(30)
	assert_eq(battle.slime_turns(CHAR.YUI), 3)
	battle.toggle_pause()
	battle.party.unlock(CHAR.RIKU)
	battle.clear_at(set_bottom_group(battle, CHAR.RIKU))
	assert_eq(battle.last_clear_size, 4)
	assert_eq(battle.last_xp, 8)
	assert_eq(battle.slime_turns(CHAR.YUI), 3)


func test_refresh_and_expiry_follow_row_rises_and_restore_hints() -> void:
	var battle := ScriptedBattle.new(48, null, 3)
	battle.successes.assign([2, 6]) # Apply on the first rise, reapply on the third.
	battle.cells.fill(0)
	battle.score = 10000
	for remaining in [3, 2, 3, 2, 1, 0]:
		battle.incoming.fill(CHAR.YUI)
		battle.advance(battle.row_seconds)
		assert_eq(battle.slime_turns(CHAR.YUI), remaining)
		assert_eq(battle.can_buy_hint(), remaining == 0)
		assert_eq(battle.horde_colors.has(CHAR.YUI), remaining == 0)
	assert_true(battle.buy_hint())
	assert_gt(battle.hinted_cells.size(), 0)
	assert_gt(battle.clear_at(Vector2i(0, battle.settings.grid_y - 1)), 0)


func test_locked_groups_are_skipped_in_favor_of_a_smaller_usable_hint() -> void:
	var battle := ScriptedBattle.new(48, null, 1)
	battle.successes.assign([2])
	battle.cells.fill(0)
	battle.incoming.fill(CHAR.YUI)
	for i in 3:
		battle.incoming[i] = CHAR.STOICA
	battle.bump()
	battle.score = 10000
	assert_true(battle.buy_hint())
	assert_eq(battle.hinted_cells.size(), 3)
	for index in battle.hinted_cells:
		assert_eq(int(battle.cells[index]), CHAR.STOICA)
	var fresh := ScriptedBattle.new(48, null, 1, battle.party)
	assert_eq(fresh.slime_turns(CHAR.YUI), 0)


func test_bomb_respects_slime_then_deals_damage_and_awards_suit_xp() -> void:
	var battle := ScriptedBattle.new(60, null, 31)
	battle.cells.fill(0)
	battle.cells[-1] = CHAR.YUI | ClassicRound.BOMB_FLAG
	battle.cells[-4] = ClassicRound.shaped_block(CHAR.YUI, ClassicRound.Shape.SPADE)
	battle.cells[-6] = CHAR.RIKU
	var target := Vector2i(11, 15)
	battle._slimed_until[CHAR.YUI] = 3
	battle._refresh_hint()
	assert_eq(battle.hint_price, 0)
	assert_eq(battle.clear_at(target), 0)
	battle._slimed_until.clear()
	assert_eq(battle.clear_at(target), 200)
	assert_eq(battle.health, 58)
	assert_eq(battle.last_xp, 1)
	assert_eq(battle.last_xp_by_skill[&"attack"], 1)
	assert_eq(battle.party.special_charge(CHAR.YUI), 2)
	assert_eq(battle.cells.count(CHAR.RIKU), 1)


func test_black_bomb_credits_each_ally_once_and_preserves_locked_blocks() -> void:
	var battle := ScriptedBattle.new(60, null, 31)
	battle.party.unlock(CHAR.RIKU)
	battle.black_bomb_radius = 1
	battle.cells.fill(0)
	battle.cells[-2] = ClassicRound.BLACK_BOMB
	battle.cells[-1] = ClassicRound.shaped_block(CHAR.YUI, ClassicRound.Shape.SPADE)
	battle.cells[-3] = ClassicRound.shaped_block(CHAR.RIKU, ClassicRound.Shape.SPADE)
	battle.cells[-13] = CHAR.YUI
	battle.cells[-14] = CHAR.STOICA
	battle._slimed_until[CHAR.STOICA] = 2
	assert_eq(battle.clear_at(Vector2i(10, 15)), 400)
	assert_eq(battle.health, 56)
	assert_eq(battle.cells.count(CHAR.STOICA), 1)
	assert_eq(battle.last_xp_by_skill[&"attack"], 2)
	assert_eq(battle.party.skills_for(CHAR.YUI).experience(&"attack"), 1)
	assert_eq(battle.party.skills_for(CHAR.RIKU).experience(&"attack"), 1)
	assert_eq(battle.party.special_charge(CHAR.YUI), 2)
	assert_eq(battle.party.special_charge(CHAR.RIKU), 1)


func test_rabbit_raises_only_on_actions_and_can_flee_instead_of_hitting() -> void:
	var battle := ScriptedBattle.new(24, preload("res://game/story/battle/encounters/rabbit_encounter.tres"), 31)
	var hp := battle.member_hp(CHAR.YUI)
	battle.advance(120.0)
	assert_eq(battle.bumps, 0)
	assert_eq(battle.clear_at(Vector2i.ZERO), 0)
	assert_eq(battle.rolls, [])
	battle.clear_at(set_bottom_group(battle, CHAR.YUI))
	assert_eq(battle.bumps, 1)
	assert_eq(battle.rolls, [100, 100, 100, 100, 5, 50])
	assert_eq(battle.member_hp(CHAR.YUI), hp - 1)
	battle.successes.append(7)
	battle.bump()
	assert_eq(battle.rolls.back(), 5)
	assert_eq(battle.state, ClassicRound.State.FLED)
	assert_eq(battle.member_hp(CHAR.YUI), hp - 1)
	assert_true(battle.drops.is_empty())
	assert_eq(battle.earned_xp, 4)


func test_lethal_clear_beats_rabbit_escape_and_grants_both_drops() -> void:
	var battle := ScriptedBattle.new(4, preload("res://game/story/battle/encounters/rabbit_encounter.tres"), 31)
	battle.successes.append(5)
	battle.clear_at(set_bottom_group(battle, CHAR.YUI))
	assert_eq(battle.state, ClassicRound.State.WON)
	assert_eq(battle.rolls, [100, 100, 100, 100])
	assert_eq(battle.drops, {&"raw_rabbit_meat": 1, &"rabbit_hide": 1})
