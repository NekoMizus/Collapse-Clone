extends GutTest

const WOLF := preload("res://game/story/battle/encounters/wolf_encounter.tres")
const ALPHA := preload("res://game/story/battle/encounters/alpha_encounter.tres")
const CHAR := StoryParty.Character


func test_panic_lands_on_the_matching_ally_and_never_slimes() -> void:
	var battle := StoryBattleRound.new(48, WOLF, 31)
	battle.party.unlock(CHAR.STOICA)
	assert_true(battle.drop_on_clear)
	assert_eq(battle.drop_index, -1)
	for i in 12:
		battle.cells.fill(0)
		for j in 3:
			battle.cells[-1 - j] = CHAR.YUI
		assert_gt(battle.clear_at(Vector2i(11, 15)), 0)
		assert_gte(battle.drop_index, 0)
		var target := ClassicRound.block_kind(battle.cells[battle.drop_index])
		if battle.member_hp(target) > 0:
			assert_eq(battle.bleed_ticks(target), 5)
		else:
			assert_eq(battle.bleed_ticks(target), 0)
	battle.bump()
	assert_eq(battle.drop_index, -1)
	assert_eq(battle.slime_turns(battle.last_target), 0)


func test_bleed_is_per_ally_pauses_and_stops_after_five_ticks() -> void:
	var battle := StoryBattleRound.new(48, WOLF, 1)
	battle.party.unlock(CHAR.STOICA)
	battle._land_block(0, ClassicRound.shaped_block(CHAR.YUI, ClassicRound.Shape.HEART))
	battle.advance(0.75)
	battle._land_block(1, CHAR.STOICA | ClassicRound.BOMB_FLAG)
	battle._land_block(2, CHAR.YUI)
	battle.state = ClassicRound.State.PAUSED
	battle.advance(20)
	assert_eq(battle.member_hp(CHAR.YUI), 10)
	battle.state = ClassicRound.State.PLAYING
	battle.advance(0.25)
	assert_eq(battle.member_hp(CHAR.YUI), 9)
	assert_eq(battle.member_hp(CHAR.STOICA), 10)
	battle.advance(4.0)
	assert_eq(battle.bleed_ticks(CHAR.YUI), 0)
	assert_eq(battle.bleed_ticks(CHAR.STOICA), 1)
	battle.advance(1.9)
	assert_eq(battle.member_hp(CHAR.YUI), 5)
	assert_eq(battle.member_hp(CHAR.STOICA), 5)
	assert_eq(battle.bleed_ticks(CHAR.STOICA), 0)


func test_bleeding_can_trigger_kuro_rescue_and_ends_on_victory() -> void:
	var battle := StoryBattleRound.new(72, ALPHA, 8, null, StoryBattleRound.Opening.NEUTRAL, true)
	battle.party.take_damage(CHAR.YUI, 9)
	battle._land_block(0, CHAR.YUI)
	battle.advance(2.5)
	assert_true(battle.rescue_pending)
	assert_eq(battle.bleed_ticks(CHAR.YUI), 0)
	battle.finish_rescue()
	battle._land_block(1, CHAR.RIKU)
	battle._hit_enemy(72)
	battle.advance(5)
	assert_eq(battle.bleed_ticks(CHAR.RIKU), 0)
	assert_eq(battle.member_hp(CHAR.RIKU), 10)
	battle.dismiss_riku()


func test_independent_drops_and_alpha_exclusive_fang() -> void:
	for rules in [WOLF, ALPHA]:
		assert_eq(rules.drop_item, &"white_wolf_pelt")
		assert_eq(rules.drop_chance_percent, 100)
		assert_eq(rules.extra_drop_percent.frostfang, 50)
		assert_eq(rules.extra_drop_percent.silver_whisker, 60)
		assert_eq(rules.extra_drop_percent.get(&"alphafang", 0), 1 if rules == ALPHA else 0)
		var quantities := {}
		for seed_value in 64:
			var battle := StoryBattleRound.new(1, rules, seed_value)
			for item in battle.settings.extra_drop_percent:
				battle.settings.extra_drop_percent[item] = 100
			battle._hit_enemy(1)
			assert_eq(battle.drops.white_wolf_pelt, 1)
			assert_eq(battle.drops.frostfang, 1)
			assert_eq(battle.drops.get(&"alphafang", 0), 1 if rules == ALPHA else 0)
			quantities[battle.drops.silver_whisker] = true
		var values := quantities.keys()
		values.sort()
		assert_eq(values, [1, 2, 3, 4, 5, 6])
