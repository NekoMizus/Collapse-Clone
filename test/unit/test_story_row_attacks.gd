extends GutTest

const CHAR := StoryParty.Character


func test_rises_select_one_random_living_recruit_and_stop_when_everyone_falls() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var battle := StoryBattleRound.new(48, ClassicSettings.new(), 501, party)
	for i in 20:
		battle.cells.fill(0)
		var yui := battle.member_hp(CHAR.YUI)
		var riku := battle.member_hp(CHAR.RIKU)
		battle.bump()
		assert_has([CHAR.YUI, CHAR.RIKU], battle.last_target)
		var hit_yui := battle.last_target == CHAR.YUI
		assert_eq(battle.member_hp(CHAR.YUI), yui - int(hit_yui))
		assert_eq(battle.member_hp(CHAR.RIKU), riku - int(not hit_yui))
		assert_eq(battle.state, ClassicRound.State.LOST if i == 19 else ClassicRound.State.PLAYING)
	assert_eq(battle.member_hp(CHAR.YUI), 0)
	assert_eq(battle.member_hp(CHAR.RIKU), 0)
	battle.advance(100.0)
	assert_eq(battle.bumps, 20)


func test_both_recruits_can_be_the_first_target() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var first_targets := {}
	for seed_value in 16:
		var battle := StoryBattleRound.new(48, null, seed_value, party)
		battle.bump()
		first_targets[battle.last_target] = true
	assert_has(first_targets, CHAR.YUI)
	assert_has(first_targets, CHAR.RIKU)


func test_only_completed_rises_attack_including_each_elapsed_timer_interval() -> void:
	var battle := StoryBattleRound.new(48, ClassicSettings.new(), 501)
	watch_signals(battle)
	battle.toggle_pause()
	battle.bump()
	battle.advance(battle.row_seconds)
	assert_eq(battle.member_hp(CHAR.YUI), 10)
	battle.toggle_pause()
	battle.advance(3 * battle.row_seconds)
	assert_eq(battle.bumps, 3)
	assert_eq(battle.member_hp(CHAR.YUI), 7)
	battle.cells[0] = CHAR.YUI
	battle.bump()
	assert_eq(battle.state, ClassicRound.State.LOST)
	assert_false(battle.party_defeated)
	assert_eq(battle.member_hp(CHAR.YUI), 7)
	assert_signal_emit_count(battle, "party_member_hit", 3)


func test_resting_companions_cannot_fight_or_prevent_defeat() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.STOICA)
	party.rest_at_guild()
	party.dismiss_companions()
	var battle := StoryBattleRound.new(48, ClassicSettings.new(), 501, party, StoryBattleRound.Opening.AMBUSH)
	assert_eq(battle.member_hp(CHAR.STOICA), 0)
	assert_false(party.spend_special(CHAR.STOICA))
	assert_eq(party.member_hp(CHAR.STOICA), 10)
	for i in 9:
		battle.cells.fill(0)
		battle.bump()
		assert_eq(battle.last_target, CHAR.YUI)
	assert_true(battle.party_defeated)
	assert_eq(party.member_hp(CHAR.STOICA), 10)
