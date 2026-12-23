extends GutTest

const Practice := preload("res://game/practice/practice_mode.tscn")
const Catalog := preload("res://game/story/battle/enemy_catalog.gd")
const Character := StoryParty.Character
const State := ClassicRound.State
const Difficulty := StoryDifficulty.Mode
const Opening := StoryBattleRound.Opening

var mode


func before_each() -> void:
	mode = Practice.instantiate()
	add_child_autofree(mode)
	await get_tree().process_frame


func test_every_opponent_starts_with_the_previewed_stats_and_art() -> void:
	assert_eq(mode.cards.size(), 18)
	assert_eq(mode.regions.keys(), ["All", "Forest", "Mountain", "Cave", "Beach", "Special"])
	for title in Catalog.FOES:
		mode._select(title)
		var preview: Panel = mode.get_node("Page/Picker/Preview")
		var stats: String = preview.get_node("Stats").text
		mode._start()
		var fight = mode.battle
		var data: StoryBattleRound = fight.round_data
		assert_eq(fight.enemy_title, title)
		assert_same(fight.enemy_frames, preview.get_node("Portrait").sprite_frames)
		assert_true(fight.get_node("Enemy").is_playing())
		assert_string_contains(stats, "%d HP" % data.max_health)
		assert_string_contains(stats, "DEF %d" % data.enemy_level(&"defence"))
		assert_eq(preview.get_node("Ability").text, Catalog.HINTS[data.settings.ability])
		if title != Catalog.FEMME:
			assert_same(fight.encounter, Catalog.FOES[title].rules)
			assert_ne(data.settings, fight.encounter)
			assert_eq(data.settings.battle_mode, fight.encounter.battle_mode)
			assert_eq(data.settings.ability, fight.encounter.ability)
		assert_false(fight.get_node("%Escape").disabled)
		fight.get_node("%Escape").pressed.emit()
		assert_null(mode.battle)
		assert_eq(mode.setup.opponent, title)
		await get_tree().process_frame


func test_seeded_restart_rebuilds_the_party_board_and_random_stream() -> void:
	mode.panel.seed_input.text = "0"
	mode.setup.opening = Opening.AMBUSH
	mode.setup.difficulty = Difficulty.HARD
	mode.setup.companions.append(Character.PATRICIA)
	mode.setup.full_specials = true
	mode.panel._preset(5)
	mode.panel._step(Character.YUI, &"attack", 1)
	mode._start()
	var data: StoryBattleRound = mode.battle.round_data
	assert_eq(data.max_health, 144)
	assert_eq(data.hp_lost, 2)
	assert_eq(data.party.member_hp(Character.YUI), 49)
	assert_true(data.party.special_ready(Character.PATRICIA))
	assert_eq(data.party.skills_for(Character.YUI).level(&"attack"), 6)
	assert_eq(data.party.skills_for(Character.PATRICIA).level(&"attack"), 5)
	var original := data.cells.duplicate()
	data.bump()
	data.party.inflict_poison(Character.YUI)
	data.party.spend_special(Character.PATRICIA)
	data.party.skills_for(Character.YUI).earn(&"speed", 120)
	assert_gt(data.party.use_item(&"mint_salve", Character.YUI), 0)
	mode.battle.get_node("%Restart").pressed.emit()
	var replay: StoryBattleRound = mode.battle.round_data
	assert_ne(replay.party, data.party)
	assert_eq(replay.cells, original)
	assert_true(replay.party.poison_timers.is_empty())
	assert_eq(replay.party.item_count(&"mint_salve"), 3)
	assert_true(replay.party.special_ready(Character.PATRICIA))
	assert_eq(replay.party.skills_for(Character.YUI).level(&"speed"), 5)
	replay.bump()
	assert_eq(replay.cells, data.cells)
	assert_eq(replay.incoming, data.incoming)
	assert_eq(replay.last_target, data.last_target)
	assert_eq(replay.last_hit_received, data.last_hit_received)


func test_boss_guard_and_result_totals_include_first_strike_and_exclude_theft() -> void:
	mode.setup.opening = Opening.PLAYER_FIRST
	mode.setup.difficulty = Difficulty.EASY
	mode._select("Giant Crab")
	mode._start()
	var fight = mode.battle
	var data: StoryBattleRound = fight.round_data
	assert_eq(data.boss_health, 41)
	assert_eq(data.health, StoryBattleRound.CRAB_HP)
	assert_ne(data.party.steal_consumable(RandomNumberGenerator.new()), &"")
	assert_true(data.party.spend_bomb(&"red_bomb"))
	data._hit_enemy(999)
	assert_eq(data.health, 41)
	data._hit_enemy(999)
	fight._sync_controls()
	assert_eq(data.damage_dealt, 60)
	assert_eq(fight.items_used, 1)
	assert_string_contains(fight.get_node("%ModalBody").text, "Damage dealt   60")
	assert_eq(fight.get_node("%ModalTitle").text, "Victory!")
	var roll: int = fight.random_seed
	fight.get_node("%PlayAgain").pressed.emit()
	assert_eq(mode.battle.random_seed, roll)
	assert_eq(mode.battle.items_used, 0)
	assert_eq(mode.battle.round_data.health, StoryBattleRound.CRAB_HP)
	assert_eq(mode.battle.round_data.damage_dealt, 1)


func test_femme_requires_stoica_and_allows_exit_even_when_time_is_locked() -> void:
	mode._filter("Special")
	mode._random_enemy()
	mode._show_setup()
	assert_true(mode.panel.member_buttons[Character.STOICA].disabled)
	mode._start()
	var fight = mode.battle
	assert_true(fight.party.is_active(Character.STOICA))
	assert_not_null(fight.clock)
	assert_string_contains(fight.get_node("BattleMusic").stream.resource_path, "urban_boss_battle")
	for i in 5:
		fight._raise_row()
	assert_true(fight.clock.locked)
	assert_true(fight.clock.rise_on_clear)
	assert_false(fight.get_node("%Escape").disabled)
	fight._leave_game()
	mode._filter("Mountain")
	assert_eq(mode.candidates.size(), 3)
	assert_false(mode.setup.included(Character.STOICA))
	mode._start()
	assert_false(mode.battle.party.is_active(Character.STOICA))


func test_adaptive_changes_after_a_result_but_preserves_rematch_difficulty() -> void:
	mode.setup.difficulty = Difficulty.ADAPTIVE
	mode.setup.stocked = false
	mode.setup.rescue = false
	mode._start()
	var data: StoryBattleRound = mode.battle.round_data
	assert_true(data.party.held_items().is_empty())
	data._hit_enemy(data.health)
	mode.battle._sync_controls()
	mode.battle._play_again()
	assert_eq(mode.setup.rating, 0)
	assert_eq(mode.battle.round_data.max_health, data.max_health)
	data = mode.battle.round_data
	data._apply_damage(Character.YUI, 999)
	assert_eq(data.state, State.LOST)
	mode.battle._sync_controls()
	assert_eq(mode.battle.get_node("%ModalTitle").text, "Defeat")
	mode.battle.setup_requested.emit()
	assert_eq(mode.setup.rating, -2)
	assert_true(mode.panel.visible)
	mode._start()
	mode.battle._leave_game()
	assert_eq(mode.setup.rating, -2)


func test_strategy_timer_excludes_pause_and_fleeing_ends_the_round() -> void:
	mode._select("Wood Rabbit")
	mode._start()
	var fight = mode.battle
	mode._process(2.0)
	fight._toggle_pause()
	mode._process(5.0)
	assert_eq(fight.duration, 2.0)
	fight._toggle_pause()
	fight.round_data.state = State.FLED
	fight._sync_controls()
	assert_eq(fight.get_node("%ModalTitle").text, "Enemy fled")
	fight.choose_requested.emit()
	assert_true(mode.picker.visible)
