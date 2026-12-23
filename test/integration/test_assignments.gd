extends GutTest

const Story := preload("res://game/story/story.tscn")
const Missions := preload("res://game/story/missions/missions.gd")
const Town := preload("res://game/story/overworld/southgate/town.gd")
var story
var profile


func load_story() -> void:
	story = Story.instantiate()
	story.difficulty = StoryDifficulty.Mode.EASY
	story.profile = profile
	story.slot_number = 1
	add_child_autofree(story)


func before_each() -> void:
	profile = preload("res://game/autoload/player_profile.gd").new()
	profile.save_path = "user://gut-assignments.save"
	add_child_autofree(profile)
	profile.data.clear()
	load_story()
	story.rescue_seen = true
	story.party.unlock(StoryParty.Character.STOICA)
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(10, 8), "cat": Vector2i(10, 9), "facing": Vector2i.UP})


func after_each() -> void:
	DirAccess.remove_absolute(profile.save_path)


func take_job(job := Missions.Job.SLIMES) -> void:
	# These travel and battle tests need a specific destination on the board.
	if job not in story.daily_jobs:
		story.daily_jobs = Missions.draw([], job)
	story.guild.interact()
	var board = story.get_node("MissionBoard")
	assert_true(board.visible)
	var card = board.cards.get_child(story.daily_jobs.find(job))
	assert_eq(card.get_node("Location").text, Missions.JOBS[job].location)
	card.accept.pressed.emit()
	assert_false(board.visible)
	story.dialogue.finish_line()
	story._advance()
	assert_eq(story.assignment, story.Assignment.ACTIVE)
	assert_eq(story.job, job)


func test_southgate_round_trip_without_job() -> void:
	var music := story.get_node("ForestMusic") as AudioStreamPlayer
	var village := preload("res://assets/audio/music/peaceful_village.ogg")
	assert_same(music.stream, village)
	var playback := music.get_stream_playback()
	story.guild.place_party(Vector2i(7, 9), Vector2i(8, 9))
	story.guild.walk(Vector2i.DOWN)
	var town = story.town
	assert_same(story.field, town)
	assert_same(music.stream, village)
	assert_true(village.loop)
	assert_same(music.get_stream_playback(), playback)
	assert_true(music.playing)
	assert_eq(town.cell, Town.GUILD + Vector2i.DOWN)
	for at in Town.LANDMARKS:
		assert_false(town.can_enter(at))
		assert_true(town.can_enter(at + Vector2i.DOWN))
	var exit := Vector2i(Town.GATE, Town.SIZE.y - 1)
	town.place_party(exit, exit + Vector2i.UP)
	town.walk(Vector2i.DOWN)
	var wood = story.forest
	assert_same(story.field, wood)
	assert_same(music.stream, preload("res://assets/audio/music/spirit_forest.ogg"))
	assert_true(wood.can_enter(Vector2i(31, 1)))
	assert_eq(wood.target_count(), 6)
	for slime in wood.enemies.duplicate():
		assert_ne(slime.name, &"RedSlime")
		assert_true(wood.can_enter(slime.home))
		wood.remove_enemy(slime)
		assert_false(wood.reveal_boss())
	wood.place_party(Vector2i(31, 0), Vector2i(31, 1))
	wood.walk(Vector2i.UP)
	assert_same(story.field, town)
	assert_eq(town.cell, Town.FROM_WOOD)
	assert_eq(town.facing, Vector2i.UP)
	assert_same(music.stream, village)
	playback = music.get_stream_playback()
	town.place_party(Town.GUILD + Vector2i.DOWN, Town.GUILD + Vector2i.ONE)
	town.walk(Vector2i.UP)
	assert_same(story.field, story.guild)
	assert_same(music.stream, village)
	assert_same(music.get_stream_playback(), playback)
	assert_true(story.guild.exploring)


func test_both_gate_lanes_and_side_roads_with_a_full_party() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	story._enter_town()
	var town: Town = story.town
	for lane in 2:
		var north := Vector2i(Town.GATE + lane, 3)
		town.place_party(north, north + Vector2i.DOWN)
		assert_false(town.walk(Vector2i.UP))
		town.interact()
		story.dialogue.finish_line()
		assert_string_contains(story.dialogue.line_label.text, "north gate’s locked")
		story._advance()
		for direction in [Vector2i.LEFT, Vector2i.RIGHT]:
			var edge := Vector2i(0 if direction == Vector2i.LEFT else Town.SIZE.x - 1, Town.SIDE_ROAD + lane)
			town.place_party(edge, edge - direction)
			assert_false(town.walk(direction))
			assert_same(story.field, town)
			assert_eq(town.cell, edge)
			assert_eq(story.mode, story.Mode.MESSAGE)
			story.dialogue.finish_line()
			assert_string_contains(story.dialogue.line_label.text, "West road" if edge.x == 0 else "East road")
			story._advance()
		var south := Vector2i(Town.GATE + lane, Town.SIZE.y - 1)
		town.place_party(south, south + Vector2i.UP)
		town.walk(Vector2i.DOWN)
		assert_same(story.field, story.forest)
		assert_eq(story.forest.cell, Vector2i(31, 3))
		story.forest.place_party(Vector2i(31, 0), Vector2i(31, 1))
		story.forest.walk(Vector2i.UP)
		assert_same(story.field, town)
		assert_eq(town.cell, Town.FROM_WOOD)
		assert_eq(town.followers.size(), 2)
		var occupied := {}
		for at in [town.cell, town.cat_cell] + town.follower_cells():
			assert_true(town.can_enter(at))
			assert_false(occupied.has(at))
			occupied[at] = true


func test_high_hollow_connects_the_mission_glades_and_only_climbs_at_stairs() -> void:
	story._enter_town()
	story._enter_wood()
	var wood = story.forest
	var glades := [Vector2i(31, 16), Vector2i(75, 36), Vector2i(28, 77),
			Vector2i(62, 21), Vector2i(16, 48), Vector2i(80, 85)]
	for enemy: OverworldMonster in wood.enemies.duplicate():
		if enemy.assignment_target:
			assert_has(glades, enemy.home)
			glades.erase(enemy.home)
		# Test the terrain without moving actors occupying the destinations.
		wood.remove_enemy(enemy)
	assert_true(glades.is_empty())
	assert_eq(wood.boss_spawn, Vector2i(42, 101))
	var paths: AStarGrid2D = wood.paths
	for marker in wood.map.find_children("*", "Marker2D", false):
		var at: Vector2i = wood.ground.local_to_map(marker.position)
		assert_false(paths.get_id_path(wood.cell, at).is_empty(), marker.name)
	var hut := Vector2i(46, 43)
	for stair in [Vector2i(57, 68), Vector2i(43, 50)]:
		paths.set_point_solid(stair)
		assert_false(paths.get_id_path(wood.cell, hut).is_empty())
		paths.set_point_solid(stair + Vector2i.RIGHT)
		assert_true(paths.get_id_path(wood.cell, hut).is_empty())
		paths.set_point_solid(stair, false)
		paths.set_point_solid(stair + Vector2i.RIGHT, false)


func test_alderfall_has_five_openings_and_both_west_trails_stop_at_the_edge() -> void:
	story._enter_town()
	story._enter_wood()
	var wood = story.forest
	var openings := []
	for x in 100:
		for y in [0, 119]:
			if wood.can_enter(Vector2i(x, y)):
				openings.append(Vector2i(x, y))
	for y in 120:
		for x in [0, 99]:
			if wood.can_enter(Vector2i(x, y)):
				openings.append(Vector2i(x, y))
	assert_eq(openings.size(), 15)
	for offset in range(-1, 2):
		assert_has(openings, Vector2i(31 + offset, 0))
		assert_has(openings, Vector2i(31 + offset, 119))
		assert_has(openings, Vector2i(99, 35 + offset))
		for y in [21, 96]:
			assert_has(openings, Vector2i(0, y + offset))
	for y in [21, 96]:
		wood.place_party(Vector2i(0, y), Vector2i(1, y))
		wood.walk(Vector2i.LEFT)
		assert_same(story.field, wood)
		assert_eq(story.mode, story.Mode.MESSAGE)
		assert_string_contains(story.dialogue.line_label.text, "west")
		story.dialogue.finish_line()
		story._advance()


func test_walk_from_alderfall_over_the_south_bridge_to_the_guild() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	story._enter_town()
	story._enter_wood()
	story.forest.place_party(Vector2i(31, 0), Vector2i(31, 1))
	story.forest.walk(Vector2i.UP)
	var town: Town = story.town
	# Pass the stalls and cross the lake, then go around the east of the fountain.
	for stop: Vector2i in [Vector2i(36, 27), Vector2i(38, 27), Vector2i(38, 23),
			Vector2i(36, 23), Town.GUILD + Vector2i.DOWN]:
		var delta := stop - town.cell
		for step in absi(delta.x) + absi(delta.y):
			assert_true(town.walk(delta.sign()))
			town._physics_process(town.STEP_TIME)
		assert_eq(town.cell, stop)
	town.walk(Vector2i.UP)
	assert_same(story.field, story.guild)
	assert_eq(story.guild.room, story.guild.HALL)


func test_every_southgate_interior_has_a_return_door() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	story._enter_town()
	var town: Town = story.town
	assert_eq(Town.HOUSES.size(), story.guild.TOWN_ROOMS.size())
	for room: String in story.guild.TOWN_ROOMS:
		assert_has(Town.HOUSES.values(), room)
		var door: Vector2i = Town.HOUSES.find_key(room)
		var step := door + Vector2i.DOWN
		town.place_party(step, step + Vector2i.RIGHT)
		town.walk(Vector2i.UP)
		assert_same(story.field, story.guild)
		assert_eq(story.guild.room, room)
		story.guild.walk(Vector2i.DOWN)
		assert_same(story.field, town)
		assert_eq(town.cell, step, room)
		assert_eq(town.cat_cell, step + Vector2i.RIGHT, room)
		assert_eq(town.followers.size(), 2)
		for at in town.follower_cells():
			assert_true(town.can_enter(at), room)


func test_mission_details_match_the_four_fields() -> void:
	story._enter_town()
	story._enter_wood()
	story._enter_beach()
	story._return_from_beach()
	story._enter_mountain()
	story._enter_den()
	var areas := {
		Missions.Job.SLIMES: story.forest, Missions.Job.WOLVES: story.mountain,
		Missions.Job.BEAR: story.den, Missions.Job.BEACH: story.beach,
	}
	for id in areas:
		var area = areas[id]
		var mission: Dictionary = Missions.JOBS[id]
		assert_same(mission.icon, area.boss.sprite_frames)
		assert_eq(mission.boss, area.boss.title)
		var styles := ClassicSettings.BattleMode.keys()
		assert_eq(mission.style, styles[area.boss.encounter.battle_mode].capitalize())
		var total := 0
		for enemy in mission.enemies:
			var count := 0
			for monster in area.enemies:
				if monster.title != enemy.name:
					continue
				count += 1
				assert_same(enemy.icon, monster.sprite_frames)
				assert_eq(monster.assignment_target, not enemy.get("optional", false))
				if monster.assignment_target:
					assert_eq(enemy.get("style", mission.style), styles[monster.encounter.battle_mode].capitalize())
			assert_eq(count, enemy.count)
			total += count
		assert_eq(total, area.enemies.size())


func test_bestiary_encounters_pair_each_map_sprite_with_its_own_battler() -> void:
	cross_pass()
	story._return_from_mountain()
	story._enter_beach()
	var seen := {}
	for area in [story.forest, story.mountain, story.beach]:
		for monster: OverworldMonster in area.enemies + [area.boss]:
			var sheet := monster.sprite_frames.resource_path.get_file()
			assert_eq(monster.battler.resource_path, "res://assets/battlers/" + sheet, monster.title)
			assert_eq(monster.offset, Vector2(0, -8), monster.title)
			assert_true(monster.is_playing(), monster.title)
			seen[sheet] = true
	assert_eq(seen.size(), 13)
	assert_eq(story.beach.map.get_node("Seagull").animation, &"idle_left")
	assert_eq(story.get_node("Woodcut/Fir").texture.get_size(), Vector2(16, 16))


func test_new_morning_changes_one_location_and_keeps_the_active_mission() -> void:
	var today: Array = story.daily_jobs.duplicate()
	assert_eq(today.size(), 3)
	assert_ne(today[0], today[1])
	assert_ne(today[1], today[2])
	assert_ne(today[2], today[0])
	take_job(today[1])
	await sleep_until_morning()
	var tomorrow: Array = story.daily_jobs.duplicate()
	assert_eq(tomorrow.size(), 3)
	assert_has(tomorrow, today[1])
	for id in Missions.JOBS:
		assert_true(id in today or id in tomorrow)
	load_story()
	assert_eq(story.daily_jobs, tomorrow)
	story.guild._arrive(story.guild.HALL, Vector2i(10, 8), Vector2i(10, 9), Vector2i.UP)
	story.guild.interact()
	var board = story.get_node("MissionBoard")
	assert_eq(board.get_node("Paper/Day").text, "Day 2")
	for card in board.cards.get_children():
		assert_false(card.accept.visible)
	var current = board.cards.get_child(tomorrow.find(today[1]))
	assert_eq(current.get_node("Status").text, "In progress")
	assert_true(current.get_node("Status").visible)
	board.accepted.emit(today[0])
	assert_eq(story.job, today[1])
	assert_true(board.visible)


func test_old_wolf_job_is_posted_even_without_a_saved_board() -> void:
	var saved: Dictionary = profile.story_slot(1)
	saved.erase("job")
	saved.erase("daily_jobs")
	saved.wolf_job = true
	saved.assignment = story.Assignment.ACTIVE
	load_story()
	assert_eq(story.job, Missions.Job.WOLVES)
	assert_has(story.daily_jobs, Missions.Job.WOLVES)
	assert_eq(story.daily_jobs.size(), 3)


func test_partial_clear_and_boss_survive_travel_and_reload() -> void:
	take_job()
	story._enter_town()
	story._enter_wood()
	for i in 5:
		story.forest.remove_enemy(story.forest.enemies[0])
		assert_false(story.forest.reveal_boss())
	story._enter_town()
	load_story()
	assert_same(story.field, story.town)
	assert_same(story.forest_music.stream, preload("res://assets/audio/music/peaceful_village.ogg"))
	story._enter_wood()
	var wood = story.forest
	assert_eq(wood.target_count(), 1)
	wood.remove_enemy(wood.enemies[0])
	assert_true(wood.reveal_boss())
	assert_false(wood.reveal_boss())
	story._save_checkpoint()
	load_story()
	assert_same(story.field, story.forest)
	assert_eq(story.forest.target_count(), 1)
	assert_has(story.forest.enemies, story.forest.boss)
	assert_true(story.forest.boss.visible)
	assert_true(story.forest.paths.is_point_solid(story.forest.boss.cell))


func test_hidden_gelatin_spots_replenish_independently_across_travel_and_saves() -> void:
	story.party.replenish.guild_stool = 1
	story.party.replenish.forest_boulder = 2
	story.guild._inspect(story.guild.HIDDEN_STOOL)
	story._enter_town()
	story._enter_wood()
	story.forest._inspect(story.forest.FIRST_BOULDER.position)
	assert_eq(story.party.item_count(&"gelatin"), 2)
	story._enter_town()
	story._return_to_hall()
	load_story()
	story.party.replenish.guild_stool = 1
	story.party.replenish.forest_boulder = 2
	story.guild._inspect(story.guild.HIDDEN_STOOL)
	assert_eq(story.party.item_count(&"gelatin"), 2)
	story.party.sleep()
	story.guild._inspect(story.guild.HIDDEN_STOOL)
	assert_eq(story.party.item_count(&"gelatin"), 3)
	story._enter_town()
	story._enter_wood()
	story.forest._inspect(story.forest.FIRST_BOULDER.position)
	assert_eq(story.party.item_count(&"gelatin"), 3)
	story.party.sleep()
	story.forest._inspect(story.forest.FIRST_BOULDER.position)
	story.forest._inspect(story.forest.FIRST_BOULDER.position + Vector2i.RIGHT)
	assert_eq(story.party.item_count(&"gelatin"), 4)


func test_old_hidden_item_flags_start_the_wait_on_the_saved_day() -> void:
	var saved: Dictionary = profile.story_slot(1)
	saved.party = {"day": 7, "crate_empty": true}
	saved.forest = {"gelatin_found": true}
	saved.outing = {"gelatin_found": true}
	saved.guild.erase("last_stool_day")
	saved.guild.stool_searched = true
	load_story()
	story.party.replenish.forest_boulder = 1
	story.party.replenish.guild_stool = 0
	story.party.replenish.guild_crate = 1
	assert_true(story.forest.gelatin_found)
	story.guild._inspect(story.guild.HIDDEN_STOOL)
	assert_true(story.party.crate_empty)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	story.party.sleep()
	assert_false(story.party.crate_empty)
	story.guild._inspect(story.guild.HIDDEN_STOOL)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	story._enter_town()
	story._enter_wood()
	story.forest._inspect(story.forest.FIRST_BOULDER.position)
	assert_eq(story.party.item_count(&"gelatin"), 1)


func play_boss_intro(boss: OverworldMonster, opening := StoryBattleRound.Opening.NEUTRAL) -> void:
	var hp: int = story.party.member_hp(StoryParty.Character.YUI)
	story._start_battle(boss, opening)
	assert_true(await wait_until(func(): return story.mode == story.Mode.MESSAGE, 3.0))
	assert_true(story.dialogue.visible)
	assert_true(story.get_node("BossShade").visible)
	assert_false(story.battle.can_process())
	assert_eq(story.battle.active_title, boss.title)
	assert_eq(story.battle.round_data.health, boss.health)
	assert_eq(story.party.member_hp(StoryParty.Character.YUI), hp)
	assert_gte(story.guild_lines.size(), 1)
	for i in story.guild_lines.size() + 1:
		story.dialogue.finish_line()
		story.get_node("Dialogue/Next").pressed.emit()
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_false(story.dialogue.visible)
	assert_false(story.get_node("BossShade").visible)
	assert_true(story.battle.can_process())
	if opening == StoryBattleRound.Opening.AMBUSH:
		assert_eq(story.party.member_hp(StoryParty.Character.YUI), hp - 1)


func test_boss_victory_and_one_payment() -> void:
	take_job()
	story._enter_town()
	story._enter_wood()
	var wood = story.forest
	for i in 5:
		wood.remove_enemy(wood.enemies[0])
	story._start_battle(wood.enemies[0])
	await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0)
	story.battle.finished.emit(true)
	assert_eq(wood.target_count(), 1)
	assert_has(wood.enemies, wood.boss)
	assert_eq(wood.enemies.size(), 5)
	story.dialogue.finish_line()
	story._advance()
	await play_boss_intro(wood.boss, StoryBattleRound.Opening.AMBUSH)
	assert_false(story.battle.ends_opening)
	story.battle.finished.emit(true)
	assert_eq(story.assignment, story.Assignment.REPORT)
	story._enter_town()
	story._return_to_hall()
	var count: int = story.party.item_count(&"gelatin")
	story._meet_master()
	assert_eq(story.party.item_count(&"gelatin"), count + 2)
	assert_eq(story.assignment, story.Assignment.COMPLETE)
	story._meet_master()
	assert_eq(story.party.item_count(&"gelatin"), count + 2)

func test_declining_job_and_revisiting_after_a_free_clear() -> void:
	story.guild.interact()
	story.get_node("MissionBoard/Paper/Close").pressed.emit()
	assert_eq(story.assignment, story.Assignment.AVAILABLE)
	story._enter_town()
	story._enter_wood()
	for enemy in story.forest.enemies.duplicate():
		story.forest.remove_enemy(enemy)
	story._enter_town()
	story._return_to_hall()
	story.guild.place_party(Vector2i(10, 8), Vector2i(10, 9))
	take_job()
	story._enter_town()
	story._enter_wood()
	assert_eq(story.forest.target_count(), 6)
	assert_false(story.forest.reveal_boss())


func test_guild_entry_restores_every_ally_and_saves_their_updated_stats() -> void:
	var yui := StoryParty.Character.YUI
	var stoica := StoryParty.Character.STOICA
	assert_true(story.party.special_ready(yui))
	story._enter_town()
	story.party.skills_for(yui).earn(&"hp", 13)
	story.party.spend_special(yui)
	story.party.take_damage(yui, 4)
	story.party.take_damage(stoica, 10)
	story.party.add_item(&"gelatin")
	story._save_checkpoint()
	load_story()
	assert_same(story.field, story.town)
	assert_eq(story.party.member_hp(yui), 16)
	assert_eq(story.party.special_charge(yui), 12)
	assert_eq(story.party.member_hp(stoica), 0)

	story.town.walk(Vector2i.UP)
	assert_same(story.field, story.guild)
	assert_eq(story.party.member_hp(yui), 20)
	assert_eq(story.party.member_hp(stoica), 10)
	assert_true(story.party.special_ready(yui))
	assert_true(story.party.special_ready(stoica))
	assert_eq(story.get_node("PartyStrip").cards[yui].get_node("Health").text, "20/20")
	assert_false(story.get_node("PartyStrip").cards.has(stoica))
	assert_eq(story.party.skills_for(yui).experience(&"hp"), 3)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(profile.story_slot(1).party, story.party.snapshot())

	story._enter_town()
	story.party.take_damage(yui, 1)
	story.party.spend_special(stoica)
	story.town.walk(Vector2i.UP)
	assert_eq(story.party.member_hp(yui), 20)
	assert_true(story.party.special_ready(stoica))


func test_full_party_traces_turns_and_keeps_formation_across_maps_and_saves() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	story.party.unlock(StoryParty.Character.RIKU)
	assert_eq(story.guild.followers.size(), 2)
	story._enter_town()
	var town = story.town
	assert_eq(town.followers.size(), 2)
	var stoica = town.followers[0]
	var patricia = town.followers[1]
	assert_same(stoica.sprite_frames, preload("res://assets/overworld/party/stoica.tres"))
	assert_same(patricia.sprite_frames, preload("res://assets/overworld/party/patricia.tres"))
	var start := Vector2i(38, 29)
	town.place_party(start, start + Vector2i.LEFT)
	assert_eq(town.follower_cells(), [start + 2 * Vector2i.LEFT, start + 3 * Vector2i.LEFT])
	town.walk(Vector2i.DOWN)
	town._physics_process(town.STEP_TIME * 0.5)
	assert_eq(stoica.position, town._feet(start + 2 * Vector2i.LEFT) + Vector2(8, 0))
	assert_eq(patricia.animation, &"walk_right")
	town._physics_process(town.STEP_TIME * 0.5)
	town.walk(Vector2i.DOWN)
	town._physics_process(town.STEP_TIME)
	assert_eq(stoica.animation, &"idle_right")
	assert_eq(patricia.animation, &"idle_right")
	assert_eq(town.follower_cells(), [start, start + Vector2i.LEFT])
	story._save_checkpoint()
	load_story()
	assert_eq(story.town.follower_cells(), town.follower_cells())
	story.town.walk(Vector2i.DOWN)
	assert_eq(story.town.followers[0].animation, &"walk_down")
	assert_eq(story.town.followers[1].animation, &"walk_right")
	story.town._physics_process(town.STEP_TIME)
	story._enter_wood()
	var wood = story.forest
	assert_eq(wood.followers.size(), 2)
	wood.walk(Vector2i.DOWN)
	wood._physics_process(wood.STEP_TIME)
	assert_eq(wood.follower_cells(), [Vector2i(31, 2), Vector2i(31, 1)])
	story._save_checkpoint()
	load_story()
	assert_eq(story.forest.follower_cells(), wood.follower_cells())


func test_party_can_double_back_without_covering_yui_on_an_open_road() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	story._enter_town()
	var town = story.town
	town.place_party(Vector2i(38, 29), Vector2i(37, 29))
	town.walk(Vector2i.LEFT)
	town._physics_process(town.STEP_TIME)
	var seen := {}
	for at in [town.cell, town.cat_cell] + town.follower_cells():
		assert_false(seen.has(at))
		seen[at] = true
		assert_true(town.can_enter(at))


func test_held_down_continues_through_guild_exit_until_release() -> void:
	story.guild.place_party(Vector2i(7, 9), Vector2i(8, 9))
	var key := InputEventKey.new()
	key.keycode = KEY_DOWN
	key.pressed = true
	story._input(key)
	var town: Town = story.town
	assert_same(story.field, town)
	var entrance := town.cell
	town._physics_process(1.0 / 60.0)
	town._physics_process(town.STEP_TIME)
	assert_eq(town.cell, entrance + 2 * Vector2i.DOWN)
	key.pressed = false
	story._input(key)
	town._physics_process(town.STEP_TIME)
	town._physics_process(town.STEP_TIME)
	assert_false(town.moving)
	assert_eq(town.cell, entrance + 2 * Vector2i.DOWN)


func test_held_down_continues_from_bedroom_into_hallway() -> void:
	var guild = story.guild
	guild._arrive(guild.YUI, guild.BEDROOM_EXIT, guild.BEDROOM_EXIT + Vector2i.RIGHT, Vector2i.DOWN)
	guild.press(Vector2i.DOWN)
	assert_eq(guild.room, guild.HALLWAY)
	guild._physics_process(1.0 / 60.0)
	assert_eq(guild.cell, guild.DOORS[guild.YUI] + Vector2i.DOWN)


func test_held_walk_waits_until_bram_finishes_leaving_the_tile() -> void:
	story._enter_town()
	var town: Town = story.town
	var home := Town.BRAM_HOME
	town.place_party(home + Vector2i.DOWN, home + 2 * Vector2i.DOWN)
	town.press(Vector2i.UP)
	town._physics_process(2.0)
	assert_false(town.moving)
	assert_eq(town.cell, home + Vector2i.DOWN)
	town._physics_process(Town.BRAM_STEP)
	assert_true(town.moving)
	assert_eq(town.cell, home)


func test_held_walk_carries_fractional_steps_at_low_speed_levels() -> void:
	story._enter_town()
	var town = story.town
	town.place_party(Vector2i(13, 20), Vector2i(12, 20))
	for character in [StoryParty.Character.YUI, StoryParty.Character.STOICA]:
		story.party.skills_for(character).earn(&"speed", 10)
	var start: Vector2 = town.player.position
	town.press(Vector2i.RIGHT)
	for tick in 60:
		town._physics_process(1.0 / 60.0)
	assert_almost_eq(town.player.position.x - start.x, 16.0 * 1.05 / town.STEP_TIME, 0.001)
	assert_eq(town.followers[0].position, town.player.position - Vector2(32, 0))


func choose(button := "Take") -> void:
	story.dialogue.finish_line()
	assert_true(story.get_node("Dialogue/Choices").visible)
	story.get_node("Dialogue/Choices/" + button).pressed.emit()


func sleep_until_morning() -> void:
	var guild = story.guild
	guild._arrive(guild.YUI, Vector2i(3, 3), Vector2i(3, 4), Vector2i.LEFT)
	guild.interact()
	choose()
	assert_eq(story.mode, story.Mode.SLEEP)
	assert_true(await wait_until(func(): return story.mode == story.Mode.MESSAGE, 4.0))


func test_bench_uses_the_bomb_price_and_disables_listing_for_the_manga() -> void:
	var bomb := StoryParty.ITEM_DATABASE[&"black_bomb"]
	var original_price := bomb.sale_price
	bomb.sale_price = 1
	story.party.add_item(&"black_bomb")
	story.party.add_item(&"magical_girl_manga")
	story.guild.place_party(Vector2i(10, 4), Vector2i(10, 5))
	story.guild.interact()
	var bag = story.get_node("BagMenu")
	var list_button := bag.get_node("Card/Sale/List") as Button
	assert_eq(bag.get_node("%Effect").text, "1 coin each")
	assert_false(list_button.disabled)
	list_button.pressed.emit()
	assert_string_contains(bag.get_node("%Recovery").text, "Tonight +1")
	bag._select_slot(bag.items.find(&"magical_girl_manga"))
	assert_string_contains(bag.get_node("%Effect").text, "Not for sale")
	assert_true(list_button.disabled)
	assert_eq(story.party.sleep(), 1)
	bomb.sale_price = original_price


func test_market_overnight_sale_and_next_assignment() -> void:
	var price := StoryParty.ITEM_DATABASE[&"gelatin"].sale_price
	story.assignment = story.Assignment.REPORT
	story._enter_town()
	story._return_to_hall()
	var guild = story.guild
	assert_eq(guild.visitors.size(), 4)
	for at in guild.visitors:
		assert_false(guild.can_enter(at))
		assert_false(guild.resident.occupies(at))
	guild.place_party(Vector2i(12, 4), Vector2i(12, 5))
	guild.interact()
	assert_eq(story.get_node("Dialogue/Speaker").text, "TRADER")
	story._explore()
	story._meet_master()
	story._explore()
	guild.place_party(Vector2i(10, 4), Vector2i(10, 5))
	guild.interact()
	var bag = story.get_node("BagMenu")
	assert_true(bag.visible)
	assert_true(bag.at_bench)
	bag.get_node("Card/Sale/List").pressed.emit()
	bag.get_node("Card/Sale/List").pressed.emit()
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_true(guild.goods.visible)
	bag.get_node("Card/Sale/Reclaim").pressed.emit()
	assert_eq(story.party.item_count(&"gelatin"), 1)
	story._close_field_menu()
	load_story()
	assert_eq(story.guild.visitors.size(), 4)
	assert_true(story.guild.goods.visible)
	assert_eq(story.party.display_value(), price)
	assert_eq(story.party.coins, 0)
	story.guild._arrive(guild.YUI, Vector2i(3, 3), Vector2i(3, 4), Vector2i.LEFT)
	story.guild.interact()
	choose("Leave")
	assert_eq(story.party.day, 1)
	assert_eq(story.assignment, story.Assignment.COMPLETE)
	await sleep_until_morning()
	assert_string_contains(story.dialogue.line_label.text, StoryParty.coin_text(price))
	load_story()
	assert_eq(story.party.day, 2)
	assert_eq(story.party.coins, price)
	assert_true(story.party.display.is_empty())
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.assignment, story.Assignment.AVAILABLE)
	story.guild._arrive(guild.HALL, Vector2i(10, 8), Vector2i(10, 9), Vector2i.UP)
	assert_false(story.guild.goods.visible)
	assert_true(story.guild.visitors.is_empty())
	take_job()
	story._enter_town()
	story._enter_wood()
	assert_true(story.forest.on_assignment)
	assert_eq(story.forest.target_count(), 6)


func test_companions_wait_in_rooms_until_invited_back() -> void:
	var stoica := StoryParty.Character.STOICA
	var patricia := StoryParty.Character.PATRICIA
	story.party.unlock(patricia)
	story.party.skills_for(stoica).earn(&"speed", 13)
	story._enter_town()
	story._return_to_hall()
	load_story()
	var guild = story.guild
	assert_true(guild.followers.is_empty())
	assert_eq(story.get_node("PartyStrip").cards.size(), 1)
	assert_eq(story.party.total_speed(), 1)
	guild._arrive(guild.STOICA, Vector2i(7, 5), Vector2i(7, 6), Vector2i.UP)
	guild.interact()
	choose("Leave")
	assert_false(story.party.is_active(stoica))
	guild.interact()
	choose()
	assert_eq(story.party.skills_for(stoica).experience(&"speed"), 3)
	assert_eq(guild.followers.size(), 1)
	guild._arrive(guild.HALLWAY, Vector2i(14, 3), Vector2i(14, 4), Vector2i.RIGHT)
	guild.interact()
	assert_eq(guild.room, guild.HALLWAY)
	assert_string_contains(story.dialogue.line_label.text, "corridor")
	story.dialogue.finish_line()
	story._advance()
	guild.place_party(Vector2i(2, 2), Vector2i(2, 3))
	guild.walk(Vector2i.UP)
	guild.interact()
	assert_eq(guild.room, guild.PATRICIA)
	assert_same(guild.resident.sprite_frames, preload("res://assets/overworld/party/patricia.tres"))
	guild.place_party(Vector2i(7, 5), Vector2i(7, 6))
	guild.interact()
	choose()
	load_story()
	assert_true(story.party.is_active(stoica))
	assert_true(story.party.is_active(patricia))
	assert_eq(story.guild.followers.size(), 2)
	assert_false(story.guild.resident.visible)


func test_crown_door_is_locked_until_recruitment_and_all_bedrooms_keep_both_lanes() -> void:
	var guild = story.guild
	guild._arrive(guild.HALLWAY, Vector2i(3, 2), Vector2i(3, 3), Vector2i.UP)
	guild.interact()
	assert_eq(guild.room, guild.HALLWAY)
	assert_string_contains(story.dialogue.line_label.text, "locked")
	story.dialogue.finish_line()
	story._advance()
	story.party.invite(StoryParty.Character.PATRICIA)
	var doors := {guild.PATRICIA: 2, guild.YUI: 7, guild.STOICA: 12}
	for bedroom in doors:
		for lane in 2:
			var at := Vector2i(doors[bedroom] + lane, 2)
			guild.place_party(at, at + Vector2i.DOWN)
			guild.walk(Vector2i.UP)
			guild.interact()
			assert_eq(guild.room, bedroom)
			assert_eq(guild.cell, Vector2i(6 + lane, 8))
			assert_eq(guild.cat_cell, Vector2i(7 - lane, 8))
			guild.walk(Vector2i.DOWN)
			assert_eq(guild.room, guild.HALLWAY)
			assert_eq(guild.cell, at)
			assert_eq(guild.cat_cell, at + (Vector2i.RIGHT if lane == 0 else Vector2i.LEFT))
			assert_eq(guild.followers.size(), 2)


func test_old_hallway_lights_and_shutters_move_clear_of_the_new_doors() -> void:
	var guild = story.guild
	var old := {Vector2i(8, 1): false, Vector2i(3, 0): false, Vector2i(12, 0): false}
	guild.start({"room": guild.HALLWAY, "cell": Vector2i(7, 2), "cat": Vector2i(8, 2),
			"facing": Vector2i.UP, "fixtures": {guild.HALLWAY: old}})
	guild.start(guild.snapshot())
	assert_eq(guild.ground.get_cell_atlas_coords(Vector2i(5, 1)), guild.CLOSED)
	assert_eq(guild.ground.get_cell_atlas_coords(Vector2i(11, 1)), guild.OPEN)
	var details: TileMapLayer = guild.layout.get_node("Details")
	for x in [1, 14]:
		assert_eq(details.get_cell_tile_data(Vector2i(x, 0)).get_custom_data("name"), "lantern_out")
	guild.interact()
	assert_eq(guild.room, guild.YUI)


func test_sleep_preserves_unclaimed_reward_and_protects_keepsakes() -> void:
	story.assignment = story.Assignment.REPORT
	story.party.add_item(&"magical_girl_manga")
	assert_false(story.party.move_to_display(&"magical_girl_manga"))
	await sleep_until_morning()
	assert_eq(story.assignment, story.Assignment.REPORT)
	assert_eq(story.party.coins, 0)
	assert_eq(story.party.item_count(&"magical_girl_manga"), 1)


func test_holt_house_visit_reload_and_return_to_southgate() -> void:
	var yui := StoryParty.Character.YUI
	var doorstep := Town.HOLT_HOUSE + Vector2i.DOWN
	story._enter_town()
	story.party.take_damage(yui, 3)
	story.town.place_party(doorstep, doorstep + Vector2i.RIGHT)
	story.town.walk(Vector2i.UP)
	assert_eq(story.guild.room, "Holt’s House")
	assert_eq(story.party.member_hp(yui), 7)
	assert_false(story.guild.can_enter(Vector2i(8, 5)))
	story.guild.place_party(Vector2i(8, 6), Vector2i(8, 7))
	story.guild.interact()
	story.dialogue.finish_line()
	assert_eq(story.get_node("Dialogue/Speaker").text, "HOLT")
	assert_string_contains(story.dialogue.line_label.text, "slimes")
	assert_string_contains(story.dialogue.line_label.text, "lumberjack")
	story._advance()
	story._save_checkpoint()
	load_story()
	assert_eq(story.guild.room, "Holt’s House")
	assert_eq(story.guild.cell, Vector2i(8, 6))
	assert_eq(story.party.member_hp(yui), 7)
	assert_true(story.party.is_active(StoryParty.Character.STOICA))
	story.guild.place_party(Vector2i(7, 8), Vector2i(6, 8))
	story.guild.walk(Vector2i.DOWN)
	assert_same(story.field, story.town)
	assert_eq(story.town.cell, doorstep)
	assert_eq(story.town.facing, Vector2i.DOWN)
	story.assignment = story.Assignment.REPORT
	story.town.facing = Vector2i.UP
	story.town.interact()
	story.guild.place_party(Vector2i(8, 6), Vector2i(8, 7))
	story.guild.interact()
	story.dialogue.finish_line()
	assert_string_contains(story.dialogue.line_label.text, "Slimes gone?")


func test_visiting_southgate_neighbors_and_returning_to_their_doorsteps() -> void:
	story._enter_town()
	story.party.take_damage(StoryParty.Character.YUI, 3)
	story.assignment = story.Assignment.REPORT
	var visits := [
		{"name": "Nora", "door": Town.NORA_HOUSE, "last_step": Vector2i.UP,
			"lines": ["fern", "My husband Theo plays ball with the kids out front"]},
		{"name": "Ben", "door": Town.BEN_HOUSE, "last_step": Vector2i.RIGHT,
			"lines": ["Guild got so popular, adventurers have been pouring into town", "at dawn", "ask Iris out for breakfast"]},
		{"name": "Iris", "door": Town.IRIS_HOUSE, "last_step": Vector2i.LEFT,
			"lines": ["Ben and I have been friends since we were kids", "heart-shaped one in his book"]},
	]
	for visit in visits:
		var doorstep: Vector2i = visit.door + Vector2i.DOWN
		story.town.place_party(doorstep, doorstep + Vector2i.RIGHT)
		story.town.facing = Vector2i.UP
		story.town.interact()
		var house = story.guild
		assert_same(story.field, house)
		assert_eq(house.room, visit.name + "’s House")
		for direction in [Vector2i.UP, Vector2i.UP, Vector2i.UP, visit.last_step]:
			assert_true(house.walk(direction))
			house._physics_process(house.STEP_TIME)
		assert_false(house.walk(Vector2i.UP))
		story._save_checkpoint()
		load_story()
		assert_eq(story.guild.room, house.room)
		assert_eq(story.guild.cell, house.cell)
		assert_eq(story.party.member_hp(StoryParty.Character.YUI), 7)
		assert_true(story.party.is_active(StoryParty.Character.STOICA))
		var before: Dictionary = story.party.snapshot()
		story.guild.interact()
		for line in visit.lines:
			assert_eq(story.get_node("Dialogue/Speaker").text, visit.name.to_upper())
			assert_same(story.get_node("Dialogue/Portrait").texture, story.guild.host.texture)
			story.dialogue.finish_line()
			assert_string_contains(story.dialogue.line_label.text, line)
			story._advance()
		assert_true(story.guild.exploring)
		assert_eq(story.party.snapshot(), before)
		assert_eq(story.assignment, story.Assignment.REPORT)
		story.guild.place_party(Vector2i(7, 8), Vector2i(6, 8))
		story.guild.walk(Vector2i.DOWN)
		assert_same(story.field, story.town)
		assert_eq(story.town.cell, doorstep)


func test_walk_from_bens_door_to_iris_and_read_their_album() -> void:
	story._enter_town()
	var town: Town = story.town
	var start := Town.BEN_HOUSE + Vector2i.DOWN
	town.place_party(start, start + Vector2i.LEFT)
	assert_true(town.walk(Vector2i.DOWN))
	town._physics_process(town.STEP_TIME)
	for x in range(start.x, Town.IRIS_HOUSE.x):
		assert_true(town.walk(Vector2i.RIGHT))
		town._physics_process(town.STEP_TIME)
		assert_eq(town.get_node("Lanes").get_cell_source_id(town.cell), 0)
	assert_true(town.walk(Vector2i.UP))
	town._physics_process(town.STEP_TIME)
	assert_eq(town.cell, Town.IRIS_HOUSE + Vector2i.DOWN)
	town.walk(Vector2i.UP)
	assert_same(story.field, story.guild)
	assert_eq(story.guild.room, "Iris’s House")
	for direction in [Vector2i.UP, Vector2i.UP, Vector2i.UP, Vector2i.LEFT]:
		assert_true(story.guild.walk(direction))
		story.guild._physics_process(story.guild.STEP_TIME)
	assert_false(story.guild.walk(Vector2i.LEFT))
	story.guild.interact()
	story.dialogue.finish_line()
	assert_string_contains(story.dialogue.line_label.text, "Ben, age six. Iris, age six.")
	story._advance()
	assert_true(story.guild.exploring)


func test_older_southgate_saves_clear_the_moved_game_and_new_house() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	for obstacle in [Town.PITCH + Vector2i(1, 4), Town.IRIS_HOUSE, Vector2i(24, 10), Town.BARREL]:
		# Load with Yui, Kuro or a companion on a flag, cottage, lake or barrel.
		for distance in 3:
			var at: Vector2i = obstacle + distance * Vector2i.DOWN
			story._enter_town({"cell": at, "cat": at + Vector2i.UP, "followers": [at + 2 * Vector2i.UP]})
			var town: Town = story.town
			assert_false(town.can_enter(obstacle))
			assert_eq(town.followers.size(), 2)
			for tile in [town.cell, town.cat_cell] + town.follower_cells():
				assert_true(town.can_enter(tile))
			assert_eq(town.cell.distance_squared_to(town.cat_cell), 1)


func test_noras_family_can_be_greeted_from_the_lower_street() -> void:
	story._enter_town()
	var town: Town = story.town
	var before: Dictionary = story.party.snapshot()
	for x in range(-2, 3):
		for y in [1, 2]:
			assert_true(town.can_enter(Town.NORA_HOUSE + Vector2i(x, y)))
	var names := {Town.POPPY: "POPPY", Town.THEO: "THEO", Town.MILO: "MILO"}
	for at: Vector2i in names:
		var approach := at + Vector2i.UP
		town.place_party(approach, approach + Vector2i.UP)
		assert_false(town.walk(Vector2i.DOWN))
		town.interact()
		assert_eq(story.mode, story.Mode.MESSAGE)
		assert_eq(story.get_node("Dialogue/Speaker").text, names[at])
		assert_same(story.get_node("Dialogue/Portrait").texture, town.family[at].texture)
		story.dialogue.finish_line()
		assert_string_contains(story.dialogue.line_label.text, "Nora" if at == Town.THEO else "Dad")
		var paused := town.ball.position
		town._physics_process(0.5)
		assert_eq(town.ball.position, paused)
		story._advance()
		assert_true(town.exploring)
	assert_eq(story.party.snapshot(), before)


func test_poppy_and_milo_toss_the_ball_over_theo_and_back() -> void:
	story._enter_town()
	var town: Town = story.town
	var start := town.ball.position
	var dad := town.family[Town.THEO]
	assert_lt(start.distance_to(town.family[Town.POPPY].position), 16.0)
	town._physics_process(Town.PASS_SECONDS / 2)
	assert_eq(town.ball.position.x, dad.position.x)
	assert_lt(dad.offset.y, 0.0)
	assert_lt(town.ball.position.y + 4, dad.position.y + dad.offset.y - 8)
	town._physics_process(Town.PASS_SECONDS / 2)
	assert_lt(town.ball.position.distance_to(town.family[Town.MILO].position), 16.0)
	assert_eq(dad.offset.y, 0.0)
	town._physics_process(Town.PASS_SECONDS)
	assert_eq(town.ball.position, start)


func test_older_southgate_saves_keep_the_party_clear_of_noras_family() -> void:
	story.party.unlock(StoryParty.Character.PATRICIA)
	# Yui, Kuro or the first companion could have saved on the grass.
	for at in [Town.THEO, Town.POPPY + Vector2i.UP, Town.MILO + 2 * Vector2i.UP]:
		var cat: Vector2i = at + Vector2i.DOWN
		var follower := cat + (Vector2i.RIGHT if at == Town.THEO else Vector2i.DOWN)
		story._enter_town({"cell": at, "cat": cat, "followers": [follower]})
		var town: Town = story.town
		assert_eq(town.followers.size(), 2)
		for tile in [town.cell, town.cat_cell] + town.follower_cells():
			assert_true(town.can_enter(tile))
			assert_false(Town.FAMILY.has(tile))


func test_bakery_order_survives_reload_and_pays_once_after_sleep() -> void:
	var doorstep := Town.BAKERY + Vector2i.DOWN
	story._enter_town()
	story.town.place_party(doorstep, doorstep + Vector2i.RIGHT)
	story.town.walk(Vector2i.UP)
	assert_eq(story.guild.room, "Bakery")
	story.guild.place_party(Vector2i(6, 6), Vector2i(6, 7))
	story.guild.interact()
	assert_string_contains(story.dialogue.line_label.text, "Gelatin")
	story._explore()
	story.party.add_item(&"gelatin", 2)
	story.guild.interact()
	choose("Leave")
	assert_eq(story.party.item_count(&"gelatin"), 2)
	story.guild.interact()
	choose()
	story.dialogue.finish_line()
	var dyes := story.get_node("Dialogue/Choices") as GridContainer
	assert_eq(dyes.columns, 2)
	assert_eq(dyes.get_child(3).text, "Purple")
	dyes.get_child(3).pressed.emit()
	assert_eq(story.party.item_count(&"gelatin"), 1)
	load_story()
	assert_eq(story.guild.room, "Bakery")
	story.guild.interact()
	assert_string_contains(story.dialogue.line_label.text, "tomorrow")
	assert_eq(story.party.item_count(&"purple_bomb"), 0)
	story._explore()
	story.guild.place_party(Vector2i(6, 8), Vector2i(7, 8))
	story.guild.walk(Vector2i.DOWN)
	assert_eq(story.town.cell, doorstep)
	story._return_to_hall()
	await sleep_until_morning()
	story._explore()
	story._enter_town()
	story.town.place_party(doorstep, doorstep + Vector2i.RIGHT)
	story.town.walk(Vector2i.UP)
	story.guild.place_party(Vector2i(6, 6), Vector2i(6, 7))
	story.guild.interact()
	assert_string_contains(story.dialogue.line_label.text, "recipe")
	story.dialogue.finish_line()
	story._advance()
	assert_string_contains(story.dialogue.line_label.text, "Purple Bomb")
	load_story()
	story.guild.interact()
	assert_eq(story.party.item_count(&"purple_bomb"), 1)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.party.bakery_order, &"")


func test_bram_roams_the_crossroads_and_stops_to_complain() -> void:
	story._enter_town()
	var town: Town = story.town
	var home := Town.BRAM_HOME
	town.place_party(home + Vector2i.DOWN, home + 2 * Vector2i.DOWN)
	assert_false(town.walk(Vector2i.UP))
	town._physics_process(2.0)
	assert_ne(town.bram_cell, home)
	assert_false(town.can_enter(home))
	assert_false(town.can_enter(town.bram_cell))
	town.interact()
	assert_eq(town.bram.animation, &"idle_down")
	story.dialogue.finish_line()
	assert_eq(story.get_node("Dialogue/Speaker").text, "BRAM")
	assert_string_contains(story.dialogue.line_label.text, "inner walls")
	story._advance()
	story.dialogue.finish_line()
	assert_string_contains(story.dialogue.line_label.text, "kingdom’s edge")
	town._physics_process(3.0)
	assert_eq(town.bram_cell, home)
	story._advance()
	assert_true(town.exploring)
	for i in 60:
		town._physics_process(2.0)
		assert_true(town.bram_cell.distance_to(home) <= Town.BRAM_RADIUS)
		assert_false(town.party_occupies(town.bram_cell))
		assert_eq(town.streets.get_cell_source_id(town.bram_cell), 0)
		town._physics_process(Town.BRAM_STEP)
		assert_eq(town.bram.position, town._feet(town.bram_cell))


func test_bram_yields_to_party_loading_at_crossroads() -> void:
	story._enter_town({"cell": Town.BRAM_HOME, "cat": Town.BRAM_HOME + Vector2i.LEFT})
	assert_false(story.town.party_occupies(story.town.bram_cell))
	assert_true(story.town.can_enter(Town.BRAM_HOME))


func test_sparring_teams_jog_in_place_and_leave_the_street_open() -> void:
	story._enter_town()
	var town = story.town
	var runners := {}
	for actor in town.get_children():
		if actor is AnimatedSprite2D and actor.sprite_frames == preload("res://assets/overworld/southgate/sparring.tres"):
			var at: Vector2i = town.ground.local_to_map(actor.position - Vector2(0, 8))
			assert_false(town.can_enter(at))
			if actor.is_playing():
				runners[actor] = actor.position
	assert_eq(runners.size(), 10)
	for x in range(12, 26):
		assert_true(town.can_enter(Vector2i(x, 50)))
		assert_true(town.can_enter(Vector2i(x, 51)))
	for y in range(47, 51):
		assert_true(town.can_enter(Vector2i(12, y)))
	for at: Vector2i in Town.DRILL:
		assert_true(Rect2i(Town.PITCH, Vector2i(17, 10)).has_point(at))
		var name_on_field: String = Town.DRILL[at].get("name", Town.DRILL[at].pose)
		assert_eq(town.get_node(name_on_field).position, town._feet(at))
		if Town.DRILL[at].pose.ends_with("flag"):
			town.place_party(at + Vector2i.DOWN, at + 2 * Vector2i.DOWN)
			town.facing = Vector2i.UP
			town.interact()
			story.dialogue.finish_line()
			assert_string_contains(story.dialogue.line_label.text, "Capture the flag!")
			story._advance()
	await wait_seconds(0.25)
	for actor in runners:
		assert_eq(actor.position, runners[actor])
		assert_true(actor.is_playing())


func test_every_adventurer_can_be_reached_and_has_unique_dialogue() -> void:
	story._enter_town()
	var town: Town = story.town
	var speakers := {}
	var lines := {}
	for at: Vector2i in Town.DRILL:
		var participant: Dictionary = Town.DRILL[at]
		if participant.pose.ends_with("flag"):
			continue
		for direction: Vector2i in town.FACING:
			var approach := at - direction
			if not town.can_enter(approach) or not town.can_enter(approach - direction):
				continue
			town.facing = direction
			town.place_party(approach, approach - direction)
			town.interact()
			assert_eq(story.mode, story.Mode.MESSAGE)
			story.dialogue.finish_line()
			speakers[story.get_node("Dialogue/Speaker").text] = true
			lines[story.dialogue.line_label.text] = true
			assert_same(story.get_node("Dialogue/Portrait").texture, Town.SPARRING.get_frame_texture(participant.pose, 0))
			story._advance()
			assert_true(town.exploring)
			break
	assert_eq(speakers.size(), 10)
	assert_eq(lines.size(), 10)


func test_kuro_rescues_a_wiped_party_once_and_hides_when_stoica_wakes() -> void:
	const CHAR := StoryParty.Character
	story._enter_town()
	story._enter_wood()
	story.party.add_item(&"gelatin")
	story.party.take_damage(CHAR.YUI, 9)
	story.party.take_damage(CHAR.STOICA, 9)
	story._start_battle(story.forest.enemies[0])
	await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0)
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	battle._hit_enemy(3)
	var health := battle.health
	scene._raise_row()
	assert_null(scene.transformation)
	scene._raise_row()
	assert_true(battle.rescue_pending)
	assert_false(scene.overlay.visible)
	var board := battle.cells.duplicate()
	battle.advance(100)
	scene.transformation.custom_step(3.0)
	assert_eq(battle.cells, board)
	assert_eq(battle.health, health)
	assert_eq(battle.state, ClassicRound.State.PLAYING)
	assert_eq(battle.member_hp(CHAR.RIKU), 10)
	assert_false(story.party.snapshot().members.has(CHAR.RIKU))
	assert_eq(scene.get_node("Stats").inspected, CHAR.RIKU)
	scene._raise_row()
	assert_eq(battle.last_target, CHAR.RIKU)
	scene._open_bag()
	var bag = scene.get_node("BagMenu")
	bag._select_slot(bag.items.find(&"gelatin"))
	bag.targets[CHAR.STOICA].pressed.emit()
	assert_eq(battle.member_hp(CHAR.STOICA), 3)
	assert_false(story.party.is_active(CHAR.RIKU))
	assert_false(scene.get_node("Stats").portraits.has(CHAR.RIKU))
	assert_eq(battle.state, ClassicRound.State.PAUSED)
	scene.transformation.custom_step(2.0)
	assert_eq(battle.state, ClassicRound.State.PLAYING)
	story.party.take_damage(CHAR.STOICA, 2)
	scene._raise_row()
	assert_true(battle.party_defeated)
	assert_null(scene.transformation)


func test_kuro_wins_after_lethal_ambush_and_returns_as_cat() -> void:
	const CHAR := StoryParty.Character
	story._enter_town()
	story._enter_wood()
	story.party.dismiss_companions()
	story.party.take_damage(CHAR.YUI, 9)
	story._start_battle(story.forest.enemies[0], StoryBattleRound.Opening.AMBUSH)
	await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0)
	var scene = story.battle
	scene.transformation.custom_step(3.0)
	var battle: StoryBattleRound = scene.round_data
	battle.health = 1
	battle.cells.fill(0)
	for i in 3:
		battle.cells[-1 - i] = ClassicRound.shaped_block(CHAR.RIKU, ClassicRound.Shape.SPADE)
	var cell := Vector2i(battle.settings.grid_x - 1, battle.settings.grid_y - 1)
	scene._on_clear(battle.clear_at(cell), cell)
	assert_eq(battle.state, ClassicRound.State.WON)
	scene._play_again()
	scene.transformation.custom_step(2.0)
	assert_null(story.battle)
	assert_gt(story.party.member_hp(CHAR.YUI), 0)
	assert_null(story.party.skills_for(CHAR.RIKU))
	assert_false(story.get_node("PartyStrip").cards.has(CHAR.RIKU))
	var saved := StoryParty.new()
	saved.restore(story.party.snapshot())
	assert_false(saved.is_active(CHAR.RIKU))
	saved.take_damage(CHAR.YUI, 10)
	saved.transform_kuro()
	assert_eq(saved.skills_for(CHAR.RIKU).experience(&"attack"), 3)


func cross_pass() -> void:
	story._enter_town()
	story._enter_wood()
	var wood = story.forest
	for x in range(88, 100):
		assert_true(wood.can_enter(Vector2i(x, 35)))
	wood.place_party(Vector2i(99, 35), Vector2i(98, 35))
	wood.walk(Vector2i.RIGHT)
	assert_same(story.field, story.mountain)


func test_mountain_entrances_and_skeleton_use_the_full_artwork() -> void:
	cross_pass()
	var m = story.mountain
	var rocks := m.get_node("Pass/Rocks") as TileMapLayer
	var scenery := {"CaveEntrance": m.MOUTH, "DenEntrance": m.DEN_MOUTH, "Skeleton": m.SKELETON}
	for key in scenery:
		var cell: Vector2i = scenery[key]
		var sprite := m.map.get_node(key) as Sprite2D
		var region := Rect2(128, 32, 16, 32) if cell == m.SKELETON else Rect2(48, 32, 48, 32)
		assert_same(sprite.texture, preload("res://assets/overworld/whitewolf/terrain.png"))
		assert_eq(sprite.region_rect, region)
		var bounds := sprite.get_rect()
		assert_eq(bounds.size, region.size)
		assert_eq(sprite.position + bounds.get_center(), rocks.map_to_local(cell) - Vector2(0, 8))
		assert_eq(rocks.get_cell_source_id(cell), -1, "No tile should overlap %s" % key)
	for door in [m.MOUTH, m.DEN_MOUTH]:
		for side in [Vector2i.LEFT, Vector2i.RIGHT]:
			assert_eq(rocks.get_cell_source_id(door + side), -1, "Cliffs must leave the arch clear")
			assert_false(m.can_enter(door + side))


func test_skeleton_can_be_a_one_time_find_even_after_using_the_bandage() -> void:
	cross_pass()
	story.party.replenish.mountain_skeleton = 0
	story.mountain._inspect(story.mountain.SKELETON)
	assert_true(story.party.spend_bandage())
	story.party.sleep()
	story.mountain._inspect(story.mountain.BAG)
	assert_eq(story.party.item_count(&"bandage"), 0)


func test_mountain_pass_audio_reachability_and_daily_bandage() -> void:
	cross_pass()
	var m = story.mountain
	assert_false(story.forest_music.playing)
	assert_true(m.get_node("Wind").playing)
	assert_true(m.get_node("Wind").stream.loop)
	assert_false(m.get_node("HowlTimer").is_stopped())
	var calls := m.get_node("Howl").stream as AudioStreamRandomizer
	assert_eq(calls.playback_mode, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)
	assert_eq(calls.streams_count, 3)
	for i in calls.streams_count:
		var call_stream := calls.get_stream(i) as AudioStreamOggVorbis
		assert_false(call_stream.loop)
		assert_lt(call_stream.get_length(), 16.0)
	m.get_node("HowlTimer").timeout.emit()
	assert_true(m.get_node("Howl").playing)
	var reachable := {Vector2i(m.cell): true}
	var todo: Array[Vector2i] = [m.cell]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for direction: Vector2i in m.FACING:
			var next := at + direction
			if m.can_enter(next) and not reachable.has(next):
				reachable[next] = true
				todo.append(next)
	assert_eq(m.target_count(), 7)
	assert_eq(m.enemies.size(), 11)
	for enemy in m.enemies.duplicate():
		assert_true(reachable.has(enemy.cell))
		m.remove_enemy(enemy)
	assert_false(m.reveal_boss())
	assert_true(reachable.has(m.boss_spawn))
	assert_true(m.can_enter(Vector2i(22, 5)))
	assert_true(reachable.has(m.MOUTH + Vector2i.DOWN))
	assert_true(reachable.has(m.DEN_MOUTH + Vector2i.DOWN))
	m.place_party(m.MOUTH + Vector2i.DOWN, m.MOUTH + Vector2i.DOWN * 2)
	m.walk(Vector2i.UP)
	assert_false(m.get_node("Wind").playing)
	assert_false(m.can_enter(m.SKELETON))
	assert_false(m.can_enter(m.BAG))
	for direction in [Vector2i.UP, Vector2i.UP, Vector2i.RIGHT]:
		assert_true(m.walk(direction))
		m._physics_process(0.2)
	assert_eq(m.cell, m.SKELETON + Vector2i.DOWN)
	m.facing = Vector2i.UP
	m.interact()
	assert_eq(story.party.item_count(&"bandage"), 1)
	load_story()
	m = story.mountain
	assert_same(story.field, m)
	assert_eq(m.cell, m.SKELETON + Vector2i.DOWN)
	assert_false(m.get_node("Wind").playing)
	story.party.replenish.mountain_skeleton = 1
	m.interact()
	assert_eq(story.party.item_count(&"bandage"), 1)
	story._explore()
	story.party.sleep()
	m.interact()
	assert_eq(story.party.item_count(&"bandage"), 2)
	story._explore()
	m.place_party(m.EXIT + Vector2i.UP, m.EXIT + Vector2i.UP * 2)
	m.facing = Vector2i.DOWN
	m.interact()
	assert_eq(m.cell, m.MOUTH + Vector2i.DOWN * 2)
	assert_true(m.get_node("Wind").playing)
	m.place_party(Vector2i(0, 28), Vector2i(1, 28))
	m.walk(Vector2i.LEFT)
	assert_same(story.field, story.forest)
	assert_false(m.get_node("Wind").playing)
	assert_true(m.get_node("HowlTimer").is_stopped())
	assert_true(story.forest_music.playing)
	assert_eq(story.forest.cell, Vector2i(96, 35))


func test_new_foxes_on_old_saves_yield_to_party_and_existing_monsters() -> void:
	cross_pass()
	for area in [story.forest, story.mountain]:
		var fox: OverworldMonster = area.map.get_node("RedFox" if area == story.forest else "SnowFox")
		var saved: Dictionary = area.snapshot()
		saved.enemies.erase(fox.name)
		saved.cell = fox.home + Vector2i.LEFT
		saved.cat = fox.home
		saved.followers = [fox.home + Vector2i.RIGHT]
		saved.enemies.Rabbit0.cell = fox.home + Vector2i.DOWN
		area.restore(saved)
		assert_false(area.party_occupies(fox.cell))
		assert_ne(fox.cell, saved.enemies.Rabbit0.cell)
		assert_true(area.can_enter(fox.cell))
		assert_true(area.paths.is_point_solid(fox.cell))
		assert_eq(fox.position, area._feet(fox.cell))


func test_fox_battles_use_their_own_art_and_leave_both_mission_counts_alone() -> void:
	take_job()
	story._enter_town()
	story._enter_wood()
	var salves: int = story.party.item_count(&"mint_salve")
	for is_snow in [false, true]:
		if is_snow:
			story._enter_mountain()
		var area = story.field
		var fox: OverworldMonster = area.map.get_node("SnowFox" if is_snow else "RedFox")
		var key := "fox_snow" if is_snow else "fox_red"
		assert_same(fox.sprite_frames, load("res://assets/overworld/monsters/%s.tres" % key))
		assert_true(fox.is_playing())
		assert_false(fox.pursues)
		assert_false(fox.assignment_target)
		assert_false(area.paths.get_id_path(area.cell, fox.cell + Vector2i.LEFT).is_empty())
		story._start_battle(fox)
		assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
		var fight = story.battle
		var sprite: AnimatedSprite2D = fight.get_node("Enemy")
		assert_same(sprite.sprite_frames, load("res://assets/battlers/%s.tres" % key))
		assert_true(sprite.is_playing())
		if is_snow:
			fight.round_data._rng.seed = 3
			fight._raise_row()
			assert_eq(fight.get_node("%ModalTitle").text, "Snow Fox fled!")
		else:
			fight.round_data._hit_enemy(999)
		fight._play_again()
		assert_false(fox in area.enemies)
		assert_eq(story.party.item_count(&"mint_salve"), salves + 1)
		assert_eq(area.target_count(), 7 if is_snow else 6)
	load_story()
	assert_has(story.mountain.defeated, "SnowFox")
	assert_has(story.forest.defeated, "RedFox")


func test_mountain_rabbit_victory_preserves_the_pack_and_forest_rabbits() -> void:
	cross_pass()
	var m = story.mountain
	var rabbit: OverworldMonster = m.map.get_node("Rabbit0")
	assert_false(rabbit.pursues)
	assert_eq(rabbit.health, 24)
	story._start_battle(rabbit)
	assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
	var scene = story.battle
	assert_eq(scene.get_node("Title").text, "Mountain encounter")
	assert_true(scene.round_data.rise_on_clear)
	assert_false(scene.round_data.drop_on_clear)
	scene.round_data._hit_enemy(24)
	scene._play_again()
	assert_eq(story.get_node("Encounters").text, "WOLVES LEFT  /  7")
	assert_true(m.get_node("Wind").playing)
	load_story()
	assert_eq(story.mountain.enemies.size(), 10)
	assert_eq(story.mountain.target_count(), 7)
	assert_eq(story.party.item_count(&"raw_rabbit_meat"), 1)
	assert_eq(story.party.item_count(&"rabbit_hide"), 1)
	story._return_from_mountain()
	assert_has(story.forest.enemies, story.forest.map.get_node("Rabbit0"))


func test_wolf_job_boss_battle_bandage_and_reward_survive_reload() -> void:
	take_job(Missions.Job.WOLVES)
	assert_true(story.wolf_job)
	cross_pass()
	assert_false(story.forest.on_assignment)
	var m = story.mountain
	assert_true(m.on_assignment)
	for i in 6:
		m.remove_enemy(m.enemies[0])
		assert_false(m.reveal_boss())
	story._return_from_mountain()
	story._enter_town()
	load_story()
	story._enter_wood()
	story._enter_mountain()
	m = story.mountain
	assert_eq(m.target_count(), 1)
	m.remove_enemy(m.enemies[0])
	assert_true(m.reveal_boss())
	story._save_checkpoint()
	load_story()
	m = story.mountain
	assert_eq(m.target_count(), 1)
	assert_has(m.enemies, m.boss)
	assert_eq(story.get_node("Encounters").text, "DEFEAT THE ALPHA WOLF")
	assert_true(m.boss.visible)
	story.party.add_item(&"bandage")
	await play_boss_intro(m.boss)
	assert_false(m.get_node("Wind").playing)
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	assert_true(battle.drop_on_clear)
	var yui := StoryParty.Character.YUI
	battle._land_block(0, yui)
	scene._open_bag()
	var bag = scene.get_node("BagMenu")
	bag._select_slot(bag.items.find(&"bandage"))
	assert_true(bag.targets[StoryParty.Character.STOICA].disabled)
	assert_false(bag.targets[yui].disabled)
	bag.targets[yui].pressed.emit()
	assert_eq(battle.bleed_ticks(yui), 0)
	assert_eq(story.party.item_count(&"bandage"), 0)
	assert_eq(battle.member_hp(yui), 10)
	battle._hit_enemy(999)
	scene._play_again()
	assert_eq(story.assignment, story.Assignment.REPORT)
	assert_true(m.get_node("Wind").playing)
	load_story()
	assert_eq(story.mountain.target_count(), 0)
	assert_eq(story.mountain.enemies.size(), 4)
	for item in battle.drops:
		assert_eq(story.party.item_count(item), battle.drops[item])
		assert_eq(story.party.use_item(item, yui), 0)
		assert_true(story.party.move_to_display(item))
		assert_true(story.party.reclaim(item))
	story._return_from_mountain()
	story._enter_town()
	story._return_to_hall()
	story._meet_master()
	assert_eq(story.assignment, story.Assignment.COMPLETE)
	assert_eq(story.party.item_count(&"gelatin"), 2)


func enter_lower_cave() -> void:
	var mountain = story.mountain
	var door: Vector2i = mountain.DEN_MOUTH
	mountain.place_party(door + Vector2i.DOWN, door + Vector2i.DOWN * 2)
	mountain.walk(Vector2i.UP)
	assert_same(story.field, story.den)
	assert_false(mountain.get_node("Wind").playing)


func leave_lower_cave() -> void:
	var den = story.den
	den.place_party(den.EXIT + Vector2i.UP, den.EXIT + Vector2i.UP * 2)
	den.facing = Vector2i.DOWN
	den.interact()
	assert_same(story.field, story.mountain)
	assert_eq(story.mountain.cell, story.mountain.DEN_MOUTH + Vector2i.DOWN * 2)
	assert_true(story.mountain.get_node("Wind").playing)


func test_free_cave_exploration_has_five_reachable_monsters_and_no_bear() -> void:
	cross_pass()
	enter_lower_cave()
	var den = story.den
	var reachable := {Vector2i(den.cell): true}
	var todo: Array[Vector2i] = [den.cell]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for direction: Vector2i in den.FACING:
			var next := at + direction
			if den.can_enter(next) and not reachable.has(next):
				reachable[next] = true
				todo.append(next)
	assert_true(reachable.has(den.boss_spawn))
	assert_true(reachable.has(den.alternate_spawn))
	assert_true(reachable.has(den.EXIT + Vector2i.UP))
	var residents := {}
	for enemy in den.enemies.duplicate():
		assert_true(reachable.has(enemy.cell))
		residents[enemy.title] = residents.get(enemy.title, 0) + 1
		den.remove_enemy(enemy)
	assert_eq(residents, {"Cave Bat": 2, "Cave Snake": 2, "Cave Frog": 1})
	assert_false(den.reveal_boss())
	leave_lower_cave()
	assert_eq(story.mountain.target_count(), 7)


func test_bear_job_survives_travel_and_reload_and_pays_once() -> void:
	take_job(Missions.Job.BEAR)
	cross_pass()
	assert_false(story.forest.on_assignment)
	assert_false(story.mountain.on_assignment)
	enter_lower_cave()
	var den = story.den
	assert_true(den.on_assignment)
	assert_eq(den.target_count(), 5)
	for i in 4:
		den.remove_enemy(den.enemies[0])
		assert_false(den.reveal_boss())
	leave_lower_cave()
	story._return_from_mountain()
	story._enter_town()
	story._return_to_hall()
	load_story()
	cross_pass()
	enter_lower_cave()
	den = story.den
	assert_eq(den.target_count(), 1)
	story._start_battle(den.enemies[0])
	assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
	assert_eq(story.battle.get_node("Title").text, "Cave encounter")
	story.battle.round_data._hit_enemy(999)
	story.battle._play_again()
	assert_eq(story.party.item_count(&"frog_legs"), 1)
	assert_has(den.enemies, den.boss)
	load_story()
	den = story.den
	assert_same(story.field, den)
	assert_eq(story.get_node("Encounters").text, "DEFEAT THE BEAR")
	assert_eq(den.enemies.size(), 1)
	assert_has(den.enemies, den.boss)
	await play_boss_intro(den.boss)
	story.battle.round_data._hit_enemy(999)
	story.battle._play_again()
	assert_eq(story.assignment, story.Assignment.REPORT)
	load_story()
	assert_eq(story.den.target_count(), 0)
	assert_eq(story.party.item_count(&"bear_hide"), 1)
	leave_lower_cave()
	story._return_from_mountain()
	story._enter_town()
	story._return_to_hall()
	assert_eq(story.party.coins, 0)
	story._meet_master()
	assert_eq(story.assignment, story.Assignment.COMPLETE)
	assert_eq(story.party.coins, 500)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	load_story()
	story._meet_master()
	assert_eq(story.party.coins, 500)


func test_apothecary_counter_saves_immediately_and_exits_at_the_right_door() -> void:
	var doorstep := Town.APOTHECARY + Vector2i.DOWN
	var yui := StoryParty.Character.YUI
	story.party.coins = 6
	story.party.take_damage(yui, 6)
	story.party.add_item(&"gelatin", 3)
	story._enter_town({"cell": doorstep, "cat": doorstep + Vector2i.RIGHT, "facing": Vector2i.UP})
	story.town.interact()
	assert_eq(story.guild.room, "Apothecary")
	assert_eq(story.guild.host.name, &"Ivy")
	assert_eq(story.guild.cell, Vector2i(6, 8))
	for step in 2:
		assert_true(story.guild.walk(Vector2i.UP))
		story.guild._physics_process(story.guild.STEP_TIME)
	assert_false(story.guild.can_enter(Vector2i(6, 5)))
	story.guild.interact()
	var menu = story.get_node("CraftingMenu")
	assert_true(menu.visible)
	assert_false(story.guild.exploring)
	assert_eq(story.mode, story.Mode.FIELD_MENU)
	var row = menu.recipes.get_node("mint_salve")
	var make: Button = row.get_node("Make")
	assert_true(make.has_focus())
	assert_eq(menu.get_node("Paper/Wallet/Balance").text, "6 coins")
	assert_eq(row.get_node("Price/Fee").text, "5")
	assert_eq(row.get_node("Ingredients/gelatin/Count").text, "3 / 2")
	assert_true(menu.recipes.get_node("mana_potion/Make").disabled)
	make.pressed.emit()
	assert_true(make.disabled)
	assert_true(menu.close.has_focus())
	assert_eq(row.get_node("Ingredients/gelatin/Count").text, "1 / 2")
	assert_eq(row.get_node("Stock").text, "In bag  ×1")
	assert_eq(menu.get_node("Paper/Wallet/Balance").text, "1 coin")
	assert_eq(story.get_node("Encounters").text, "DAY 1  /  1 COIN")
	assert_string_contains(menu.get_node("Paper/Message").text, "Mint Salve")
	assert_eq(profile.story_slot(1).location, "house")
	load_story()
	assert_eq(story.guild.room, "Apothecary")
	assert_eq(story.guild.cell, Vector2i(6, 6))
	assert_eq(story.party.coins, 1)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.party.item_count(&"mint_salve"), 1)
	assert_eq(story.party.member_hp(yui), 4)
	var bag = story.get_node("BagMenu")
	story.get_node("Bag").pressed.emit()
	bag._select_slot(bag.items.find(&"mint_salve"))
	bag.targets[yui].pressed.emit()
	assert_eq(story.party.member_hp(yui), 10)
	assert_eq(story.party.item_count(&"mint_salve"), 0)
	bag.close_requested.emit()
	story.guild.place_party(Vector2i(7, 8), Vector2i(6, 8))
	story.guild.walk(Vector2i.DOWN)
	assert_same(story.field, story.town)
	assert_eq(story.town.cell, doorstep)


func test_ivy_shows_missing_supplies_and_cancel_preserves_the_bag() -> void:
	var doorstep := Town.APOTHECARY + Vector2i.DOWN
	story.party.coins = 4
	story.party.add_item(&"gelatin", 2)
	story._enter_town({"cell": doorstep, "cat": doorstep + Vector2i.RIGHT})
	story.town.walk(Vector2i.UP)
	var guild = story.guild
	guild.place_party(Vector2i(5, 3), Vector2i(4, 3))
	guild.facing = Vector2i.RIGHT
	var before: Dictionary = story.party.snapshot()
	guild.interact()
	var menu = story.get_node("CraftingMenu")
	assert_true(menu.visible)
	assert_true(menu.close.has_focus())
	assert_eq(menu.recipes.get_node("mint_salve/Make").tooltip_text, "Short by 1 coin")
	for row in menu.recipes.get_children():
		assert_true(row.get_node("Make").disabled)
		for entry in row.get_node("Ingredients").get_children():
			assert_false(entry.get_node("Source").text.is_empty())
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	story._input(key)
	assert_false(menu.visible)
	assert_true(guild.exploring)
	assert_eq(story.party.snapshot(), before)


func test_blacksmith_charges_once_and_saves_the_gear_at_the_counter() -> void:
	var doorstep := Town.BLACKSMITH + Vector2i.DOWN
	story.party.coins = 25
	story.party.add_item(&"crab_claw", 4)
	story.party.add_item(&"shell", 2)
	story._enter_town({"cell": doorstep, "cat": doorstep + Vector2i.RIGHT})
	story.town.walk(Vector2i.UP)
	assert_eq(story.guild.room, "Blacksmith")
	assert_eq(story.guild.host.name, &"Flint")
	for step in 2:
		assert_true(story.guild.walk(Vector2i.UP))
		story.guild._physics_process(story.guild.STEP_TIME)
	assert_false(story.guild.can_enter(Vector2i(6, 5)))
	story.guild.interact()
	var menu = story.get_node("CraftingMenu")
	assert_true(menu.visible)
	assert_false(story.guild.exploring)
	assert_eq(menu.get_node("Paper/Title").text, "Flint’s Forge")
	assert_eq(menu.get_node("Paper/Wallet/Balance").text, "25 coins")
	var axe = menu.recipes.get_node("coral_axe")
	var shield = menu.recipes.get_node("tide_shield")
	assert_eq(axe.get_node("Price/Fee").text, "20")
	assert_string_contains(axe.get_node("Effect").text, "+2 Attack")
	assert_true(axe.get_node("Make").has_focus())
	assert_false(shield.get_node("Make").disabled)
	axe.get_node("Make").pressed.emit()
	assert_eq(axe.get_node("Ingredients/crab_claw/Count").text, "2 / 2")
	assert_eq(axe.get_node("Stock").text, "In bag  ×1")
	assert_true(axe.get_node("Make").disabled)
	assert_true(shield.get_node("Make").disabled)
	assert_true(menu.close.has_focus())
	assert_eq(menu.get_node("Paper/Wallet/Balance").text, "5 coins")
	axe.get_node("Make").pressed.emit()
	assert_eq(story.party.item_count(&"coral_axe"), 1)
	assert_eq(story.party.coins, 5)
	load_story()
	assert_eq(story.guild.room, "Blacksmith")
	assert_eq(story.guild.cell, Vector2i(6, 6))
	assert_eq(story.party.coins, 5)
	assert_eq(story.party.item_count(&"crab_claw"), 2)
	assert_eq(story.party.item_count(&"coral_axe"), 1)
	story.guild.place_party(Vector2i(6, 8), Vector2i(7, 8))
	story.guild.walk(Vector2i.DOWN)
	assert_same(story.field, story.town)
	assert_eq(story.town.cell, doorstep)


func test_changing_shops_shows_only_the_current_hosts_recipes() -> void:
	var menu = story.get_node("CraftingMenu")
	story.party.coins = 50
	story.party.add_item(&"gelatin", 2)
	story.party.add_item(&"crab_claw", 2)
	story._enter_town()
	for door in [Town.BLACKSMITH, Town.APOTHECARY, Town.BLACKSMITH]:
		var step: Vector2i = door + Vector2i.DOWN
		story.town.place_party(step, step + Vector2i.RIGHT)
		story.town.facing = Vector2i.UP
		story.town.interact()
		story.guild.place_party(Vector2i(5, 3), Vector2i(5, 2))
		story.guild.facing = Vector2i.RIGHT
		story.guild.interact()
		assert_true(menu.visible)
		assert_eq(menu.recipes.get_child_count(), 4)
		assert_eq(menu.recipes.has_node("coral_axe"), door == Town.BLACKSMITH)
		assert_eq(menu.recipes.has_node("mint_salve"), door == Town.APOTHECARY)
		assert_same(menu.get_node("Paper/Stamp/Host").texture, story.guild.host.texture)
		menu.close.pressed.emit()
		story.guild.place_party(Vector2i(7, 8), Vector2i(6, 8))
		story.guild.walk(Vector2i.DOWN)
	assert_eq(story.party.coins, 50)


func test_apothecary_barrel_and_mana_potion() -> void:
	var yui := StoryParty.Character.YUI
	story.party.spend_special(yui)
	var at := Town.BARREL + Vector2i.DOWN
	story._enter_town({"cell": at, "cat": at + Vector2i.LEFT, "facing": Vector2i.UP})
	assert_true(story.town.can_enter(at))
	assert_false(story.town.can_enter(Town.BARREL))
	story.town.interact()
	assert_eq(story.party.item_count(&"mana_potion"), 1)
	story.dialogue.finish_line()
	story._advance()
	var bag = story.get_node("BagMenu")
	bag.open_for(story.party)
	bag._select_slot(bag.items.find(&"mana_potion"))
	bag.targets[yui].pressed.emit()
	assert_eq(story.party.special_charge(yui), 25)
	assert_eq(story.party.item_count(&"mana_potion"), 0)
	bag.hide()
	load_story()
	assert_eq(story.party.special_charge(yui), 25)
	story.town.interact()
	assert_eq(story.party.item_count(&"mana_potion"), 0)


func test_beach_round_trip_saves_progress_without_touching_the_slime_job() -> void:
	assert_false(story.forest.can_enter(Vector2i(31, 119)))
	take_job()
	story._enter_town()
	story._enter_wood()
	var wood = story.forest
	assert_true(wood.can_enter(Vector2i(31, 119)))
	wood.place_party(Vector2i(31, 119), Vector2i(31, 118))
	wood.walk(Vector2i.DOWN)
	var beach = story.beach
	assert_same(story.field, beach)
	assert_eq(beach.target_count(), 7)
	assert_false(beach.can_enter(Vector2i(17, 8)))
	assert_false(beach.boss.visible)
	var paths := AStarGrid2D.new()
	paths.region = beach.paths.region
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.update()
	for at in beach.blocked:
		paths.set_point_solid(at)
	for enemy in beach.enemies:
		assert_false(paths.get_id_path(beach.cell, enemy.home).is_empty(), enemy.name)
		for offset in enemy.patrol_offsets:
			assert_false(paths.get_id_path(enemy.home, enemy.home + offset).is_empty(), enemy.name)
	for spawn in [beach.boss_spawn, beach.alternate_spawn]:
		assert_false(paths.get_id_path(beach.cell, spawn).is_empty())
	story._start_battle(beach.get_node("Shore/SandcastleMimic"))
	assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
	var fight = story.battle
	assert_eq(fight.get_node("Title").text, "Beach encounter")
	for i in 2:
		fight._raise_row()
	var castle := preload("res://assets/blocks/sandcastle.png")
	assert_same(fight.next_faces[fight.round_data.sandcastle_column].texture, castle)
	fight._raise_row()
	assert_same(fight.board.block_texture(ClassicRound.BLACK_BOMB), castle)
	assert_same(fight.board.block_texture(StoryParty.Character.YUI, true), castle)
	assert_same(fight.next_faces[0].texture, castle)
	fight.round_data._hit_enemy(999)
	fight._sync_controls()
	var gold: int = fight.round_data.gold
	var items: Dictionary = fight.round_data.drops
	assert_eq(fight.get_node("%NoItems").text, "+%d gold" % gold)
	fight._play_again()
	load_story()
	beach = story.beach
	assert_same(story.field, beach)
	assert_eq(story.party.coins, gold)
	for item in items:
		assert_eq(story.party.item_count(item), 1)
	assert_eq(beach.target_count(), 6)
	beach.place_party(beach.ENTRY, beach.ENTRY + Vector2i.DOWN)
	beach.walk(Vector2i.UP)
	assert_same(story.field, story.forest)
	assert_eq(story.forest.cell, Vector2i(31, 116))
	load_story()
	story._enter_beach()
	assert_eq(story.beach.target_count(), 6)


func test_beach_boss_guard_rewards_and_outing_reset() -> void:
	take_job()
	story._enter_town()
	story._enter_wood()
	story._enter_beach()
	var beach = story.beach
	while beach.enemies.size() > 1:
		beach.remove_enemy(beach.enemies[0])
	story._start_battle(beach.enemies[0])
	assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
	story.battle.round_data._hit_enemy(999)
	story.battle._play_again()
	assert_has(beach.enemies, beach.boss)
	load_story()
	beach = story.beach
	assert_eq(beach.enemies.size(), 1)
	assert_has(beach.enemies, beach.boss)
	var shields: int = story.party.item_count(&"royal_carapace")
	story._start_battle(beach.boss, StoryBattleRound.Opening.PLAYER_FIRST)
	assert_true(await wait_until(func(): return story.mode == story.Mode.BATTLE, 3.0))
	var fight = story.battle
	assert_has(["Sand Crab", "Hermit Crab"], fight.active_title)
	var guard := "sand_crab" if fight.active_title == "Sand Crab" else "hermit_crab"
	var sprite: AnimatedSprite2D = fight.get_node("Enemy")
	assert_same(sprite.sprite_frames, load("res://assets/battlers/%s.tres" % guard))
	assert_eq(sprite.scale, Vector2(2, 2))
	assert_eq(fight.get_node("%Pips").target, StoryBattleRound.CRAB_HP)
	fight.round_data._hit_enemy(999)
	fight._after_bump()
	assert_eq(fight.active_title, "Giant Crab")
	assert_same(sprite.sprite_frames, preload("res://assets/battlers/giant_crab.tres"))
	assert_eq(sprite.scale, Vector2(2, 2))
	assert_eq(fight.round_data.health, beach.boss.health - 1)
	fight.round_data._hit_enemy(999)
	fight._play_again()
	load_story()
	assert_true(story.beach.enemies.is_empty())
	assert_eq(story.assignment, story.Assignment.ACTIVE)
	assert_eq(story.forest.target_count(), 6)
	assert_eq(story.party.item_count(&"royal_carapace"), shields + 1)
	story._return_from_beach()
	story._enter_town()
	story._enter_wood()
	story._enter_beach()
	assert_eq(story.beach.target_count(), 7)


func test_beach_mission_survives_town_and_pays_once_after_reporting() -> void:
	take_job(Missions.Job.BEACH)
	story._enter_town()
	story._enter_wood()
	assert_eq(story.get_node("Encounters").text, "SHELLBELL BEACH  /  SOUTH")
	assert_false(story.forest.on_assignment)
	story._enter_beach()
	story.beach.remove_enemy(story.beach.enemies[0])
	story._return_from_beach()
	story._enter_town()
	load_story()
	story._enter_wood()
	story._enter_beach()
	assert_eq(story.beach.target_count(), 6)
	for enemy in story.beach.enemies.duplicate():
		story.beach.remove_enemy(enemy)
	assert_true(story.beach.reveal_boss())
	await play_boss_intro(story.beach.boss, StoryBattleRound.Opening.PLAYER_FIRST)
	assert_eq(story.battle.round_data.boss_health, story.beach.boss.health - 1)
	story.battle.round_data._hit_enemy(999)
	story.battle.round_data._hit_enemy(999)
	story.battle._play_again()
	assert_eq(story.assignment, story.Assignment.REPORT)
	assert_eq(story.get_node("Encounters").text, "REPORT TO GUILDMASTER")
	assert_eq(story.party.item_count(&"royal_carapace"), 1)
	story._return_from_beach()
	story._enter_town()
	story._return_to_hall()
	load_story()
	story._read_board()
	var board = story.get_node("MissionBoard")
	var card = board.cards.get_child(story.daily_jobs.find(Missions.Job.BEACH))
	assert_eq(card.get_node("Reward").text, "500 gold")
	assert_eq(card.get_node("Status").text, "Ready to report")
	assert_false(card.accept.visible)
	board.close.pressed.emit()
	var before: int = story.party.coins
	story._meet_master()
	assert_eq(story.assignment, story.Assignment.COMPLETE)
	story._explore()
	story._read_board()
	assert_eq(card.get_node("Status").text, "Completed")
	assert_false(card.accept.visible)
	load_story()
	story._meet_master()
	assert_eq(story.party.coins, before + 500)


func test_full_item_collection_fits_bag_and_bench_after_reload() -> void:
	for item in StoryParty.ITEM_DATABASE:
		assert_true(story.party.add_item(item))
	story._save_checkpoint()
	load_story()
	var bag = story.get_node("BagMenu")
	bag.open_for(story.party)
	assert_eq(bag.items.size(), StoryParty.ITEM_DATABASE.size())
	var slots: GridContainer = bag.get_node("%Slots")
	assert_eq(slots.get_child_count() % slots.columns, 0)
	assert_between(slots.get_child_count() - bag.items.size(), 0, slots.columns - 1)
	await get_tree().process_frame
	assert_true(bag.get_node("Card").get_global_rect().encloses(slots.get_global_rect()))
	var last: int = bag.items.size() - 1
	slots.get_child(last).pressed.emit()
	assert_eq(bag.selected, bag.items[last])
	for item in story.party.held_items():
		story.party.move_to_display(item)
	bag.open_for(story.party, true)
	assert_eq(bag.items.size(), StoryParty.ITEM_DATABASE.size())
	bag.open_for(story.party)
	assert_eq(slots.get_child_count(), 25)
