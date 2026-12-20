extends GutTest

const BAT := preload("res://game/story/battle/encounters/bat_encounter.tres")
const SNAKE := preload("res://game/story/battle/encounters/snake_encounter.tres")
const FROG := preload("res://game/story/battle/encounters/frog_encounter.tres")
const BEAR := preload("res://game/story/battle/encounters/bear_encounter.tres")
const YUI := StoryParty.Character.YUI
const STOICA := StoryParty.Character.STOICA


class Battle extends StoryBattleRound:
	var special := false

	func _roll_one_in(odds: int) -> bool:
		return special and odds == 5


func test_cave_panic_drops_without_wolf_bleeding_or_slime() -> void:
	for rules in [BAT, SNAKE, BEAR]:
		var battle := Battle.new(36, rules, 9)
		battle.cells.fill(0)
		for i in 3:
			battle.cells[-1 - i] = YUI
		battle.clear_at(Vector2i(11, 15))
		assert_gte(battle.drop_index, 0)
		assert_eq(battle.bumps, 0)
		battle._land_block(0, YUI)
		assert_eq(battle.bleed_ticks(YUI), 0)
		battle.bump()
		assert_eq(battle.slime_turns(YUI), 0)


func test_bat_splits_a_single_hit_and_can_knock_out_both_allies() -> void:
	var battle := Battle.new(36, BAT, 5)
	battle.party.unlock(STOICA)
	watch_signals(battle)
	battle.bump()
	assert_ne(battle.last_target, battle.split_target)
	assert_eq(battle.member_hp(YUI), 9)
	assert_eq(battle.member_hp(STOICA), 9)
	assert_signal_emit_count(battle, "party_member_hit", 2)
	battle.party.take_damage(YUI, 8)
	battle.party.take_damage(STOICA, 8)
	battle.bump()
	assert_true(battle.party_defeated)
	var solo := Battle.new(36, BAT, 5)
	solo.bump()
	assert_eq(solo.member_hp(YUI), 8)


func test_poison_destroys_only_matching_blocks_without_rewards_or_panic_drops() -> void:
	var battle := Battle.new(48, SNAKE, 3)
	battle.bump()
	assert_true(battle.party.poison_timers.is_empty())
	battle.special = true
	battle.advance(battle.row_seconds + 1.0)
	assert_has(battle.party.poison_timers, YUI)
	battle.cells.fill(0)
	for i in 3:
		battle.cells[-1 - i] = ClassicRound.shaped_block(YUI, ClassicRound.Shape.SPADE)
	battle.cells[-4] = STOICA
	battle._refresh_hint()
	assert_gt(battle.hint_price, 0)
	var charge := battle.party.special_charge(YUI)
	battle.toggle_pause()
	battle.advance(20)
	battle.toggle_pause()
	battle.advance(0.99)
	assert_eq(battle._all_of_kind(YUI).size(), 3)
	battle.advance(0.01)
	assert_eq(battle._all_of_kind(YUI).size(), 2)
	assert_eq(battle.hint_price, 0)
	battle.advance(2.0)
	assert_false(battle.horde_colors.has(YUI))
	assert_eq(battle.cells.count(STOICA), 1)
	assert_eq(battle.drop_index, -1)
	assert_eq(battle.earned_xp, 0)
	assert_eq(battle.score, 0)
	assert_eq(battle.health, 48)
	assert_eq(battle.party.special_charge(YUI), charge)
	battle.party.add_item(&"gelatin")
	assert_eq(battle.party.use_item(&"gelatin", YUI), 3)
	battle.advance(2.0)
	assert_eq(battle._all_of_kind(YUI).size(), 1)
	assert_true(battle.party.poison_timers.is_empty())


func test_poison_follows_each_member_until_healed_across_saves_and_battles() -> void:
	var party := StoryParty.new()
	party.unlock(STOICA)
	for member in [YUI, STOICA]:
		party.take_damage(member, 2)
		party.inflict_poison(member)
	var snake := Battle.new(48, SNAKE, 2, party)
	snake.advance(1.5)
	snake._hit_enemy(48)
	snake.advance(10.0)
	var restored := StoryParty.new()
	restored.restore(party.snapshot())
	restored.skills_for(STOICA).earn(&"hp", 10)
	assert_false(restored.poison_timers.has(STOICA))
	var frog := Battle.new(36, FROG, 2, restored)
	frog.cells.fill(0)
	frog.cells[-1] = YUI | ClassicRound.BOMB_FLAG
	frog.cells[-2] = STOICA
	frog.advance(0.5)
	assert_eq(frog.cells.count(0), frog.cells.size() - 1)
	assert_eq(frog.cells.count(STOICA), 1)
	assert_eq(frog.health, 36)
	restored.rest_at_guild()
	assert_true(restored.poison_timers.is_empty())


func test_frog_heals_once_per_hit_up_to_maximum_but_cannot_revive() -> void:
	var battle := Battle.new(36, FROG, 1, null, StoryBattleRound.Opening.PLAYER_FIRST)
	assert_eq(battle.health, 36)
	assert_eq(battle.last_healed, 1)
	assert_false(battle.drop_on_clear)
	assert_false(battle.rise_on_clear)
	battle._hit_enemy(5)
	assert_eq(battle.health, 33)
	battle._hit_enemy(1)
	assert_eq(battle.health, 34)
	battle._hit_enemy(34)
	assert_eq(battle.state, ClassicRound.State.WON)
	assert_eq(battle.health, 0)
	assert_eq(battle.last_healed, 0)


func test_bear_doubles_damage_on_one_in_five_roll() -> void:
	var battle := Battle.new(96, BEAR, 8)
	battle.bump()
	assert_eq(battle.last_hit_received, 3)
	battle.special = true
	battle.bump()
	assert_true(battle.enemy_critical)
	assert_eq(battle.last_hit_received, 6)


func test_cave_loot_tables_and_independent_rolls() -> void:
	assert_eq(BAT.extra_drop_percent, {&"gelatin": 20})
	assert_true(FROG.extra_drop_percent.is_empty())
	assert_eq(SNAKE.extra_drop_percent.snake_hide, 100)
	assert_eq(BEAR.extra_drop_percent.bear_claw, 50)
	for color in StoryParty.DYES:
		assert_eq(SNAKE.extra_drop_percent[color], 1)
		assert_eq(BEAR.extra_drop_percent[color], 10)
	for rules in [SNAKE, BEAR]:
		assert_false(rules.extra_drop_percent.has(&"black_bomb"))
	var expected := {BAT: &"bat_wings", SNAKE: &"snake_venom", FROG: &"frog_legs", BEAR: &"bear_hide"}
	for rules in expected:
		assert_eq(rules.drop_chance_percent, 100)
		var battle := Battle.new(1, rules, 7)
		for item in battle.settings.extra_drop_percent:
			battle.settings.extra_drop_percent[item] = 100
		battle._hit_enemy(1)
		assert_eq(battle.drops[expected[rules]], 1)
		assert_eq(battle.drops.size(), 1 + rules.extra_drop_percent.size())
		for item in battle.drops:
			assert_not_null(StoryParty.ITEM_DATABASE[item].icon)
			assert_true(battle.party.add_item(item))
			assert_true(battle.party.move_to_display(item))
