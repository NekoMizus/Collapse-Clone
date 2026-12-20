extends GutTest

const CHAR := StoryParty.Character
const Shape := StoryBattleRound.Shape


func prepare_clear(battle: StoryBattleRound, kind: int, count: int, shape := Shape.SPADE) -> Vector2i:
	battle.cells.fill(0)
	for i in count:
		battle.cells[-1 - i] = StoryBattleRound.shaped_block(kind, shape)
	return Vector2i(battle.settings.grid_x - 1, battle.settings.grid_y - 1)


func test_skill_thresholds_exact_boundaries_and_multiple_level_carry() -> void:
	var skills := StorySkills.new()
	for skill in StorySkills.NAMES:
		assert_eq(skills.level(skill), 1)
		assert_eq(skills.experience(skill), 0)
	skills.earn(&"attack", 10)
	assert_eq(skills.level(&"attack"), 2)
	assert_eq(skills.experience(&"attack"), 0)
	skills.earn(&"speed", 65)
	assert_eq(skills.level(&"speed"), 4)
	assert_eq(skills.experience(&"speed"), 5)
	assert_eq(skills.next_level_cost(&"speed"), 40)
	skills.earn(&"hp", 4)
	assert_eq(skills.experience(&"hp"), 4)
	assert_eq(skills.level(&"attack"), 2)
	assert_eq(skills.experience(&"defence"), 0)


func test_only_an_hp_level_up_refills_the_injured_recruit() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	party.take_damage(CHAR.YUI, 2)
	party.take_damage(CHAR.RIKU, 4)
	var skills := party.skills_for(CHAR.RIKU)
	skills.earn(&"hp", 9)
	skills.earn(&"attack", 10)
	assert_eq(party.member_hp(CHAR.RIKU), 6)
	skills.earn(&"hp", 21)
	assert_eq(party.member_hp(CHAR.RIKU), 30)
	assert_eq(party.member_hp(CHAR.YUI), 8)


func test_face_clear_awards_its_owner_only_and_uses_the_matching_enemy_skill() -> void:
	var settings := ClassicSettings.new()
	settings.enemy_stats = {&"attack": 4, &"speed": 9, &"defence": 2, &"hp": 1}
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var battle := StoryBattleRound.new(20, settings, 123, party)
	var tile := prepare_clear(battle, CHAR.RIKU, 3)
	assert_eq(battle.clear_at(tile), 1300, "Score includes the sweep")
	assert_eq(battle.last_xp, 12, "XP is 3 blocks × enemy Attack level 4")
	assert_eq(battle.last_new_levels, {&"attack": 2})
	var riku := party.skills_for(CHAR.RIKU)
	assert_eq(riku.level(&"attack"), 2)
	assert_eq(riku.experience(&"attack"), 2)
	for skill: StringName in [&"speed", &"defence", &"hp"]:
		assert_eq(riku.experience(skill), 0)
	assert_eq(party.skills_for(CHAR.YUI).experience(&"attack"), 0)
	party.unlock(CHAR.RIKU)
	assert_same(riku, party.skills_for(CHAR.RIKU))


func test_blank_colors_match_separately_and_rejected_actions_never_award_xp() -> void:
	var party := StoryParty.new()
	var battle := StoryBattleRound.new(9, ClassicSettings.new(), 123, party)
	var tile := prepare_clear(battle, CHAR.PATRICIA, 3)
	battle.cells[-4] = CHAR.STOICA
	assert_eq(battle.clear_at(tile), 300)
	assert_eq(battle.last_clear_size, 3)
	assert_eq(battle.health, 6)
	assert_eq(battle.last_xp, 0)
	assert_null(party.skills_for(CHAR.PATRICIA))
	var skills := party.skills_for(CHAR.YUI)
	assert_eq(skills.experience(&"attack"), 0)
	tile = prepare_clear(battle, CHAR.YUI, 2)
	assert_eq(battle.clear_at(tile), 0)
	tile = prepare_clear(battle, CHAR.YUI, 6)
	battle.toggle_pause()
	assert_eq(battle.clear_at(tile), 0)
	assert_eq(battle.earned_xp, 0)
	battle.toggle_pause()
	battle.clear_at(tile)
	assert_eq(battle.state, ClassicRound.State.WON)
	assert_eq(skills.experience(&"attack"), 6)
	assert_eq(battle.clear_at(tile), 0)
	assert_eq(battle.earned_xp, 6)
	assert_eq(skills.experience(&"attack"), 6)


func test_attacker_comes_from_face_and_uses_attack_before_awarding_xp() -> void:
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var riku := party.skills_for(CHAR.RIKU)
	riku.earn(&"attack", 59) # Level 3, one XP short of level 4.
	var battle := StoryBattleRound.new(50, preload("res://game/story/battle/encounters/ember_encounter.tres"), 3, party)
	var tile := prepare_clear(battle, CHAR.RIKU, 4)
	battle.clear_at(tile)
	assert_eq(battle.last_hit_dealt, 6, "4 blocks × Riku Attack 3 / Ember Defence 2")
	assert_eq(riku.level(&"attack"), 4)
	battle.clear_at(prepare_clear(battle, CHAR.YUI, 4))
	assert_eq(battle.last_hit_dealt, 2, "Yui's Attack is still 1")
	battle.clear_at(prepare_clear(battle, CHAR.PATRICIA, 4))
	assert_eq(battle.last_hit_dealt, 4, "Plain blocks ignore the stat calculation")
	assert_eq(battle.last_xp, 0)
	assert_eq(battle.health, 38)


func test_enemy_uses_target_defence_and_an_unconscious_member_cannot_attack() -> void:
	var party := StoryParty.new()
	var battle := StoryBattleRound.new(50, preload("res://game/story/battle/encounters/ember_encounter.tres"), 3, party)
	battle.bump()
	assert_eq(battle.last_hit_received, 3)
	party.skills_for(CHAR.YUI).earn(&"defence", 10)
	battle.bump()
	assert_eq(battle.last_hit_received, 2, "3 Attack / 2 Defence rounds to 2")
	party.unlock(CHAR.RIKU)
	party.take_damage(CHAR.YUI, 20)
	battle.clear_at(prepare_clear(battle, CHAR.YUI, 4))
	assert_eq(battle.last_hit_dealt, 4)
	assert_eq(battle.last_xp, 0)
	assert_eq(party.member_hp(CHAR.YUI), 0)


func test_mixed_suits_train_four_skills_and_square_faces_still_attack() -> void:
	var settings := ClassicSettings.new()
	settings.enemy_stats = {&"attack": 3, &"speed": 4, &"defence": 2, &"hp": 5}
	var battle := StoryBattleRound.new(50, settings, 123)
	var tile := prepare_clear(battle, CHAR.YUI, 6)
	var shapes := [Shape.SQUARE, Shape.HEART, Shape.CLUB, Shape.SPADE, Shape.DIAMOND, Shape.HEART]
	for i in shapes.size():
		battle.cells[-1 - i] = StoryBattleRound.shaped_block(CHAR.YUI, shapes[i])
	battle._refresh_hint()
	battle.score = 1000
	assert_true(battle.buy_hint())
	assert_eq(battle.hinted_cells.size(), 6)
	assert_eq(battle.clear_at(tile), 1600)
	assert_eq(battle.last_xp_by_skill, {&"attack": 3, &"speed": 4, &"defence": 2, &"hp": 10})
	assert_eq(battle.last_xp, 19)
	assert_eq(battle.last_new_levels, {&"hp": 2})
	var skills := battle.party.skills_for(CHAR.YUI)
	assert_eq(skills.level(&"hp"), 2)
	assert_eq(battle.party.member_max_hp(CHAR.YUI), 20)
	assert_eq(battle.member_hp(CHAR.YUI), 20)
	assert_eq(skills.experience(&"hp"), 0)
	for skill: StringName in [&"attack", &"speed", &"defence"]:
		assert_eq(skills.experience(skill), battle.last_xp_by_skill[skill])
	tile = prepare_clear(battle, CHAR.YUI, 3, Shape.SQUARE)
	assert_eq(battle.clear_at(tile), 1300)
	assert_gt(battle.last_hit_dealt, 0)
	assert_eq(battle.last_xp, 0)
	assert_true(battle.last_xp_by_skill.is_empty())
	assert_true(battle.last_new_levels.is_empty())
	assert_eq(battle.earned_xp, 19)


func test_dealt_shapes_reach_the_board_and_follow_their_blocks_when_settling() -> void:
	var battle := StoryBattleRound.new(50, null, 42)
	var shapes := {}
	for block in battle.cells + battle.incoming:
		if block:
			shapes[StoryBattleRound.shape_of(block)] = true
	assert_eq(shapes.size(), Shape.size())
	var preview := battle.incoming.duplicate()
	battle.bump()
	assert_eq(battle.cells.slice(-battle.settings.grid_x), preview)
	var tile := prepare_clear(battle, CHAR.YUI, 3)
	var falling := StoryBattleRound.shaped_block(CHAR.RIKU, Shape.DIAMOND)
	battle.cells[-1 - battle.settings.grid_x] = falling
	battle.clear_at(tile)
	assert_eq(battle.cells.count(falling), 1)
	assert_eq(battle.cells.count(0), battle.cells.size() - 1)
	@warning_ignore("integer_division")
	var center := battle.settings.grid_x / 2
	assert_eq(battle.cells[-battle.settings.grid_x + center], falling)


func test_overworld_speed_has_small_early_gains_and_a_ceiling() -> void:
	assert_eq(StorySkills.overworld_speed_multiplier(1), 1.0)
	assert_almost_eq(StorySkills.overworld_speed_multiplier(2), 1.05, 0.0001)
	assert_eq(StorySkills.overworld_speed_multiplier(10), 1.25)
	assert_between(StorySkills.overworld_speed_multiplier(1000), 1.49, 1.5)


func test_kuro_trains_before_the_intro_ends_without_fighting_and_keeps_xp_on_reload() -> void:
	var battle := StoryBattleRound.new(60, preload("res://game/story/battle/encounters/ember_encounter.tres"), 3)
	battle.clear_at(prepare_clear(battle, CHAR.RIKU, 4))
	assert_eq(battle.last_hit_dealt, 4, "Plain purple blocks ignore enemy Defence")
	assert_eq(battle.last_xp, 12)
	assert_eq(battle.last_new_levels, {&"attack": 2})
	battle.clear_at(prepare_clear(battle, CHAR.RIKU, 4, Shape.HEART))
	assert_eq(battle.earned_xp, 24)
	assert_eq(battle.party.member_hp(CHAR.RIKU), 0)
	assert_eq(battle.party.special_charge(CHAR.RIKU), 0)
	assert_false(battle.party.is_active(CHAR.RIKU))
	assert_null(battle.party.skills_for(CHAR.RIKU))

	var party := StoryParty.new()
	party.restore(battle.party.snapshot())
	party.take_damage(CHAR.YUI, 10)
	party.transform_kuro()
	assert_eq(party.member_hp(CHAR.RIKU), 20)
	var riku := party.skills_for(CHAR.RIKU)
	assert_eq(riku.level(&"attack"), 2)
	assert_eq(riku.experience(&"attack"), 2)
	assert_eq(riku.experience(&"hp"), 2)


func test_bombs_train_kuro_only_for_his_destroyed_suits() -> void:
	var battle := StoryBattleRound.new(60, null, 42)
	var tile := prepare_clear(battle, CHAR.RIKU, 3, Shape.DIAMOND)
	battle.cells[-2] = CHAR.RIKU
	battle.party.add_item(&"purple_bomb")
	battle.use_bomb(&"purple_bomb", tile)
	assert_eq(battle.last_xp_by_skill, {&"speed": 2})
	battle.cells[-1] = ClassicRound.BLACK_BOMB
	battle.cells[-2] = StoryBattleRound.shaped_block(CHAR.RIKU, Shape.CLUB)
	battle.cells[-1 - battle.settings.grid_x] = StoryBattleRound.shaped_block(CHAR.YUI, Shape.SPADE)
	battle.clear_at(tile)
	assert_eq(battle.last_xp_by_skill, {&"defence": 1, &"attack": 1})
	assert_eq(battle.earned_xp_by_member, {
		CHAR.RIKU: {&"speed": 2, &"defence": 1},
		CHAR.YUI: {&"attack": 1},
	})
	var kuro := battle.party.skills_for_clear(CHAR.RIKU)
	assert_eq(kuro.experience(&"speed"), 2)
	assert_eq(kuro.experience(&"defence"), 1)
	assert_eq(kuro.experience(&"attack"), 0)
