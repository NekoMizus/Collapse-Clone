extends GutTest

const Femme := preload("res://game/story/battle/femme_round.gd")
const Mode := ClassicSettings.BattleMode
const C := StoryParty.Character
var party: StoryParty
var enemy: OverworldMonster
var fight: Femme


func before_each() -> void:
	party = StoryParty.new()
	party.invite(C.STOICA)
	party.rest_at_guild()
	enemy = autofree(OverworldMonster.new())
	Femme.prepare(enemy, party)
	fight = Femme.new(enemy.health, enemy.encounter, 483, party)


func _hp() -> int:
	return party.member_hp(C.YUI) + party.member_hp(C.STOICA)


func _make_match() -> Vector2i:
	fight.cells.fill(0)
	for i in 3:
		fight.cells[-1 - i] = C.YUI
	return Vector2i(fight.settings.grid_x - 1, fight.settings.grid_y - 1)


func _to_panic() -> void:
	fight.advance(11.0)
	for i in 3:
		fight.clear_at(_make_match())


func test_strategy_takes_two_real_hits_then_waits_for_three_clears() -> void:
	fight.advance(9.99)
	assert_eq(fight.bumps, 4)
	assert_eq(fight.settings.battle_mode, Mode.CLASSIC)
	fight.advance(0.02)
	assert_eq(fight.bumps, 5)
	assert_true(fight.locked)
	assert_true(fight.rise_on_clear)
	assert_eq(fight.skip_left, 2)
	var before := _hp()
	fight.advance(0.35)
	assert_eq(fight.bumps, 6)
	assert_lt(_hp(), before)
	before = _hp()
	fight.advance(30)
	assert_lt(_hp(), before)
	assert_eq(fight.bumps, 7)
	assert_false(fight.locked)
	for i in 3:
		assert_gt(fight.clear_at(_make_match()), 0)
		assert_eq(fight.bumps, i + 8)
	assert_eq(fight.settings.battle_mode, Mode.PANIC)
	assert_true(fight.drop_on_clear)
	assert_false(fight.rise_on_clear)
	assert_eq(fight.stopped, 3.0)


func test_stop_blocks_matches_bombs_and_specials_without_spending_them() -> void:
	_to_panic()
	var at := _make_match()
	party.add_item(&"black_bomb")
	party.add_item(&"green_bomb")
	fight.cells[-4] = ClassicRound.BLACK_BOMB
	var hp := fight.health
	assert_eq(fight.clear_at(at), 0)
	assert_eq(fight.clear_at(at + Vector2i.LEFT * 3), 0)
	assert_eq(fight.use_special(C.YUI), 0)
	assert_true(party.special_ready(C.YUI))
	for bomb: StringName in [&"black_bomb", &"green_bomb"]:
		assert_eq(fight.use_bomb(bomb, at), 0)
		assert_eq(party.item_count(bomb), 1)
	assert_eq(fight.health, hp)
	assert_false(fight.try_escape())
	fight.advance(2.5)
	assert_eq(fight.bumps, 11)
	assert_eq(fight.stopped, 0.5)
	fight.toggle_pause()
	fight.advance(12.0)
	assert_eq(fight.stopped, 0.5)
	fight.toggle_pause()
	fight.advance(0.5)
	assert_false(fight.locked)
	assert_gt(fight.clear_at(at + Vector2i.UP), 0)
	assert_ne(fight.drop_index, -1)
	assert_eq(fight.bumps, 11)


func test_cycle_returns_to_classic_then_strategy_and_leaves_template_alone() -> void:
	_to_panic()
	fight.advance(10.25)
	assert_eq(fight.bumps, 15)
	assert_eq(fight.settings.battle_mode, Mode.CLASSIC)
	assert_eq(fight.stopped, 2.75)
	assert_false(fight.drop_on_clear)
	fight.cells.fill(0)
	party.rest_at_guild()
	fight.advance(10.6)
	assert_eq(fight.bumps, 22)
	assert_eq(fight.settings.battle_mode, Mode.STRATEGY)
	assert_eq(enemy.encounter.battle_mode, Mode.CLASSIC)


func test_skip_can_overflow_or_pause_for_rescue() -> void:
	fight.advance(10.0)
	fight.cells[0] = C.YUI
	fight.advance(0.8)
	assert_eq(fight.bumps, 5)
	assert_eq(fight.state, ClassicRound.State.LOST)
	fight = Femme.new(enemy.health, enemy.encounter, 483, party)
	party.rest_at_guild()
	fight.advance(10.0)
	party.take_damage(C.STOICA, 999)
	party.take_damage(C.YUI, party.member_hp(C.YUI) - 1)
	fight.advance(1.0)
	assert_true(fight.rescue_pending)
	assert_eq(fight.bumps, 6)
	fight.finish_rescue()
	fight.advance(1.0)
	assert_eq(fight.bumps, 7)
	assert_false(fight.locked)
	fight.dismiss_riku()


func test_scaling_uses_participants_and_stays_fixed_during_battle() -> void:
	var initial := fight.max_health
	party.skills_for(C.YUI).earn(&"attack", 200)
	party.skills_for(C.YUI).earn(&"defence", 200)
	party.skills_for(C.YUI).earn(&"hp", 200)
	Femme.prepare(enemy, party)
	assert_gt(enemy.health, initial)
	assert_gt(enemy.encounter.enemy_level(&"attack"), fight.enemy_level(&"attack"))
	assert_eq(fight.max_health, initial)
	var stronger := enemy.health
	party.invite(C.PATRICIA)
	party.dismiss_companions()
	party.invite(C.STOICA)
	Femme.prepare(enemy, party)
	assert_eq(enemy.health, stronger)
