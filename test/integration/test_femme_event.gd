extends GutTest

const Story := preload("res://game/story/story.tscn")
const C := StoryParty.Character
var story
var profile


func _load_story() -> void:
	story = Story.instantiate()
	story.profile = profile
	story.slot_number = 1
	add_child_autofree(story)


func before_each() -> void:
	profile = preload("res://game/autoload/player_profile.gd").new()
	profile.save_path = "user://gut-femme.save"
	add_child_autofree(profile)
	profile.data.clear()
	_load_story()
	story.rescue_seen = true
	story._enter_guild({"room": "Upstairs Hall", "cell": Vector2i(13, 4), "cat": Vector2i(13, 3)})


func after_each() -> void:
	DirAccess.remove_absolute(profile.save_path)


func _dialogue() -> void:
	for i in 12:
		if story.mode != story.Mode.MESSAGE:
			return
		story.dialogue.finish_line()
		story._advance()
	fail_test("Dialogue never finished")


func _start() -> void:
	_dialogue()
	assert_eq(story.mode, story.Mode.ENCOUNTER)
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_true(story.battle.party.is_active(C.STOICA))


func _win() -> void:
	story.battle.round_data._hit_enemy(999)
	story.battle._play_again()
	_dialogue()
	assert_null(story.femme_event)
	assert_true(story.guild.exploring)
	assert_true(story.guild.player.visible)
	assert_false(story.forest_music.stream_paused)


func test_stairs_with_guest_then_reload_preserves_first_invitation() -> void:
	story.party.day = 5
	story.guild.walk(Vector2i.DOWN)
	assert_eq(story.guild.room, story.guild.HALL)
	assert_eq(story.mode, story.Mode.MESSAGE)
	assert_false(story.guild.exploring)
	assert_eq(story.get_node("Dialogue/Speaker").text, "FEMME FUTILE")
	assert_null(story.party.skills_for(C.STOICA))
	_load_story()
	assert_eq(story.femme_state, story.FemmeState.INTRO)
	_start()
	assert_true(story.battle.get_node("BattleMusic").stream.loop)
	assert_string_contains(story.battle.get_node("BattleMusic").stream.resource_path, "urban_boss_battle")
	assert_eq(story.battle.enemy_title, "Femme Futile")
	assert_same(story.battle.enemy_frames, preload("res://assets/battlers/succubus_nurse.tres"))
	assert_null(story.party.skills_for(C.STOICA))
	_win()
	assert_null(story.party.skills_for(C.STOICA))
	_load_story()
	assert_eq(story.femme_state, story.FemmeState.DEFEATED)
	story.party.day = 6
	story.guild.return_to_hall()
	assert_null(story.femme_event)
	assert_eq(story.mode, story.Mode.WALK)


func test_town_return_preserves_report_and_resting_member_xp() -> void:
	story.party.day = 7
	story.party.invite(C.STOICA)
	story.job = story.Job.BEAR
	story.assignment = story.Assignment.REPORT
	story.party.add_item(&"gelatin")
	story._enter_town()
	_load_story()
	assert_same(story.field, story.town)
	assert_null(story.femme_event)
	story._return_to_hall()
	assert_false(story.party.is_active(C.STOICA))
	_start()
	var team: StoryParty = story.battle.party
	team.skills_for(C.STOICA).earn(&"hp", 10)
	team.take_damage(C.YUI, 5)
	team.use_item(&"gelatin", C.YUI)
	_win()
	assert_eq(story.assignment, story.Assignment.REPORT)
	assert_eq(story.job, story.Job.BEAR)
	assert_false(story.party.is_active(C.STOICA))
	assert_eq(story.party.member_max_hp(C.STOICA), 20)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	story._meet_master()
	assert_eq(story.party.coins, story.BEAR_REWARD)


func test_interrupted_challenge_and_defeat_allow_retry_with_active_stoica() -> void:
	story.party.day = 6
	story.party.invite(C.STOICA)
	story.guild.walk(Vector2i.DOWN)
	_start()
	_load_story()
	assert_eq(story.femme_state, story.FemmeState.CHALLENGED)
	assert_true(story.femme_event.older.visible)
	_start()
	story.battle.round_data.state = ClassicRound.State.LOST
	story.battle._play_again()
	_dialogue()
	assert_eq(story.femme_state, story.FemmeState.CHALLENGED)
	assert_true(story.party.is_active(C.STOICA))
	assert_true(story.guild.followers[0].visible)
	story.guild.return_to_hall()
	_start()
	_win()
	assert_true(story.party.is_active(C.STOICA))
	assert_eq(story.guild.followers.size(), 1)


func test_only_triggers_from_day_five_through_seven() -> void:
	for day in [4, 8]:
		story.party.day = day
		story.guild.return_to_hall()
		assert_null(story.femme_event)
		assert_eq(story.mode, story.Mode.WALK)
		assert_eq(story.femme_state, story.FemmeState.UNSEEN)


func test_clock_controls_and_guide_follow_the_round() -> void:
	story.party.day = 5
	story.guild.return_to_hall()
	_start()
	var battle = story.battle
	assert_true(battle.get_node("%Escape").disabled)
	for i in 5:
		battle._raise_row()
	assert_true(battle.get_node("TimeCast").visible)
	assert_true(battle.get_node("%Raise").disabled)
	battle._raise_row()
	assert_eq(battle.clock.bumps, 5)
	battle._process(0.75)
	assert_false(battle.get_node("TimeCast").visible)
	assert_false(battle.get_node("%Raise").disabled)
	for i in 2:
		battle._raise_row()
	var at := Vector2i(0, 15)
	for x in 3:
		battle.clock.cells[15 * 12 + x] = C.YUI
	battle._on_clear(battle.clock.clear_at(at), at)
	assert_true(battle.get_node("Stats").portraits[C.STOICA].disabled)
	assert_string_contains(battle.get_node("Mode").text, "PANIC")
	assert_string_contains(battle.get_node("TimeCast/Spell").text, "Time stop")
	battle._set_guide_open(true)
	battle._process(4.0)
	assert_eq(battle.clock.stopped, 3.0)
	battle._set_guide_open(false)
	battle._process(3.1)
	assert_eq(battle.clock.bumps, 11)
	assert_false(battle.get_node("TimeCast").visible)
	assert_false(battle.get_node("%TrayButton").disabled)
	assert_false(battle.get_node("Stats").portraits[C.STOICA].disabled)
	_win()
