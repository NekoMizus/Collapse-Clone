extends GutTest

const CHAR := StoryParty.Character


func prepare_clear(battle: StoryBattleRound, kind: int, count: int) -> Vector2i:
	battle.cells.fill(0)
	for i in count:
		battle.cells[battle.cells.size() - 1 - i] = kind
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


func test_face_clear_awards_its_owner_only_and_uses_the_matching_enemy_skill() -> void:
	var settings := ClassicSettings.new()
	settings.enemy_stats = {&"attack": 4, &"speed": 9, &"defence": 2, &"hp": 1}
	var party := StoryParty.new()
	party.unlock(CHAR.RIKU)
	var battle := StoryBattleRound.new(20, settings, 123, party)
	var tile := prepare_clear(battle, CHAR.RIKU, 3)
	assert_eq(battle.clear_at(tile), 1300, "Score includes the sweep")
	assert_eq(battle.last_xp, 12, "XP is 3 blocks × enemy Attack level 4")
	assert_true(battle.last_level_up)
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
	var battle := StoryBattleRound.new(50, preload("res://game/story/ember_encounter.tres"), 3, party)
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
	var battle := StoryBattleRound.new(50, preload("res://game/story/ember_encounter.tres"), 3, party)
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
