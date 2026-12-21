extends GutTest

const Mode := StoryDifficulty.Mode
const Opening := StoryBattleRound.Opening
const State := ClassicRound.State
const YUI := StoryParty.Character.YUI
const STOICA := StoryParty.Character.STOICA
const Femme := preload("res://game/story/battle/femme_round.gd")
const CRAB := preload("res://game/story/battle/encounters/giant_crab_encounter.tres")

var party: StoryParty
var rules: ClassicSettings


func before_each() -> void:
	party = StoryParty.new()
	rules = ClassicSettings.new()
	rules.enemy_stats = {&"attack": 2, &"defence": 2, &"speed": 2, &"hp": 2}
	rules.rise_increase = 1.0


func fight(mode: StoryDifficulty.Mode, rating := 0) -> StoryBattleRound:
	return StoryBattleRound.new(48, rules, 123, party, Opening.NEUTRAL,
			false, StoryDifficulty.new(mode, party, rating))


func test_fixed_modes_scale_one_copy_including_acceleration_and_leave_xp_alone() -> void:
	var normal := fight(Mode.NORMAL)
	var hard := fight(Mode.HARD)
	var easy := fight(Mode.EASY)
	assert_eq(easy.max_health, 48)
	assert_eq(normal.max_health, 72)
	assert_eq(hard.max_health, 144)
	assert_eq(easy.row_seconds, 8.0)
	assert_almost_eq(normal.row_seconds, 8.0 / 1.5, 0.0001)
	assert_eq(hard.row_seconds, normal.row_seconds / 2.0)
	assert_eq(rules.rise_speed, 7.5)
	assert_eq(rules.rise_increase, 1.0)
	assert_eq(normal.settings.rise_increase, 1.5)
	assert_eq(hard.settings.rise_increase, 3.0)
	for skill in StorySkills.NAMES:
		assert_eq(easy.enemy_level(skill), 2)
		assert_gt(normal.enemy_level(skill), easy.enemy_level(skill))
		assert_gt(hard.enemy_level(skill), normal.enemy_level(skill))
		assert_eq(hard.xp_per_block(skill), 2)
	hard.cells.fill(0)
	for i in 4:
		hard.cells[-1 - i] = ClassicRound.shaped_block(YUI, ClassicRound.Shape.SPADE)
	hard.clear_at(Vector2i(11, 15))
	assert_eq(hard.last_xp, 8)
	assert_eq(hard.last_hit_dealt, 1)
	hard.advance(hard.row_seconds)
	assert_eq(hard.last_hit_received, 4)
	assert_eq(fight(Mode.HARD).max_health, hard.max_health)


func test_scaling_uses_active_members_once_and_respects_strategy() -> void:
	rules.battle_mode = ClassicSettings.BattleMode.STRATEGY
	var first := fight(Mode.SCALED)
	party.invite(STOICA)
	for skill in StorySkills.NAMES:
		party.skills_for(STOICA).earn(skill, 150)
	party.dismiss_companions()
	var resting := fight(Mode.SCALED)
	party.invite(STOICA)
	var together := fight(Mode.SCALED)
	assert_eq(resting.max_health, first.max_health)
	assert_eq(resting.row_seconds, first.row_seconds)
	assert_gt(together.max_health, first.max_health)
	assert_lt(together.row_seconds, first.row_seconds)
	assert_gt(together.settings.rise_increase, first.settings.rise_increase)
	var attack := together.enemy_level(&"attack")
	for skill in StorySkills.NAMES:
		assert_eq(resting.enemy_level(skill), first.enemy_level(skill))
		assert_gt(together.enemy_level(skill), first.enemy_level(skill))
		party.skills_for(YUI).earn(skill, 500)
	assert_eq(together.enemy_level(&"attack"), attack)
	assert_gt(fight(Mode.SCALED).enemy_level(&"attack"), attack)
	together.advance(1000.0)
	assert_eq(together.bumps, 0)
	together.cells.fill(YUI)
	together.health = 9999
	together.clear_at(Vector2i.ZERO)
	assert_eq(together.bumps, 1)


func test_adaptive_uses_clears_and_actual_damage_and_changes_only_the_next_fight() -> void:
	var scaled := fight(Mode.SCALED)
	var strong := fight(Mode.ADAPTIVE)
	assert_eq(strong.max_health, scaled.max_health)
	assert_eq(strong.row_seconds, scaled.row_seconds)
	strong.cells.fill(YUI)
	strong.clear_at(Vector2i.ZERO)
	assert_eq(strong.state, State.WON)
	var rating := strong.difficulty.next_rating(strong)
	assert_gt(rating, 0)
	assert_eq(strong.max_health, scaled.max_health)
	var small := fight(Mode.ADAPTIVE)
	small.cells.fill(0)
	for i in 3:
		small.cells[-1 - i] = YUI
	small.health = 1
	small.clear_at(Vector2i(11, 15))
	assert_lt(small.difficulty.next_rating(small), rating)
	var next := fight(Mode.ADAPTIVE, rating)
	assert_gt(next.max_health, scaled.max_health)
	assert_lt(next.row_seconds, scaled.row_seconds)
	next.cells.fill(0)
	next.bump()
	assert_eq(next.hp_lost, next.last_hit_received)
	next.cells[0] = YUI
	next.bump()
	assert_eq(next.state, State.LOST)
	assert_lt(next.difficulty.next_rating(next), rating)
	var retry := fight(Mode.ADAPTIVE, next.difficulty.next_rating(next))
	retry.cells[0] = YUI
	retry.bump()
	var struggling := fight(Mode.ADAPTIVE, retry.difficulty.next_rating(retry))
	assert_lt(struggling.max_health, scaled.max_health)
	assert_gt(struggling.row_seconds, scaled.row_seconds)
	var costly := fight(Mode.ADAPTIVE, rating)
	for i in 5:
		costly.bump()
		party.rest_at_guild()
	assert_gte(costly.hp_lost, party.member_max_hp(YUI))
	costly._hit_enemy(999)
	assert_lt(costly.difficulty.next_rating(costly), rating)
	var fled := fight(Mode.ADAPTIVE, rating)
	assert_eq(fled.difficulty.next_rating(fled), rating)
	fled.state = State.FLED
	assert_eq(fled.difficulty.next_rating(fled), rating)


func test_boss_and_summons_share_one_scale_and_preserve_the_originals() -> void:
	var battle := StoryBattleRound.new(42, CRAB, 1, party, Opening.PLAYER_FIRST,
			false, StoryDifficulty.new(Mode.HARD))
	var boss_hp := battle.boss_health
	assert_gt(boss_hp, 41)
	assert_gt(battle.max_health, StoryBattleRound.CRAB_HP)
	assert_true(battle.rise_on_clear)
	battle._hit_enemy(999)
	assert_eq(battle.health, boss_hp)
	assert_eq(battle.max_health, boss_hp + 1)
	assert_eq(battle.settings.rise_speed, CRAB.rise_speed * 3.0)
	assert_eq(CRAB.rise_speed, ClassicSettings.DEFAULT_RISE_SPEED)


func test_time_boss_keeps_her_own_stat_scaling_and_five_rise_cycle() -> void:
	var boss := autofree(OverworldMonster.new()) as OverworldMonster
	party.invite(STOICA)
	Femme.prepare(boss, party)
	var battle := Femme.new(boss.health, boss.encounter, 123, party, Opening.NEUTRAL,
			true, StoryDifficulty.new(Mode.SCALED, party))
	assert_gt(battle.max_health, boss.health)
	assert_lt(battle.row_seconds, 2.0)
	assert_eq(battle.enemy_defence(), boss.encounter.enemy_level(&"defence"))
	battle.advance(5.0 * battle.row_seconds + 0.01)
	assert_true(battle.rise_on_clear)
	assert_eq(battle.skip_left, 2)
	assert_eq(boss.encounter.rise_speed, 30.0)


func test_save_defaults_and_rating_limits() -> void:
	assert_eq(StoryDifficulty.saved_mode({}), Mode.NORMAL)
	assert_eq(StoryDifficulty.saved_mode({"line": 1}), Mode.EASY)
	for invalid in [null, -1, 5, "Hard"]:
		assert_eq(StoryDifficulty.saved_mode({"difficulty": invalid}), Mode.NORMAL)
	assert_eq(StoryDifficulty.saved_rating({"adaptive_rating": "bad"}), 0)
	assert_eq(StoryDifficulty.saved_rating({"adaptive_rating": -999}), StoryDifficulty.MIN_RATING)
	assert_eq(StoryDifficulty.saved_rating({"adaptive_rating": 999}), StoryDifficulty.MAX_RATING)
