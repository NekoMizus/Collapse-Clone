extends GutTest

const SAND := preload("res://game/story/battle/encounters/sand_crab_encounter.tres")
const HERMIT := preload("res://game/story/battle/encounters/hermit_crab_encounter.tres")
const GULL := preload("res://game/story/battle/encounters/seagull_encounter.tres")
const MIMIC := preload("res://game/story/battle/encounters/sandcastle_mimic_encounter.tres")
const BOSS := preload("res://game/story/battle/encounters/giant_crab_encounter.tres")
const YUI := StoryParty.Character.YUI
const STOICA := StoryParty.Character.STOICA


class Battle extends StoryBattleRound:
	var steal := false
	var sand := false

	func _roll_one_in(odds: int) -> bool:
		return (steal and odds == STEAL_ODDS) or (sand and odds == 2)


func test_sand_crab_takes_only_largest_connected_horde_of_hit_member() -> void:
	var battle := Battle.new(18, SAND, 1)
	assert_true(battle.rise_on_clear)
	battle.cells.fill(0)
	battle.incoming = PackedByteArray([YUI, YUI, STOICA, STOICA, STOICA, STOICA, YUI, YUI, YUI, 0, 0, YUI])
	battle.incoming[7] |= ClassicRound.BOMB_FLAG
	battle.bump()
	assert_eq(battle.pinched, 3)
	assert_eq(battle.cells.count(STOICA), 4)
	assert_eq(battle.cells.count(YUI), 3)
	assert_eq(battle.score, 0)
	assert_eq(battle.earned_xp, 0)
	assert_eq(battle.health, 18)
	assert_eq(battle.party.special_charge(YUI), StoryParty.SPECIAL_PER_HP_LOST)
	battle.incoming.fill(0)
	battle.bump()
	assert_eq(battle.pinched, 2)
	assert_eq(battle.cells.count(YUI), 1)


func test_hermit_guard_refreshes_per_hit_without_stacking_or_inflating_xp() -> void:
	var battle := Battle.new(18, HERMIT, 2)
	assert_true(battle.rise_on_clear)
	for expected in [4, 2, 2]:
		battle.cells.fill(0)
		for i in 4:
			battle.cells[-1 - i] = ClassicRound.shaped_block(YUI, ClassicRound.Shape.CLUB)
		battle.clear_at(Vector2i(11, 15))
		assert_eq(battle.last_hit_dealt, expected)
		assert_eq(battle.last_xp, 4)
		assert_eq(battle.enemy_defence(), 2)
		battle.bump()
		assert_eq(battle.enemy_defence(), 2)


func test_gull_steals_one_held_consumable_only_on_successful_roll() -> void:
	var battle := Battle.new(40, GULL, 3)
	assert_true(battle.drop_on_clear)
	assert_false(battle.rise_on_clear)
	var party := battle.party
	for item in [&"royal_carapace", &"magical_girl_manga", &"shell", &"bandage"]:
		party.add_item(item)
	party.move_to_display(&"bandage")
	party.add_item(&"hot_dog", 2)
	battle.bump()
	assert_eq(party.item_count(&"hot_dog"), 2)
	battle.steal = true
	battle.bump()
	assert_eq(battle.stolen_item, &"hot_dog")
	assert_eq(party.item_count(&"hot_dog"), 1)
	assert_eq(party.use_item(&"hot_dog", YUI), 2)
	battle.bump()
	assert_eq(battle.stolen_item, &"")
	assert_eq(party.display[&"bandage"], 1)
	assert_eq(party.held_items().size(), 3)
	for item in [&"bandage", &"gelatin", &"mana_potion", &"blue_bomb", &"black_bomb"]:
		party.add_item(item)
		assert_eq(party.steal_consumable(battle._rng), item)


func test_mimic_hides_three_rises_without_rewriting_blocks_or_matches() -> void:
	var battle := Battle.new(54, MIMIC, 4)
	assert_true(battle.rise_on_clear)
	battle.party.skills_for(YUI).earn(&"hp", 30)
	battle.bump()
	battle.bump()
	assert_gte(battle.sandcastle_column, 0)
	var next := battle.incoming.duplicate()
	var before := battle.cells.slice(12)
	battle.bump()
	before.append_array(next)
	assert_eq(battle.cells, before)
	assert_eq(battle.sandcastle_column, -1)
	for remaining in [3, 2, 1]:
		assert_eq(battle.sand_turns, remaining)
		assert_eq(battle.horde_colors.count(0), battle.cells.size())
		assert_gt(battle.hint_price, 0)
		battle.bump()
	assert_eq(battle.sand_turns, 0)
	assert_lt(battle.horde_colors.count(0), battle.cells.size())


func test_boss_returns_after_each_guard_without_spillover_or_early_rewards() -> void:
	var battle := Battle.new(42, BOSS, 5, null, StoryBattleRound.Opening.PLAYER_FIRST)
	assert_true(battle.rise_on_clear)
	assert_eq(battle.boss_health, 41)
	assert_eq(battle.settings.ability, ClassicSettings.Ability.SHELL_GUARD)
	battle._hit_enemy(3)
	assert_true(battle.guarded)
	assert_eq(battle.boss_health, 41)
	battle._hit_enemy(999)
	assert_eq(battle.health, 41)
	assert_eq(battle.max_health, 42)
	assert_false(battle.guarded)
	assert_true(battle.drops.is_empty())
	battle.sand = true
	battle._hit_enemy(20)
	assert_eq(battle.settings.ability, ClassicSettings.Ability.PINCH)
	battle._hit_enemy(999)
	assert_eq(battle.health, 21)
	assert_eq(battle.state, ClassicRound.State.PLAYING)
	battle._hit_enemy(21)
	assert_eq(battle.state, ClassicRound.State.WON)
	assert_eq(battle.drops[&"royal_carapace"], 1)
	assert_eq(battle.drops[&"crab_claw"], 2)


func test_royal_carapace_protects_only_while_carried_and_does_not_stack() -> void:
	var battle := Battle.new(42, BOSS, 6)
	var party := battle.party
	assert_eq(battle._incoming_damage(YUI, 4), 4)
	party.add_item(&"royal_carapace", 2)
	assert_eq(battle._incoming_damage(YUI, 4), 2)
	party.move_to_display(&"royal_carapace")
	assert_eq(battle._incoming_damage(YUI, 4), 2)
	party.move_to_display(&"royal_carapace")
	assert_eq(battle._incoming_damage(YUI, 4), 4)


func test_gear_bonuses_apply_to_the_wearer_without_changing_levels_or_xp() -> void:
	var battle := Battle.new(42, SAND, 6)
	var party := battle.party
	party.invite(STOICA)
	for item in [&"crab_claw", &"shell", &"rabbit_hide"]:
		party.add_item(item)
		party.change_gear(YUI, StoryParty.ITEM_DATABASE[item].gear_slot, item)
	var blocks := PackedByteArray([ClassicRound.shaped_block(YUI, ClassicRound.Shape.SPADE)])
	assert_eq(battle._resolve_blocks(YUI, blocks), 2)
	assert_eq(party.skills_for(YUI).level(&"attack"), 1)
	assert_eq(party.skills_for(YUI).experience(&"attack"), 1)
	assert_eq(battle._incoming_damage(YUI, 6), 2)
	assert_eq(battle._incoming_damage(STOICA, 6), 6)
	party.add_item(&"royal_carapace", 2)
	party.change_gear(YUI, StoryItem.GearSlot.SHIELD, &"royal_carapace")
	assert_eq(battle._incoming_damage(STOICA, 6), 3)
	party.move_to_display(&"royal_carapace")
	assert_eq(battle._incoming_damage(STOICA, 6), 3)
	assert_eq(battle._incoming_damage(YUI, 8), 2)


func test_beach_drops_and_mimic_pool() -> void:
	assert_eq(SAND.extra_drop_percent, {&"bucket_of_sand": 50})
	assert_eq(HERMIT.extra_drop_percent, {&"shell": 50})
	assert_eq(GULL.extra_drop_percent, {&"feather": 100, &"hot_dog": 25})
	for rules in [SAND, HERMIT, GULL, BOSS]:
		assert_eq(rules.drop_chance_percent, 100)
		var battle := Battle.new(1, rules, 7)
		battle._hit_enemy(1)
		if rules == GULL:
			assert_has(battle.drops, &"raw_bird_meat")
			assert_has(battle.drops, &"feather")
		elif rules == BOSS:
			assert_eq(battle.drops, {&"royal_carapace": 1})
		else:
			assert_has(battle.drops, &"crab_claw")
	var seen := {}
	for i in 150:
		var mimic := Battle.new(1, MIMIC, i)
		mimic._hit_enemy(1)
		assert_between(mimic.gold, 100, 1000)
		assert_between(mimic.drops.size(), 1, 4)
		seen.merge(mimic.drops)
	for item in StoryParty.ITEM_DATABASE:
		assert_eq(seen.has(item), not StoryParty.ITEM_DATABASE[item].key_item, item)
