extends GutTest

const CHAR := StoryParty.Character


func test_charge_counts_destroyed_blocks_and_actual_hp_loss_for_each_owner() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var battle := StoryBattleRound.new(48, null, 34, party, StoryBattleRound.Opening.AMBUSH)
	assert_eq(party.special_charge(CHAR.YUI), 3)
	assert_eq(party.special_charge(CHAR.RIKU), 3)
	battle.cells.fill(0)
	for i in 3:
		battle.cells[i] = CHAR.RIKU
	assert_gt(battle.clear_at(Vector2i.ZERO), 0)
	assert_eq(party.special_charge(CHAR.RIKU), 6)
	assert_eq(party.special_charge(CHAR.YUI), 3)
	assert_eq(battle.clear_at(Vector2i.ZERO), 0)
	assert_eq(party.special_charge(CHAR.RIKU), 6)
	party.take_damage(CHAR.YUI, 99)
	assert_eq(party.special_charge(CHAR.YUI), 30)
	party.take_damage(CHAR.YUI, 1)
	assert_eq(party.special_charge(CHAR.YUI), 30)
	assert_eq(party.special_charge(CHAR.PATRICIA), 0)


func test_special_clears_disconnected_and_slimed_blocks_and_trains_their_suits() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.STOICA)
	var battle := StoryBattleRound.new(2, null, 42, party)
	party.charge_special(CHAR.YUI, 17)
	party.charge_special(CHAR.STOICA, 120)
	battle.cells.fill(0)
	battle.cells[0] = battle.shaped_block(CHAR.STOICA, battle.Shape.HEART)
	battle.cells[-1] = battle.shaped_block(CHAR.STOICA, battle.Shape.SPADE)
	battle.cells[1] = CHAR.YUI
	battle.incoming.fill(CHAR.STOICA)
	battle._slimed_until[CHAR.STOICA] = 3
	assert_eq(party.special_charge(CHAR.STOICA), 100)
	assert_eq(battle.use_special(CHAR.STOICA), 200)
	assert_eq(battle.last_clear_size, 2)
	assert_eq(battle.last_xp_by_skill, {&"hp": 1, &"attack": 1})
	assert_eq(battle.health, 0)
	assert_eq(battle.state, battle.State.WON)
	assert_eq(battle.cells.count(0), battle.cells.size() - 1)
	assert_eq(battle.cells.count(CHAR.YUI), 1)
	assert_eq(battle.incoming.count(CHAR.STOICA), battle.settings.grid_x)
	assert_eq(party.special_charge(CHAR.STOICA), 2)
	assert_eq(party.special_charge(CHAR.YUI), 17)


func test_special_requires_a_full_meter_a_living_user_and_a_board_target() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.PATRICIA)
	var battle := StoryBattleRound.new(48, null, 1, party)
	battle.cells.fill(0)
	battle.cells[-1] = CHAR.PATRICIA
	party.charge_special(CHAR.PATRICIA, 99)
	assert_eq(battle.use_special(CHAR.PATRICIA), 0)
	party.charge_special(CHAR.PATRICIA, 1)
	battle.toggle_pause()
	assert_eq(battle.use_special(CHAR.PATRICIA), 0)
	battle.toggle_pause()
	battle.cells.fill(0)
	assert_eq(battle.use_special(CHAR.PATRICIA), 0)
	party.take_damage(CHAR.PATRICIA, party.member_hp(CHAR.PATRICIA))
	battle.cells[-1] = CHAR.PATRICIA
	assert_eq(battle.use_special(CHAR.PATRICIA), 0)
	assert_eq(battle.score, 0)
	assert_eq(party.special_charge(CHAR.PATRICIA), 100)
	assert_eq(battle.cells[-1], CHAR.PATRICIA)


func test_old_checkpoint_starts_empty_and_partial_walk_credit_survives_reload() -> void:
	var party := StoryParty.new()
	party.charge_special(CHAR.YUI, 100)
	party.restore({"members": {CHAR.YUI: {"hp": 4}, CHAR.RIKU: {"hp": 7}}})
	assert_eq(party.special_charge(CHAR.YUI), 0)
	assert_eq(party.special_charge(CHAR.RIKU), 0)
	party.charge_special(CHAR.RIKU, 17)
	for step in 49:
		party.record_walk_step()
	var restored := StoryParty.new()
	restored.restore(party.snapshot())
	assert_eq(restored.special_charge(CHAR.RIKU), 17)
	assert_eq(restored.member_hp(CHAR.YUI), 4)
	restored.record_walk_step()
	assert_eq(restored.special_charge(CHAR.RIKU), 18)
	assert_eq(restored.special_charge(CHAR.YUI), 1)
