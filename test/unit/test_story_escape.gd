extends GutTest

const CHAR := StoryParty.Character
const DEW := preload("res://game/story/battle/encounters/dew_encounter.tres")


func test_five_party_speed_against_three_enemy_speed_wins_five_of_eight_numbers() -> void:
	var party := StoryParty.new()
	party.skills_for(CHAR.YUI).earn(&"speed", 30) # Level 3.
	party.unlock(CHAR.RIKU)
	party.unlock(CHAR.PATRICIA)
	party.take_damage(CHAR.PATRICIA, 10)
	# These seeds draw 1 through 8 respectively from the combined Speed pool.
	var seeds := [8, 1, 2, 7, 3, 4, 6, 0]
	var hit := {}
	for i in seeds.size():
		var battle := StoryBattleRound.new(60, DEW, 42, party)
		var yui_hp := party.member_hp(CHAR.YUI)
		var riku_hp := party.member_hp(CHAR.RIKU)
		battle._rng.seed = seeds[i]
		var escaped := battle.try_escape()
		assert_eq(escaped, i < 5, "Roll %d of 8" % (i + 1))
		assert_eq(battle.bumps, 0)
		if i < 5:
			assert_eq(party.member_hp(CHAR.YUI), yui_hp)
			assert_eq(party.member_hp(CHAR.RIKU), riku_hp)
		else:
			hit[battle.last_target] = true
			assert_eq(party.member_hp(CHAR.YUI), yui_hp - int(battle.last_target == CHAR.YUI))
			assert_eq(party.member_hp(CHAR.RIKU), riku_hp - int(battle.last_target == CHAR.RIKU))
			assert_eq(battle.last_hit_received, 1)
			assert_eq(battle.slime_turns(battle.last_target), 0)
	assert_eq(hit.size(), 2)
	assert_has(hit, CHAR.YUI)
	assert_has(hit, CHAR.RIKU)


func test_losing_a_slimed_ally_while_paused_restores_their_plain_block_hint_on_resume() -> void:
	var battle := StoryBattleRound.new(48, null, 42)
	battle.party.unlock(CHAR.RIKU)
	battle.party.take_damage(CHAR.RIKU, 9)
	battle.cells.fill(0)
	battle._slimed_until[CHAR.RIKU] = 3
	for i in 3:
		battle.cells[-1 - i] = CHAR.RIKU
	battle._refresh_hint()
	battle.score = 10000
	assert_false(battle.can_buy_hint())
	battle.toggle_pause()
	battle._rng.seed = 0 # Draw 3 of 3, then target Riku.
	assert_false(battle.try_escape())
	assert_eq(battle.member_hp(CHAR.RIKU), 0)
	assert_eq(battle.state, ClassicRound.State.PAUSED)
	assert_eq(battle.slime_turns(CHAR.RIKU), 0)
	battle.toggle_pause()
	assert_true(battle.can_buy_hint())


func test_failed_escape_rescues_once_and_preserves_manual_pause() -> void:
	var party := StoryParty.new()
	party.take_damage(CHAR.YUI, 9)
	var battle := StoryBattleRound.new(48, null, 42, party, StoryBattleRound.Opening.NEUTRAL, true)
	battle.toggle_pause()
	battle._rng.seed = 0
	assert_false(battle.try_escape())
	assert_true(battle.rescue_pending)
	assert_false(battle.try_escape())
	battle.finish_rescue()
	assert_eq(battle.state, ClassicRound.State.PAUSED)
	assert_true(party.kuro_transformed)
	party.take_damage(CHAR.RIKU, 9)
	battle.toggle_pause()
	battle.bump()
	assert_true(battle.party_defeated)
	assert_false(battle.rescue_pending)
	assert_eq(battle.state, ClassicRound.State.LOST)
