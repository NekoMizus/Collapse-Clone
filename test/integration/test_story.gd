extends GutTest

const Story := preload("res://game/story/story.tscn")
const YuiCutIn := preload("res://game/story/battle/yui_cut_in.gd")
const StoicaCutIn := preload("res://game/story/battle/stoica_cut_in.gd")
const Shape := StoryBattleRound.Shape

var story
var forest


func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(896, 720)
	add_child_autofree(viewport)
	viewport.notify_mouse_entered()
	story = Story.instantiate()
	story.difficulty = StoryDifficulty.Mode.EASY
	viewport.add_child(story)
	forest = story.forest


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		story.get_viewport().push_input(event, true)


func finish_step() -> void:
	for tick in ceili(forest.STEP_TIME * 60):
		if forest.moving:
			forest._physics_process(1.0 / 60.0)


func advance_forest(seconds: float) -> void:
	for tick in ceili(seconds * 60):
		forest._physics_process(1.0 / 60.0)


func open_trail() -> void:
	for code: Key in [KEY_SPACE, KEY_ENTER, KEY_Z]:
		key(code)
		finish_step()
		key(code)


func touch_fern_slime() -> void:
	open_trail()
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	forest.place_party(fern.cell + Vector2i.DOWN, fern.cell + Vector2i.DOWN * 2)
	key(KEY_W)
	finish_step()


func finish_transition() -> void:
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)


func meet_fern_slime() -> void:
	touch_fern_slime()
	finish_transition()


func result_labels(grid: GridContainer) -> Array[String]:
	var captions: Array[String] = []
	for child in grid.get_children():
		if child is Label:
			captions.append(child.text)
	return captions


func test_music_holds_through_overlapping_effects_and_recovers_after_the_last_one() -> void:
	var mix := get_node("/root/MusicDucking")
	var music_bus := AudioServer.get_bus_index(&"Music")
	assert_eq(story.forest_music.bus, &"Music")
	mix._process(0.04) # Yui is already speaking.
	assert_lt(AudioServer.get_bus_volume_db(music_bus), -12.0)

	touch_fern_slime()
	var transition: AnimationPlayer = story.transition
	finish_transition()
	await transition.tree_exited
	await get_tree().process_frame # Allow the queued transition and its children to finish freeing.
	var battle = story.battle
	var music: AudioStreamPlayer = battle.get_node("BattleMusic")
	var playback := music.get_stream_playback()
	var slash: AudioStreamPlayer = battle.get_node("SlashSound")
	assert_eq(music.bus, &"Music")
	mix._process(1.0)
	assert_eq(AudioServer.get_bus_volume_db(music_bus), 0.0)

	battle._play_block_sound(battle.MISS_SOUND, 1.0)
	mix._process(0.04)
	var low := AudioServer.get_bus_volume_db(music_bus)
	assert_lt(low, -12.0)
	slash.play()
	battle.block_sound.stop()
	mix._process(0.4) # The overlapping slash keeps the music down.
	assert_eq(AudioServer.get_bus_volume_db(music_bus), low)
	slash.stop()
	mix._process(0.20)
	assert_eq(AudioServer.get_bus_volume_db(music_bus), low)

	battle._play_block_sound(battle.MISS_SOUND, 1.0)
	mix._process(0.02)
	battle.block_sound.stop()
	mix._process(0.20) # The new effect gets a fresh hold.
	assert_eq(AudioServer.get_bus_volume_db(music_bus), low)
	mix._process(0.15)
	assert_between(AudioServer.get_bus_volume_db(music_bus), low + 0.1, -0.1)
	mix._process(0.4)
	assert_eq(AudioServer.get_bus_volume_db(music_bus), 0.0)
	assert_same(music.get_stream_playback(), playback)


func test_encounter_shakes_then_swaps_under_white_and_unlocks_battle_after_reveal() -> void:
	touch_fern_slime()
	var effect: AnimationPlayer = story.transition
	effect.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var white: ColorRect = effect.get_node("Screen/White")
	var contested: Vector2i = forest.cell
	assert_eq(story.mode, story.Mode.ENCOUNTER)
	assert_null(story.battle)
	assert_true(effect.get_node("Rise").playing)
	assert_true(story.forest_music.stream_paused)
	effect.advance(0.18)
	assert_ne(story.position, Vector2.ZERO)
	assert_eq(white.color.a, 0.0)
	key(KEY_LEFT)
	key(KEY_ESCAPE)
	assert_eq(forest.cell, contested)
	assert_false(story.get_node("Controls").visible)
	forest.reached_enemy.emit(story.opponent, StoryBattleRound.Opening.AMBUSH)
	assert_same(story.transition, effect)

	effect.advance(0.22)
	assert_between(white.color.a, 0.01, 0.99)
	assert_true(story.get_node("Window").visible)
	effect.advance(0.23)
	assert_eq(white.color.a, 1.0)
	assert_eq(white.get_global_rect().size, Vector2(story.get_viewport().size))
	assert_eq(story.position, Vector2.ZERO)
	assert_false(story.get_node("Window").visible)
	var battle = story.battle
	assert_eq(battle.enemy_title, "Fern Slime")
	assert_false(battle.can_process())
	var music: AudioStreamPlayer = battle.get_node("BattleMusic")
	assert_true(music.playing)
	assert_false(music.stream_paused)
	var intro := music.get_stream_playback()
	await get_tree().process_frame
	effect.advance(0.18)
	assert_between(white.color.a, 0.01, 0.99)
	key(KEY_SPACE)
	click_button(battle.get_node("%Raise"))
	assert_eq(battle.round_data.bumps, 0)
	assert_eq(battle.round_data.elapsed, 0.0)
	effect.advance(0.21)
	assert_eq(white.color.a, 0.0)
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_true(story.forest_music.stream_paused)
	assert_true(battle.can_process())
	assert_same(music.get_stream_playback(), intro)
	key(KEY_SPACE)
	assert_eq(battle.round_data.bumps, 1)


func test_only_clicks_inside_the_map_continue_dialogue() -> void:
	var map: Rect2 = story.get_node("Window").get_global_rect()
	var label: Label = story.dialogue.line_label
	var revealed := label.visible_characters
	click_at(map.position - Vector2.RIGHT)
	click_at(map.position - Vector2.DOWN)
	click_at(map.end - Vector2.DOWN)
	click_at(map.end - Vector2.RIGHT)
	click_at(map.end + Vector2(-10, 40))
	assert_eq(label.visible_characters, revealed)
	assert_eq(story.line, 0)

	click_at(map.position)
	assert_eq(label.visible_ratio, 1.0)
	assert_eq(story.line, 0)
	click_at(label.get_global_rect().get_center())
	assert_eq(story.line, 1)
	assert_lt(label.visible_ratio, 1.0)
	click_button(story.get_node("Dialogue/Next"))
	assert_eq(label.visible_ratio, 1.0)
	assert_eq(story.line, 1)
	click_at(map.end - Vector2.ONE)
	assert_eq(story.line, 2)


func test_yui_voices_one_syllable_at_a_time_and_pauses_at_punctuation() -> void:
	var panel = story.dialogue
	var label: Label = panel.line_label
	var timer: Timer = panel.timer
	var voice: AudioStreamPlayer = story.get_node("Dialogue/Voice")
	assert_true(story.forest_music.playing)
	var opening_music: AudioStreamPlayback = story.forest_music.get_stream_playback()
	assert_eq(label.text.left(label.visible_characters), "Ku")
	assert_same(voice.stream, panel.voices[panel.CURIOUS][0])
	assert_true(voice.playing)
	timer.timeout.emit()
	assert_eq(label.text.left(label.visible_characters), "Kuro?")
	assert_same(voice.stream, panel.voices[panel.CURIOUS][1])
	assert_gt(timer.wait_time, voice.stream.get_length() + 0.15)
	timer.timeout.emit()
	assert_eq(label.text.left(label.visible_characters), "Kuro? I")

	# Finish this page with the button, then advance to the next with the keyboard.
	story.get_node("Dialogue/Next").pressed.emit()
	assert_eq(label.visible_ratio, 1.0)
	assert_eq(story.line, 0)
	assert_true(timer.is_stopped())
	assert_false(voice.playing)
	key(KEY_ENTER)
	assert_same(voice.stream, panel.voices[panel.BRIGHT][0])
	assert_same(story.forest_music.get_stream_playback(), opening_music)
	assert_eq(label.text.left(label.visible_characters), "There")
	# Follow the full natural reveal, including both halves of the longer words.
	var prefix := "There"
	for part in [" you", " are!", " You’ve", " got", " pine", " nee", "dles", " in", " your", " whisk", "ers."]:
		prefix += part
		timer.stop()
		timer.timeout.emit()
		assert_eq(label.text.left(label.visible_characters), prefix)
		assert_true(voice.playing)
	assert_true(timer.is_stopped())
	assert_eq(panel.get_node("Next").text, "Enter")
	key(KEY_SPACE)
	assert_eq(story.line, 2)
	key(KEY_Z)
	finish_step()
	key(KEY_Z)
	story._at_rocks()
	assert_same(voice.stream, panel.voices[panel.THOUGHTFUL][0])
	key(KEY_ENTER)
	assert_false(voice.playing)
	assert_true(timer.is_stopped())
	key(KEY_ENTER)
	assert_false(panel.visible)


func test_opening_locks_movement_then_cat_tracks_the_previous_tile_around_turns() -> void:
	assert_eq(story.get_node("Dialogue/Next").text, "Show line")
	assert_string_contains(story.get_node("Dialogue/Line").text, "Kuro")
	assert_eq(forest.cat.name, &"Kuro")
	assert_false(forest.map.has_node("Doorway"))
	var start: Vector2i = forest.cell
	key(KEY_LEFT)
	assert_eq(forest.cell, start)
	open_trail()
	assert_eq(story.mode, story.Mode.WALK)
	assert_false(story.dialogue.visible)
	assert_false(story.has_node("Journal"))
	key(KEY_ESCAPE)
	assert_true(story.get_node("Controls").visible)
	key(KEY_LEFT)
	assert_false(forest.moving)
	key(KEY_ESCAPE)
	assert_false(story.get_node("Controls").visible)
	assert_eq(forest.cat_cell, start)
	var turn: Vector2i = forest.cell
	key(KEY_D)
	key(KEY_W)
	assert_eq(forest.cell, turn + Vector2i.RIGHT, "Only one cardinal step is in flight")
	finish_step()
	assert_eq(forest.cat_cell, turn)
	key(KEY_DOWN)
	finish_step()
	assert_eq(forest.cat.position, forest._feet(turn + Vector2i.RIGHT))
	assert_eq(forest.player.position, forest._feet(turn + Vector2i.ONE))
	assert_eq(forest.cat.animation, &"idle_right")


func test_walk_pace_tracks_the_slowest_recruit_as_the_party_changes() -> void:
	open_trail()
	story.party.skills_for(StoryParty.Character.YUI).earn(&"speed", 30) # Speed 3.
	assert_walk_timing(KEY_RIGHT, 0.17 / (1.0 + 1.0 / 11.0))

	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	story.party.take_damage(riku, story.party.member_hp(riku))
	assert_walk_timing(KEY_DOWN, 0.17)

	story.party.skills_for(riku).earn(&"speed", 10) # Speed 2.
	assert_walk_timing(KEY_LEFT, 0.17 / 1.05)


func test_overworld_meter_counts_only_successful_exploration_steps() -> void:
	open_trail()
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	for enemy in forest.enemies.duplicate():
		forest.remove_enemy(enemy)
	for step in 49:
		key(KEY_RIGHT if step % 2 == 0 else KEY_LEFT)
		finish_step()
	assert_eq(story.party.special_charge(yui), 0)
	forest.place_party(Vector2i(31, 2), Vector2i(31, 3))
	key(KEY_UP)
	assert_eq(story.mode, story.Mode.WALK)
	key(KEY_X)
	assert_eq(story.mode, story.Mode.MESSAGE)
	assert_eq(story.party.special_charge(yui), 0)
	story._explore()
	key(KEY_DOWN)
	finish_step()
	assert_eq(story.party.special_charge(yui), 1)
	assert_eq(story.party.special_charge(riku), 1)


func assert_walk_timing(code: Key, seconds: float) -> void:
	var player_start: Vector2 = forest.player.position
	var cat_start: Vector2 = forest.cat.position
	key(code)
	assert_true(forest.moving)
	var player_end: Vector2 = forest._feet(forest.cell)
	forest._physics_process(seconds * 0.5)
	assert_eq(forest.player.position, player_start.lerp(player_end, 0.5))
	assert_eq(forest.cat.position, cat_start.lerp(player_start, 0.5))
	forest._physics_process(seconds * 0.5)
	assert_false(forest.moving)
	assert_eq(forest.player.position, player_end)
	assert_eq(forest.cat.position, player_start)


func test_first_boulder_gives_gelatin_once_even_after_reloading() -> void:
	open_trail()
	for step in 6:
		key(KEY_DOWN)
		finish_step()
	assert_eq(forest.cell, Vector2i(25, 86))
	assert_eq(story.party.item_count(&"gelatin"), 0)
	key(KEY_DOWN)
	assert_eq(forest.cell, Vector2i(25, 86))
	assert_eq(story.party.item_count(&"gelatin"), 0)
	forest.facing = Vector2i.UP
	key(KEY_X)
	assert_false(forest.gelatin_found)
	forest.facing = Vector2i.DOWN
	key(KEY_X)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.mode, story.Mode.MESSAGE)
	assert_string_contains(story.dialogue.line_label.text, "I found Gelatin")
	var center: Vector2 = story.get_node("Window").get_global_rect().get_center()
	click_at(center)
	assert_eq(story.mode, story.Mode.MESSAGE)
	click_at(center)
	assert_true(forest.exploring)
	var saved: Dictionary = forest.snapshot()
	forest.restore({})
	assert_false(forest.gelatin_found)
	forest.restore(saved)
	key(KEY_X)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.mode, story.Mode.WALK)


func test_every_slime_is_reachable_and_the_boulders_seal_the_north_pass() -> void:
	assert_eq(forest.ground.get_used_rect(), Rect2i(0, 0, 100, 120))
	assert_eq(forest.target_count(), 3)
	var reachable := {Vector2i(forest.cell): true}
	var todo: Array[Vector2i] = [forest.cell]
	while not todo.is_empty():
		var current: Vector2i = todo.pop_back()
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := current + dir
			if forest.can_enter(next) and not reachable.has(next):
				reachable[next] = true
				todo.append(next)
	for enemy: OverworldMonster in forest.enemies:
		assert_has(reachable, enemy.cell)
	for lane in range(-1, 2):
		assert_false(forest.can_enter(Vector2i(31 + lane, 1)))
		assert_false(reachable.has(Vector2i(31 + lane, 0)))
		assert_false(reachable.has(Vector2i(31 + lane, 119)))
		assert_false(reachable.has(Vector2i(99, 35 + lane)))
	assert_has(reachable, Vector2i(31, 2))
	open_trail()
	forest.place_party(Vector2i(31, 2), Vector2i(31, 3))
	key(KEY_UP)
	assert_eq(story.mode, story.Mode.WALK)
	key(KEY_X)
	assert_eq(story.mode, story.Mode.MESSAGE)
	assert_eq(forest.cell, Vector2i(31, 2))
	key(KEY_ENTER)
	key(KEY_ENTER)
	assert_true(forest.exploring)


func test_overlap_launches_the_matching_battle_and_victory_removes_only_that_slime() -> void:
	meet_fern_slime()
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_not_null(story.battle)
	var battle = story.battle
	battle.round_data._rng.seed = 42
	assert_eq(battle.enemy_title, "Fern Slime")
	assert_eq(battle.round_data.health, 47)
	assert_eq(battle.round_data.max_health, 48)
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "Yui strikes first")
	battle._raise_row()
	battle.board._process(1.0)
	var round_data: StoryBattleRound = battle.round_data
	round_data.cells.fill(0)
	var shapes := [Shape.SQUARE, Shape.SPADE, Shape.DIAMOND, Shape.CLUB, Shape.HEART]
	for i in 48:
		round_data.cells[-1 - i] = StoryBattleRound.shaped_block(StoryParty.Character.YUI, shapes[i % shapes.size()])
	await get_tree().process_frame
	click_at(battle.board.get_global_rect().end - Vector2(16, 16))
	assert_eq(round_data.health, 0)
	assert_true(battle.get_node("%Overlay").visible)
	assert_eq(battle.get_node("Stats/Sheet").levels[&"attack"].text, "2")
	assert_eq(battle.get_node("Stats/Sheet").progress[&"attack"].text, "0 / 20")
	assert_eq(battle.get_node("Stats/Sheet").progress[&"hp"].text, "9 / 10")
	assert_string_contains(battle.pop.text, "♠+10")
	assert_string_contains(battle.pop.text, "♥+9")
	assert_string_contains(battle.pop.text, "♦ Lv. 2")
	assert_eq(battle.get_node("%TotalXP").text, "+38 XP")
	assert_eq(result_labels(battle.get_node("%Skills")), [
		"Member", "♠ Attack", "♦ Speed", "♣ Defence", "♥ HP",
		"Yui", "+10", "+10", "+9", "+9",
	])
	assert_eq(result_labels(battle.get_node("%Items")), ["Gelatin", "×1"])
	assert_true(battle.get_node("%PlayAgain").has_focus())
	assert_eq(battle.get_node("%PlayAgain").text, "Click to continue")
	assert_false(battle.get_node("Toolbar").visible)
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_false(forest.exploring)
	await get_tree().process_frame
	click_at(Vector2(30, 30))
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_true(forest.exploring)
	assert_false(battle.get_node("BattleMusic").playing)
	assert_true(story.forest_music.playing)
	assert_false(story.forest_music.stream_paused)
	assert_eq(forest.target_count(), 2)
	assert_eq(story.party.member_hp(StoryParty.Character.YUI), 9)
	assert_false(forest.paths.is_point_solid(forest.cell))
	assert_eq(story.mode, story.Mode.WALK)


func test_results_show_all_wolf_drops_and_wait_for_a_click_on_the_card() -> void:
	open_trail()
	var enemy: OverworldMonster = forest.map.get_node("GreenSlime")
	enemy.encounter = preload("res://game/story/battle/encounters/alpha_encounter.tres")
	story._start_battle(enemy)
	finish_transition()
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	for item in battle.settings.extra_drop_percent:
		battle.settings.extra_drop_percent[item] = 100
	battle._rng.seed = 42
	battle._hit_enemy(battle.health)
	scene._sync_controls()
	await get_tree().process_frame
	var items: GridContainer = scene.get_node("%Items")
	var whiskers := battle.drops[&"silver_whisker"]
	assert_gt(whiskers, 1)
	assert_eq(result_labels(items), ["White Wolf Pelt", "×1", "Frostfang", "×1",
			"Silver Whisker", "×%d" % whiskers, "Alphafang", "×1"])
	assert_true(scene.overlay.get_global_rect().encloses(scene.get_node("Overlay/Note").get_global_rect()))
	assert_false(items.get_global_rect().intersects(scene.get_node("%PlayAgain").get_global_rect()))
	click_at(items.get_global_rect().get_center())
	assert_eq(story.mode, story.Mode.WALK)
	for item in battle.drops:
		assert_eq(story.party.item_count(item), battle.drops[item])


func test_defeat_keeps_skill_gains_across_clears_without_awarding_items() -> void:
	meet_fern_slime()
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	var tile := Vector2i(battle.settings.grid_x - 1, battle.settings.grid_y - 1)
	for member in [StoryParty.Character.YUI, StoryParty.Character.RIKU, StoryParty.Character.YUI]:
		battle.cells.fill(0)
		for i in 3:
			battle.cells[-1 - i] = StoryBattleRound.shaped_block(member, Shape.SPADE)
		battle.clear_at(tile)
	battle.cells[0] = StoryParty.Character.YUI
	scene._raise_row()
	assert_eq(scene.get_node("%TotalXP").text, "+9 XP")
	assert_eq(result_labels(scene.get_node("%Skills")).slice(5), [
		"Yui", "+6", "–", "–", "–",
		"Kuro", "+3", "–", "–", "–",
	])
	assert_true(scene.get_node("%NoItems").is_visible_in_tree())
	assert_false(scene.get_node("%Items").visible)
	key(KEY_ENTER)
	assert_eq(story.mode, story.Mode.WALK)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_eq(story.party.skills_for(StoryParty.Character.YUI).experience(&"attack"), 6)


func test_distant_slimes_roam_and_hold_their_position_during_dialogue_and_help() -> void:
	# A nearby encounter would freeze the forest during the roaming check.
	forest.remove_enemy(forest.map.get_node("GreenSlime"))
	var dew: OverworldMonster = forest.map.get_node("BlueSlime")
	var ember: OverworldMonster = forest.map.get_node("RedSlime")
	advance_forest(2.0)
	for enemy in [dew, ember]:
		assert_eq(enemy.position, forest._feet(enemy.home))
	open_trail()
	advance_forest(1.1)
	for enemy in [dew, ember]:
		assert_ne(enemy.position, forest._feet(enemy.home))
		assert_true(forest.can_enter(enemy.destination))
		assert_eq(enemy.home.distance_squared_to(enemy.destination), 1)
	key(KEY_ESCAPE)
	var paused := dew.position
	advance_forest(2.0)
	assert_eq(dew.position, paused)
	key(KEY_ESCAPE)
	for tick in 120:
		forest._physics_process(1.0 / 60.0)
		if dew.position != paused:
			break
	assert_ne(dew.position, paused)


func test_standing_monster_only_chases_when_pursuit_is_enabled() -> void:
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	fern.movement = OverworldMonster.Movement.STAND_STILL
	fern.pursues = false
	var target := fern.home + Vector2i.DOWN
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, fern.home)
	assert_eq(fern.facing, Vector2i.DOWN)
	fern.pursues = true
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, target)


func test_turning_rotates_all_four_sight_ranges() -> void:
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	fern.movement = OverworldMonster.Movement.TURN_IN_PLACE
	assert_eq(fern.sight_toward(Vector2i.UP), 1)
	assert_eq(fern.sight_toward(Vector2i.DOWN), 2)
	# A target two steps behind is outside the rear range.
	fern.advance(1.0, fern.home + Vector2i.UP * 2, forest.paths, true)
	assert_eq(fern.cell, fern.home)
	assert_eq(fern.animation, &"idle_left")
	assert_eq(fern.sight_toward(Vector2i.RIGHT), 1)
	assert_eq(fern.sight_toward(Vector2i.UP), 2)
	fern.vision_right = 0
	fern.vision_front = 50
	fern.vision_back = 100
	assert_eq(fern.sight_toward(Vector2i.UP), 0)
	assert_eq(fern.sight_toward(Vector2i.LEFT), 1)
	assert_eq(fern.sight_toward(Vector2i.RIGHT), 2)
	assert_eq(fern.sight_toward(Vector2i.DOWN), 2)
	fern.vision_left = 0
	assert_eq(fern.sight_toward(Vector2i.DOWN), 0)


func test_patrol_waits_for_a_blocked_tile_and_resumes_after_loading() -> void:
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	fern.movement = OverworldMonster.Movement.PATROL
	fern.patrol_offsets = [Vector2i.DOWN, Vector2i.ZERO]
	fern.pursues = false
	var target := fern.home + Vector2i.RIGHT
	var waypoint := fern.home + Vector2i.DOWN
	forest.paths.set_point_solid(waypoint)
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, fern.home)
	forest.paths.set_point_solid(waypoint, false)
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, waypoint)
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, fern.home)
	var saved: Dictionary = forest.snapshot()
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, waypoint)
	forest.restore(saved)
	assert_eq(fern.cell, fern.home)
	assert_eq(fern.patrol_index, 1)
	assert_eq(fern.facing, Vector2i.UP)
	assert_eq(fern.animation, &"idle_up")
	fern.advance(1.0, target, forest.paths, true)
	assert_eq(fern.cell, waypoint)
	saved.enemies[fern.name] = fern.home
	forest.restore(saved)
	assert_eq(fern.cell, fern.home)
	assert_eq(fern.patrol_index, 0)


func test_attack_sets_sight_in_walkable_steps_and_caps_at_six() -> void:
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	var dew: OverworldMonster = forest.map.get_node("BlueSlime")
	var ember: OverworldMonster = forest.map.get_node("RedSlime")
	assert_eq(fern.detection_range(), 2)
	assert_eq(dew.detection_range(), 2)
	assert_eq(ember.detection_range(), 2)
	ember.encounter = ember.encounter.duplicate()
	var ranges := {9: 2, 10: 3, 19: 3, 20: 4, 29: 4, 30: 5, 39: 5, 40: 6, 99: 6}
	for level: int in ranges:
		ember.encounter.enemy_stats[StorySkills.ATTACK] = level
		assert_eq(ember.detection_range(), ranges[level], "Attack %d" % level)

	var paths := AStarGrid2D.new()
	paths.region = forest.paths.region
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.update()
	fern._choose_step(fern.cell + Vector2i.RIGHT * 3, paths, true)
	assert_gt(fern._rest, 0.0)
	var target := fern.cell + Vector2i.RIGHT * 2
	fern._choose_step(target, paths, true)
	assert_eq(fern._rest, 0.0)
	paths.set_point_solid(fern.cell + Vector2i.RIGHT)
	fern._choose_step(target, paths, true)
	assert_gt(fern._rest, 0.0)


func test_screen_margin_limits_chases_even_at_high_attack() -> void:
	var ember: OverworldMonster = forest.map.get_node("RedSlime")
	ember.encounter = ember.encounter.duplicate()
	ember.encounter.enemy_stats[StorySkills.ATTACK] = 40
	forest.place_party(ember.cell + Vector2i.DOWN * 4, ember.cell + Vector2i.DOWN * 5)
	forest.exploring = true
	ember._rest = 0.0
	forest._physics_process(0.01)
	assert_gt(ember._rest, 0.0)
	forest.place_party(Vector2i(31, 115), Vector2i(31, 116))
	var area: Rect2 = forest._chase_area()
	assert_eq(area.end.y, 1920.0 - 3 * 16)
	assert_eq(area.end.y, forest._feet(Vector2i(31, 116)).y)
	assert_false(area.has_point(forest._feet(Vector2i(31, 117))))


func test_speed_stat_changes_how_far_a_slime_chases_in_the_same_time() -> void:
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	var dew: OverworldMonster = forest.map.get_node("BlueSlime")
	fern._rest = 0.0
	dew._rest = 0.0
	fern.advance(0.15, fern.cell + Vector2i.DOWN, forest.paths, true)
	dew.advance(0.15, dew.cell + Vector2i.DOWN, forest.paths, true)
	var tile_size: float = forest.paths.cell_size.x
	assert_almost_eq(fern.position.distance_to(forest._feet(fern.home)), tile_size * 0.5, 0.001)
	assert_almost_eq(dew.position.distance_to(forest._feet(dew.home)), tile_size * 0.5 * (1.0 + 1.0 / 11.0), 0.001)


func test_dew_chases_and_hits_a_stationary_party_from_behind() -> void:
	open_trail()
	var dew: OverworldMonster = forest.map.get_node("BlueSlime")
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	var stoica := StoryParty.Character.STOICA
	story.party.unlock(riku)
	story.party.unlock(stoica)
	story.party.take_damage(riku, 3)
	story.party.take_damage(stoica, 10)
	forest.facing = Vector2i.LEFT
	forest.paths.set_point_solid(dew.cell, false)
	dew.spawn(dew.home, forest.paths)
	forest.place_party(dew.home + 2 * Vector2i.LEFT, dew.home + Vector2i.LEFT)
	for tick in 180:
		forest._physics_process(1.0 / 60.0)
		if not forest.can_enter(dew.destination) or not forest.exploring:
			break
	assert_true(forest.can_enter(dew.destination))
	assert_eq(story.opponent, dew)
	assert_eq(dew.animation, &"walk_left")
	finish_transition()
	var battle = story.battle
	assert_eq(battle.round_data.health, 60)
	assert_eq(story.party.member_hp(yui), 9)
	assert_eq(story.party.member_hp(riku), 6)
	assert_eq(story.party.member_hp(stoica), 0)
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "Ambushed")
	battle.get_node("%Restart").pressed.emit()
	assert_eq(story.party.member_hp(yui), 9)
	assert_eq(story.party.member_hp(riku), 6)
	battle.round_data._rng.seed = 3 # The party wins against Dew's three Speed.
	battle.get_node("%Escape").pressed.emit()
	assert_eq(story.mode, story.Mode.WALK)
	assert_false(forest.paths.is_point_solid(forest.cell))
	assert_eq(forest.cell.distance_squared_to(forest.cat_cell), 1)
	advance_forest(0.5)
	assert_eq(story.mode, story.Mode.WALK)


func test_side_contact_starts_an_even_battle() -> void:
	open_trail()
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	forest.facing = Vector2i.RIGHT
	forest.place_party(fern.cell + Vector2i.DOWN, fern.cell + Vector2i.DOWN * 2)
	advance_forest(1.5)
	finish_transition()
	assert_eq(story.battle.round_data.opening, StoryBattleRound.Opening.NEUTRAL)
	assert_eq(story.battle.round_data.health, 48)
	assert_eq(story.party.member_hp(StoryParty.Character.YUI), 10)


func test_turning_into_an_approaching_monster_can_win_on_contact() -> void:
	open_trail()
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	fern.health = 1
	forest.facing = Vector2i.DOWN
	forest.place_party(fern.cell + Vector2i.DOWN, fern.cell + Vector2i.DOWN * 2)
	for tick in 60:
		forest._physics_process(1.0 / 60.0)
		if fern.destination == forest.cell:
			break
	key(KEY_UP)
	finish_step()
	finish_transition()
	var battle = story.battle
	assert_eq(battle.round_data.state, ClassicRound.State.WON)
	assert_eq(battle.round_data.health, 0)
	assert_eq(battle.round_data.earned_xp, 0)
	assert_eq(battle.get_node("%TotalXP").text, "+0 XP")
	assert_false(battle.get_node("%Skills").visible)
	key(KEY_ENTER)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(forest.target_count(), 2)
	assert_false(forest.paths.is_point_solid(forest.cell))
	assert_false(forest.paths.is_point_solid(forest.cat_cell))


func test_lethal_ambush_opens_defeat_and_allows_a_safe_return() -> void:
	open_trail()
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	var yui := StoryParty.Character.YUI
	story.party.take_damage(yui, 9)
	forest.facing = Vector2i.DOWN
	forest.place_party(fern.cell + Vector2i.DOWN, fern.cell)
	advance_forest(1.5)
	finish_transition()
	assert_eq(story.party.member_hp(yui), 0)
	assert_eq(story.battle.round_data.state, ClassicRound.State.LOST)
	assert_string_contains(story.battle.get_node("%ModalBody").text, "ran out of HP")
	story.battle.get_node("%PlayAgain").pressed.emit()
	assert_eq(story.party.member_hp(yui), 10)
	assert_false(forest.paths.is_point_solid(forest.cell))
	assert_eq(forest.cell.distance_squared_to(forest.cat_cell), 1)
	advance_forest(0.5)
	assert_eq(story.mode, story.Mode.WALK)


func meet_ember() -> void:
	open_trail()
	story._start_battle(forest.map.get_node("RedSlime"))
	finish_transition()


func test_ember_victory_preserves_rewards_and_plays_the_rescue_in_order() -> void:
	meet_ember()
	var battle = story.battle
	var round_data: StoryBattleRound = battle.round_data
	round_data.cells.fill(StoryBattleRound.shaped_block(StoryParty.Character.YUI, Shape.SPADE))
	battle._on_clear(round_data.clear_at(Vector2i.ZERO), Vector2i.ZERO)
	assert_eq(round_data.state, ClassicRound.State.WON)
	assert_true(battle.get_node("Overlay/Note").is_visible_in_tree())
	assert_eq(battle.get_node("%TotalXP").text, "+%d XP" % round_data.earned_xp)
	assert_eq(result_labels(battle.get_node("%Items")), ["Gelatin", "×1"])
	assert_eq(story.mode, story.Mode.BATTLE)
	await get_tree().process_frame
	click_button(battle.get_node("%PlayAgain"))
	assert_eq(story.mode, story.Mode.RESCUE)
	assert_false(forest.exploring)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_gt(story.party.skills_for(StoryParty.Character.YUI).level(&"attack"), 1)
	var scene = story.get_node("Rescue")
	scene.timeline.custom_step(1.5)
	assert_eq(scene.stage.get_node("Yui").frame, 5)
	assert_true(scene.stage.get_node("Slime").visible)
	assert_lt(scene.stoica.position.x, 0.0)
	key(KEY_ENTER)
	key(KEY_I)
	assert_eq(story.mode, story.Mode.RESCUE)
	scene.timeline.custom_step(1.7)
	assert_true(scene.get_node("Cast").playing)
	assert_true(scene.pose.visible)
	assert_false(scene.heart.visible)
	scene.timeline.custom_step(0.7)
	assert_true(scene.get_node("Blast").playing)
	assert_false(scene.stage.get_node("Slime").visible)
	scene.timeline.custom_step(0.8)
	assert_eq(scene.pose.frame, 17, "Stoica doubles over after the spell.")
	scene.timeline.custom_step(1.4)
	assert_true(scene.pose.frame in [18, 19])
	assert_false(scene.stoica.visible)
	var yui: Sprite2D = scene.stage.get_node("Yui")
	scene.timeline.custom_step(1.2)
	assert_eq(scene.pose.frame, 21, "Stoica walks down beside Yui's feet.")
	var approach: Vector2 = scene.pose.position
	assert_gt(approach.x, yui.position.x)
	scene.timeline.custom_step(0.65)
	assert_eq(scene.pose.frame, 11)
	assert_gt(scene.pose.position.y, approach.y)
	assert_lt(scene.pose.position.x, approach.x)
	assert_gt(scene.pose.position.x, yui.position.x)
	scene.timeline.custom_step(0.75)
	assert_eq(scene.pose.frame, 13)
	# The two lip pixels in the 24 × 20 cells must touch vertically.
	var stoica_lips: Vector2 = scene.pose.position + scene.pose.get_rect().position + Vector2(4, 13)
	var yui_lips := yui.position + yui.get_rect().position + Vector2(11, 10)
	assert_eq(stoica_lips + Vector2.DOWN, yui_lips)
	assert_true(scene.heart.visible)
	assert_true(scene.get_node("Screen").visible)
	var panel = scene.get_node("Dialogue")
	assert_false(panel.visible)
	scene.timeline.custom_step(2.0)
	assert_false(scene.get_node("Screen").visible)
	assert_true(panel.visible)
	assert_eq(panel.scene_file_path, story.dialogue.scene_file_path)
	assert_eq(panel.get_node("Speaker").text, "KURO")
	assert_same(panel.get_node("Portrait").texture, forest.cat.sprite_frames.get_frame_texture(&"idle_down", 0))
	assert_eq(panel.line_label.text, "(About time you showed up.)")
	assert_lt(panel.line_label.visible_ratio, 1.0)
	assert_true(panel.voice.playing)
	assert_same(panel.voice.stream, panel.MEOW)
	assert_eq(panel.voice.bus, &"SFX")
	assert_false(panel.voice.stream.loop)
	var meow = panel.voice.get_stream_playback()
	panel.timer.timeout.emit()
	assert_same(panel.voice.get_stream_playback(), meow)
	click_button(panel.get_node("Next"))
	assert_false(panel.voice.playing)
	assert_eq(panel.line_label.visible_ratio, 1.0)
	assert_false(story.rescue_seen)
	key(KEY_SPACE)
	assert_true(story.rescue_seen)


func test_ember_overflow_skips_the_retreat() -> void:
	meet_ember()
	var battle = story.battle
	battle.round_data.cells[0] = StoryParty.Character.YUI
	battle._raise_row()
	assert_eq(battle.round_data.state, ClassicRound.State.LOST)
	assert_false(battle.round_data.party_defeated)
	assert_false(battle.get_node("%ModalBody").visible)
	assert_true(battle.get_node("%NoItems").is_visible_in_tree())
	key(KEY_SPACE)
	assert_eq(story.mode, story.Mode.RESCUE)
	assert_eq(story.party.item_count(&"gelatin"), 0)


func test_ember_lethal_ambush_also_triggers_the_rescue() -> void:
	open_trail()
	story.party.take_damage(StoryParty.Character.YUI, 9)
	story._start_battle(forest.map.get_node("RedSlime"), StoryBattleRound.Opening.AMBUSH)
	finish_transition()
	assert_true(story.battle.round_data.party_defeated)
	assert_true(story.battle.overlay.visible)
	key(KEY_ENTER)
	assert_eq(story.mode, story.Mode.RESCUE)
	assert_eq(story.party.item_count(&"gelatin"), 0)


func test_ember_escape_only_triggers_the_rescue_when_the_fight_ends() -> void:
	meet_ember()
	story.battle.round_data._rng.seed = 0
	story.battle._leave_game()
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_false(story.battle.overlay.visible)
	story.battle.round_data._rng.seed = 2
	story.battle._leave_game()
	assert_eq(story.mode, story.Mode.RESCUE)
	assert_eq(story.party.item_count(&"gelatin"), 0)


func test_each_forest_slime_adds_one_guaranteed_gelatin_to_the_bag() -> void:
	open_trail()
	var victories := 0
	for slime: OverworldMonster in forest.enemies.duplicate():
		if not slime.assignment_target:
			continue
		story._start_battle(slime)
		finish_transition()
		var round_data: StoryBattleRound = story.battle.round_data
		assert_eq(round_data.settings.drop_chance_percent, 100, slime.title)
		round_data.cells.fill(StoryParty.Character.PATRICIA)
		round_data.clear_at(Vector2i.ZERO)
		assert_eq(round_data.state, ClassicRound.State.WON)
		story.battle.get_node("%PlayAgain").pressed.emit()
		victories += 1
		assert_eq(story.party.item_count(&"gelatin"), victories, slime.title)
		await get_tree().process_frame


func test_loss_and_retreat_restore_a_safe_tile_and_allow_a_fresh_encounter() -> void:
	meet_fern_slime()
	var contested: Vector2i = forest.cell
	var safe: Vector2i = forest.cat_cell
	var battle = story.battle
	var yui := StoryParty.Character.YUI
	battle.round_data._rng.seed = 42
	var hp_label: Label = battle.get_node("Stats").portraits[yui].get_node("Hearts")
	assert_eq(hp_label.text, "♥ 10")
	battle._process(battle.round_data.row_seconds)
	assert_eq(battle.round_data.member_hp(yui), 9)
	assert_eq(hp_label.text, "♥ 9")
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "hits Yui")
	for i in 9:
		battle._raise_row()
	assert_eq(battle.round_data.state, ClassicRound.State.LOST)
	assert_string_contains(battle.get_node("%ModalBody").text, "ran out of HP")
	battle.get_node("%PlayAgain").pressed.emit()
	assert_eq(forest.cell, safe)
	assert_true(forest.paths.is_point_solid(contested))
	assert_eq(story.party.item_count(&"gelatin"), 0)
	await get_tree().process_frame
	key(KEY_UP)
	finish_step()
	finish_transition()
	assert_eq(story.battle.round_data.health, 47)
	assert_eq(story.battle.round_data.member_hp(yui), 10)
	story.battle.round_data._rng.seed = 0 # Enemy wins the Speed tie.
	story.battle.get_node("%Escape").pressed.emit()
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_eq(story.battle.get_node("Stats").portraits[yui].get_node("Hearts").text, "♥ 9")
	assert_eq(story.battle.get_node("Stats/PartyStatus").text, "Escape failed. Yui lost 1 HP.")
	story.battle.round_data._rng.seed = 2 # Party wins the next roll.
	story.battle.get_node("%Escape").pressed.emit()
	assert_eq(story.mode, story.Mode.WALK)
	assert_eq(story.party.member_hp(yui), 9)
	assert_eq(forest.cell, safe)
	assert_eq(forest.target_count(), 3)
	assert_eq(story.party.item_count(&"gelatin"), 0)


func test_skill_experience_survives_retry_and_carries_into_another_slime() -> void:
	meet_fern_slime()
	var first = story.battle
	first.round_data._rng.seed = 42
	var yui: StorySkills = story.party.skills_for(StoryParty.Character.YUI)
	var tile := Vector2i(11, 15)
	first.round_data.cells.fill(0)
	for i in 16:
		first.round_data.cells[-1 - i] = StoryBattleRound.shaped_block(StoryParty.Character.YUI, Shape.SPADE)
	first.round_data.clear_at(tile)
	first._raise_row()
	assert_eq(first.round_data.member_hp(StoryParty.Character.YUI), 9)
	var level_after_win := yui.level(&"attack")
	var xp_after_win := yui.experience(&"attack")
	first.get_node("%Restart").pressed.emit()
	assert_same(first.round_data.party, story.party)
	assert_eq(first.round_data.member_hp(StoryParty.Character.YUI), 9)
	assert_eq(yui.level(&"attack"), level_after_win)
	assert_eq(yui.experience(&"attack"), xp_after_win)
	first.round_data._rng.seed = 2
	first.get_node("%Escape").pressed.emit()
	await get_tree().process_frame
	story._start_battle(forest.map.get_node("BlueSlime"))
	finish_transition()
	var dew: StoryBattleRound = story.battle.round_data
	assert_eq(dew.member_hp(StoryParty.Character.YUI), 9)
	assert_eq(dew.party.special_charge(StoryParty.Character.YUI), 19)
	assert_eq(dew.enemy_level(&"attack"), 2)
	assert_eq(dew.enemy_level(&"speed"), 3)
	assert_same(dew.party.skills_for(StoryParty.Character.YUI), yui)
	dew.cells.fill(0)
	for i in 3:
		dew.cells[-1 - i] = StoryBattleRound.shaped_block(StoryParty.Character.YUI, Shape.SPADE)
	dew.clear_at(tile)
	assert_eq(dew.last_xp, 6)
	assert_eq(yui.experience(&"attack"), xp_after_win + 6)


func test_last_hp_lost_while_escaping_opens_the_defeat_screen() -> void:
	meet_fern_slime()
	var battle = story.battle
	var yui := StoryParty.Character.YUI
	story.party.take_damage(yui, 9)
	battle.get_node("%Pause").pressed.emit()
	battle.round_data._rng.seed = 0
	battle.get_node("%Escape").pressed.emit()
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_true(battle.get_node("%Overlay").visible)
	assert_string_contains(battle.get_node("%ModalBody").text, "ran out of HP")
	assert_eq(story.party.member_hp(yui), 0)
	var damage: Label = battle.get_node("Stats").portraits[yui].get_node("Center/Hit/Damage")
	assert_true(damage.is_visible_in_tree())
	assert_eq(damage.text, "−1")
	click_at(Vector2(30, 30))
	assert_eq(story.mode, story.Mode.BATTLE, "Ignore clicks before the defeat card fades in.")
	battle.defeat_fade.custom_step(1.0)
	click_at(Vector2(30, 30))
	assert_eq(story.mode, story.Mode.WALK)
	assert_eq(story.party.member_hp(yui), 10)


func test_portrait_grid_and_enemy_hover_show_stats_and_preview_uses_board_art() -> void:
	meet_fern_slime()
	var battle = story.battle
	var stats = battle.get_node("Stats")
	var party: StoryParty = story.party
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	assert_eq(stats.portraits.size(), 1)
	assert_false(stats.portraits.has(riku))
	assert_eq(stats.get_node("Roster").get_child_count(), 1)
	assert_eq(stats.get_node("Sheet/Subject").text, "Yui")
	assert_eq(stats.get_node("Sheet").levels.size(), 4)
	for kind in StoryParty.ROSTER:
		var normal: Texture2D = battle.board.block_texture(kind)
		var lit: Texture2D = battle.board.block_texture(kind, true)
		if kind == yui:
			assert_same(normal, battle.board.NORMAL[kind - 1])
			assert_same(lit, battle.board.HOVER[kind - 1])
		else:
			assert_eq((normal as AtlasTexture).region, Rect2((kind - 1) * 32, 0, 32, 32))
			assert_eq((lit as AtlasTexture).region, Rect2((kind - 1) * 32, 32, 32, 32))
		for shape: Shape in [Shape.SPADE, Shape.DIAMOND, Shape.CLUB, Shape.HEART]:
			var block := StoryBattleRound.shaped_block(kind, shape)
			var column := (shape - 1) * 4 + kind - 1
			for hover: bool in [false, true]:
				var suited: AtlasTexture = battle.board.block_texture(block, hover)
				var row := (2 if kind == yui else 0) + int(hover)
				assert_eq(suited.region, Rect2(column * 32, row * 32, 32, 32))
	for i in battle.round_data.incoming.size():
		assert_same(battle.next_faces[i].texture, battle.board.block_texture(battle.round_data.incoming[i]))
	await get_tree().process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = battle.get_node("Enemy").global_position
	battle.get_viewport().push_input(motion, true)
	assert_eq(stats.get_node("Sheet/Subject").text, "Fern Slime")
	assert_eq(stats.get_node("Sheet").progress_heading.text, "XP per block")
	party.unlock(riku)
	assert_same(battle.board.block_texture(riku), battle.board.NORMAL[riku - 1])
	assert_eq(stats.portraits.size(), 2)
	await get_tree().process_frame
	motion.position = stats.portraits[riku].get_global_rect().get_center()
	battle.get_viewport().push_input(motion, true)
	assert_eq(stats.get_node("Sheet/Subject").text, "Riku")
	stats.portraits[riku].grab_focus()
	assert_eq(stats.get_node("Sheet/Role").text, "PARTY MEMBER")


func test_swiping_the_unobstructed_map_takes_one_grid_step() -> void:
	open_trail()
	var start: Vector2i = forest.cell
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = Vector2(400, 390) if pressed else Vector2(440, 390)
		event.global_position = event.position
		story.get_viewport().push_input(event, true)
	finish_step()
	assert_eq(forest.cell, start + Vector2i.RIGHT)
	assert_false(story.dialogue.visible)


func clear_three_blocks(battle, seed_value: int) -> void:
	var data: StoryBattleRound = battle.round_data
	data.cells.fill(0)
	for i in 3:
		data.cells[-1 - i] = StoryParty.Character.YUI
	data._rng.seed = seed_value
	var tile := Vector2i(data.settings.grid_x - 1, data.settings.grid_y - 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (Vector2(tile) + Vector2.ONE / 2) * battle.board.TILE
	battle.board._gui_input(click)


func test_flaming_portrait_activates_the_selected_characters_special() -> void:
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	story.party.charge_special(yui, 97)
	story.party.charge_special(riku, 17)
	meet_fern_slime()
	var battle = story.battle
	var data: StoryBattleRound = battle.round_data
	var stats = battle.get_node("Stats")
	var meter: ProgressBar = stats.get_node("Sheet/Special/Meter")
	var portrait: BattlePortrait = stats.portraits[yui]
	var flame: Sprite2D = portrait.get_node("Center/Flame")
	assert_eq(meter.value, 97.0)
	assert_false(flame.visible)
	clear_three_blocks(battle, 42)
	assert_eq(meter.value, 100.0)
	assert_true(flame.visible)
	assert_false(stats.portraits[riku].get_node("Center/Flame").visible)
	await get_tree().process_frame
	click_button(portrait)
	assert_string_contains(stats.get_node("PartyStatus").text, "No Yui blocks")
	assert_null(battle.transformation)
	assert_eq(meter.value, 100.0)
	click_button(battle.get_node("EnemyInspect"))
	assert_false(meter.is_visible_in_tree())
	click_button(stats.portraits[riku])
	assert_eq(meter.value, 17.0)
	data.cells[-1] = yui
	data.cells[-3] = yui
	data.cells[-2] = riku
	click_button(battle.get_node("%Pause"))
	click_button(portrait)
	assert_eq(meter.value, 100.0)
	click_button(battle.get_node("%Pause"))
	portrait.grab_focus()
	var before := data.cells.duplicate()
	var clears := data.clears
	key(KEY_ENTER)
	var motion: Tween = battle.transformation
	var cut_in := battle.get_child(-1) as YuiCutIn
	assert_not_null(cut_in)
	assert_eq(data.state, ClassicRound.State.PAUSED)
	motion.custom_step(0.85)
	assert_eq(cut_in.sound.stream, YuiCutIn.CHARGE)
	motion.custom_step(0.8)
	assert_eq(cut_in.sound.stream, YuiCutIn.BEAM)
	key(KEY_ENTER)
	key(KEY_P)
	motion.custom_step(1.7)
	assert_eq(cut_in.sound.stream, YuiCutIn.CHIME)
	assert_same(battle.transformation, motion)
	assert_eq(data.cells, before)
	assert_eq(meter.value, 100.0)
	motion.custom_step(0.5)
	assert_eq(data.clears, clears + 1)
	assert_eq(data.state, ClassicRound.State.PLAYING)
	assert_true(portrait.has_focus())
	assert_eq(meter.value, 2.0)
	assert_false(flame.visible)
	assert_eq(data.cells.count(yui), 0)
	assert_eq(data.cells.count(riku), 1)
	assert_eq(story.party.special_charge(riku), 17)
	assert_null(battle.transformation)


func test_clicking_over_the_bag_skips_yuis_special_without_opening_it() -> void:
	const YUI := StoryParty.Character.YUI
	story.party.charge_special(YUI, 100)
	meet_fern_slime()
	await get_tree().process_frame
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	battle.cells.fill(0)
	battle.cells[-1] = YUI
	var portrait: BattlePortrait = scene.get_node("Stats").portraits[YUI]
	click_button(portrait)
	var cut_in := scene.get_child(-1) as YuiCutIn
	scene.transformation.custom_step(0.85)
	click_button(scene.get_node("%Bag"))
	assert_null(scene.transformation)
	assert_false(cut_in.sound.playing)
	assert_eq(cut_in.sound.stream, YuiCutIn.CHARGE)
	assert_false(scene.get_node("BagMenu").visible)
	assert_true(portrait.has_focus())
	assert_true(scene.get_node("Enemy").is_playing())
	assert_eq(battle.state, ClassicRound.State.PLAYING)
	assert_eq(battle.clears, 1)
	assert_eq(story.party.special_charge(YUI), 1)


func test_stoica_special_holds_the_battle_until_the_kiss_then_clears_once() -> void:
	const STOICA := StoryParty.Character.STOICA
	story.party.unlock(STOICA)
	story.party.charge_special(STOICA, 100)
	meet_fern_slime()
	await get_tree().process_frame
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	var portrait: BattlePortrait = scene.get_node("Stats").portraits[STOICA]
	var enemy: AnimatedSprite2D = scene.get_node("Enemy")
	battle.cells.fill(0)
	battle.cells[-2] = StoryParty.Character.YUI
	click_button(portrait)
	assert_null(scene.transformation)
	assert_true(story.party.special_ready(STOICA))
	assert_string_contains(scene.get_node("Stats/PartyStatus").text, "No Stoica blocks")

	battle.cells[-1] = ClassicRound.shaped_block(STOICA, Shape.SPADE)
	battle.cells[-3] = STOICA | ClassicRound.BOMB_FLAG
	var board := battle.cells.duplicate()
	var elapsed := battle.elapsed
	var health := battle.health
	click_button(portrait)
	var motion: Tween = scene.transformation
	assert_not_null(motion)
	assert_eq(battle.state, ClassicRound.State.PAUSED)
	assert_false(enemy.is_playing())
	var close_up := StoicaCutIn.DURATION * StoicaCutIn.KISS + 0.1
	motion.custom_step(close_up)
	var cut_in := scene.get_child(-1) as StoicaCutIn
	assert_eq(cut_in.sound.stream, StoicaCutIn.CHIME)
	key(KEY_P)
	key(KEY_SPACE)
	click_at(portrait.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	battle.advance(10.0)
	assert_same(scene.transformation, motion)
	assert_eq(battle.elapsed, elapsed)
	assert_eq(battle.cells, board)
	assert_eq(battle.health, health)
	motion.custom_step(StoicaCutIn.DURATION - close_up + 0.01)
	assert_null(scene.transformation)
	assert_true(enemy.is_playing())
	assert_true(portrait.has_focus())
	assert_eq(battle.state, ClassicRound.State.PLAYING)
	assert_eq(battle.clears, 1)
	assert_lt(battle.health, health)
	assert_eq(battle.last_xp_by_skill, {&"attack": 1})
	assert_eq(story.party.special_charge(STOICA), 2)
	assert_eq(battle.cells.count(StoryParty.Character.YUI), 1)


func test_skipping_stoicas_finishing_blow_leaves_the_results_open() -> void:
	const STOICA := StoryParty.Character.STOICA
	story.party.unlock(STOICA)
	story.party.charge_special(STOICA, 100)
	meet_fern_slime()
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	battle.health = 1
	battle.cells[-1] = STOICA
	scene.get_node("Stats").portraits[STOICA].pressed.emit()
	assert_false(scene.overlay.visible)
	click_at(Vector2(30, 30))
	assert_same(story.battle, scene)
	assert_eq(battle.state, ClassicRound.State.WON)
	assert_true(scene.overlay.visible)
	assert_eq(battle.clears, 1)


func test_stoicas_special_and_kuros_rescue_each_take_a_separate_click_to_skip() -> void:
	const CHAR := StoryParty.Character
	open_trail()
	story.rescue_seen = true
	story.party.unlock(CHAR.STOICA)
	story.party.take_damage(CHAR.YUI, 10)
	story.party.take_damage(CHAR.STOICA, 9)
	story.party.charge_special(CHAR.STOICA, 100)
	var enemy: OverworldMonster = forest.map.get_node("GreenSlime")
	enemy.encounter = preload("res://game/story/battle/encounters/hermit_crab_encounter.tres")
	story._start_battle(enemy)
	finish_transition()
	var scene = story.battle
	var battle: StoryBattleRound = scene.round_data
	battle.cells.fill(0)
	battle.cells[-1] = CHAR.STOICA
	scene.get_node("Stats").portraits[CHAR.STOICA].pressed.emit()
	assert_eq(battle.bumps, 0)
	click_at(Vector2(400, 350))
	assert_eq(battle.bumps, 1)
	assert_true(battle.rescue_pending)
	assert_false(scene.overlay.visible)
	click_at(Vector2(400, 350))
	assert_null(scene.transformation)
	assert_true(story.party.kuro_transformed)
	assert_eq(battle.state, ClassicRound.State.PLAYING)


func test_player_critical_clear_shakes_the_battle_and_settles_at_the_origin() -> void:
	meet_fern_slime()
	var battle = story.battle
	var shake: AnimationPlayer = battle.get_node("ScreenShake")
	clear_three_blocks(battle, 42)
	assert_eq(battle.round_data.critical_blocks, 0)
	assert_false(shake.is_playing())
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "Yui hits Fern Slime")
	assert_false(battle.pop.text.contains("XP"))
	var normal_pop_y: float = battle.pop.position.y

	for hit in 2: # The second crit interrupts the first shake.
		clear_three_blocks(battle, 34)
		assert_eq(battle.round_data.critical_blocks, 1)
		assert_eq(battle.pop.position.y, normal_pop_y)
		shake.advance(0.035)
		assert_almost_eq(battle.position, Vector2(-6, 3), Vector2.ONE * 0.01)
	shake.advance(shake.current_animation_length)
	assert_eq(battle.position, Vector2.ZERO)

	clear_three_blocks(battle, 34)
	shake.advance(0.035)
	battle.get_node("%Restart").pressed.emit()
	assert_false(shake.is_playing())
	assert_eq(battle.position, Vector2.ZERO)


func test_enemy_hit_animates_only_its_target_and_resets_on_retry() -> void:
	meet_fern_slime()
	var battle = story.battle
	var stats = battle.get_node("Stats")
	story.party.unlock(StoryParty.Character.RIKU)
	var data: StoryBattleRound = battle.round_data
	data._rng.seed = 42
	battle._process(data.row_seconds)
	var portrait: Button = stats.portraits[data.last_target]
	var reaction: AnimationPlayer = portrait.get_node("Reaction")
	var face: Sprite2D = portrait.get_node("Center/Face")
	var slash: Sprite2D = portrait.get_node("Center/Hit/Slash")
	var damage: Label = portrait.get_node("Center/Hit/Damage")
	assert_true(battle.get_node("SlashSound").playing)
	assert_true(slash.is_visible_in_tree())
	assert_true(damage.is_visible_in_tree())
	assert_eq(damage.text, "−%d" % data.last_hit_received)
	for character: int in stats.portraits:
		if character != data.last_target:
			assert_false(stats.portraits[character].get_node("Center/Hit").visible)
	reaction.advance(0.06)
	assert_lt(face.offset.x, 0.0)
	var usual_distance := absf(face.offset.x)
	reaction.advance(0.06)
	assert_gt(face.offset.x, 0.0)
	assert_eq(slash.frame, 2)
	stats.refresh_health()
	assert_almost_eq(reaction.current_animation_position, 0.12, 0.001)
	reaction.advance(0.6)
	assert_eq(face.offset.x, 0.0)
	assert_false(damage.is_visible_in_tree())
	data._rng.seed = 19 # Fern lands a critical hit.
	battle._raise_row()
	assert_true(data.enemy_critical)
	assert_false(battle.get_node("ScreenShake").is_playing())
	portrait = stats.portraits[data.last_target]
	portrait.get_node("Reaction").advance(0.06)
	assert_eq(absf(portrait.get_node("Center/Face").offset.x), 2.0 * usual_distance)
	for character: int in stats.portraits:
		if character != data.last_target:
			assert_eq(stats.portraits[character].get_node("Center/Face").offset.x, 0.0)
	battle.get_node("%Restart").pressed.emit()
	assert_false(portrait.get_node("Center/Hit").visible)
	assert_eq(portrait.get_node("Center/Face").offset.x, 0.0)
	assert_false(battle.get_node("SlashSound").playing)


func test_slimed_face_changes_on_board_and_tray_and_shows_duration_on_portrait() -> void:
	meet_fern_slime()
	var battle = story.battle
	var data: StoryBattleRound = battle.round_data
	var yui := StoryParty.Character.YUI
	var badge: Label = battle.get_node("Stats").portraits[yui].get_node("Condition")
	assert_false(badge.visible)
	data._rng.seed = 2 # Fern's first attack slimes Yui.
	data.incoming.fill(yui)
	battle._raise_row()
	battle.board._process(1.0)
	assert_eq(data.slime_turns(yui), 3)
	assert_true(badge.visible)
	assert_eq(badge.text, "Slimed · 3")
	var coating: AtlasTexture = battle.board.block_texture(yui)
	assert_eq(coating.atlas.resource_path, "res://assets/blocks/slimed_faces.png")
	assert_same(battle.board.block_texture(yui, true), coating)
	var heart := StoryBattleRound.shaped_block(yui, Shape.HEART)
	var slimed_heart: AtlasTexture = battle.board.block_texture(heart)
	assert_eq(slimed_heart.region, Rect2(15 * 32, 4 * 32, 32, 32))
	assert_same(battle.board.block_texture(heart, true), slimed_heart)
	var bottom := Vector2i(0, data.settings.grid_y - 1)
	assert_eq(data.kind_at(bottom), yui)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(bottom * 32) + Vector2(16, 16)
	battle.board._gui_input(motion)
	assert_true(battle.board.hovered.is_empty())
	for i in data.incoming.size():
		assert_same(battle.next_faces[i].texture, battle.board.block_texture(data.incoming[i]))
	for rise in 3:
		data._rng.seed = 42 # Keep the countdown free of reapplications.
		battle._raise_row()
	assert_false(badge.visible)
	assert_same(battle.board.block_texture(yui), battle.board.NORMAL[yui - 1])


func click_button(button: Button) -> void:
	click_at(button.get_global_rect().get_center())


func click_at(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.global_position = click.position
		click.button_index = button
		click.pressed = pressed
		story.get_viewport().push_input(click, true)


func test_bag_pauses_battle_and_heals_only_the_chosen_recruit() -> void:
	meet_fern_slime()
	story.party.add_item(&"gelatin")
	var battle = story.battle
	var bag = battle.get_node("BagMenu")
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	story.party.take_damage(riku, 10)
	var data: StoryBattleRound = battle.round_data
	data.incoming.fill(riku)
	battle._sync_incoming()
	data.elapsed = data.row_seconds - 0.5
	await get_tree().process_frame
	click_button(battle.get_node("%Bag"))
	await get_tree().process_frame # Lay out the grid and the visible target buttons.
	assert_true(bag.visible)
	assert_eq(data.state, ClassicRound.State.PAUSED)
	assert_eq(bag.get_node("%Slots").columns, 5)
	assert_eq(bag.get_node("%Slots").get_child_count(), 25)
	assert_eq(bag.get_node("%Slots").get_child(0).get_node("Count").text, "×1")
	assert_true(bag.get_node("%Slots").get_child(24).disabled)
	assert_false(bag.targets[StoryParty.Character.PATRICIA].visible)
	assert_true(bag.targets[yui].disabled)
	var frozen_at := data.elapsed
	key(KEY_P)
	click_button(battle.get_node("%Escape"))
	battle._process(data.row_seconds)
	assert_eq(story.mode, story.Mode.BATTLE)
	assert_eq(data.bumps, 0)
	assert_eq(data.elapsed, frozen_at)
	click_button(bag.get_node("%Slots").get_child(0))
	click_button(bag.targets[yui])
	assert_eq(story.party.item_count(&"gelatin"), 1)
	click_button(bag.targets[riku])
	assert_false(bag.visible)
	assert_eq(data.state, ClassicRound.State.PLAYING)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_eq(story.party.member_hp(yui), 10)
	assert_eq(story.party.member_hp(riku), 3)
	assert_same(battle.next_faces[0].texture, battle.board.NORMAL[riku - 1])
	assert_eq(battle.get_node("Stats").portraits[riku].get_node("Hearts").text, "♥ 3")
	assert_eq(battle.get_node("Stats/PartyStatus").text, "Riku recovered 3 HP.")
	battle.get_node("%Restart").pressed.emit()
	click_button(battle.get_node("%Bag"))
	assert_eq(bag.get_node("%Effect").text, "Your bag is empty.")
	assert_true(bag.get_node("%Slots").get_child(0).disabled)
	assert_false(bag.get_node("%Targets").visible)


func test_forest_bag_pauses_a_step_and_refreshes_after_each_heal() -> void:
	var button: Button = story.get_node("Bag")
	var bag = story.get_node("BagMenu")
	key(KEY_I)
	assert_false(button.visible)
	assert_false(bag.visible)
	open_trail()
	key(KEY_ESCAPE)
	key(KEY_I)
	assert_false(bag.visible)
	key(KEY_ESCAPE)

	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	story.party.take_damage(riku, 4)
	story.party.add_item(&"gelatin", 2)
	key(KEY_RIGHT)
	assert_true(forest.moving)
	click_button(button)
	assert_true(bag.visible)
	assert_false(forest.exploring)
	var player_at: Vector2 = forest.player.position
	var enemy_at: Vector2 = forest.enemies[0].position
	key(KEY_W)
	for tick in 15:
		await get_tree().physics_frame
	assert_eq(forest.player.position, player_at)
	assert_eq(forest.enemies[0].position, enemy_at)
	assert_true(forest.held.is_empty())
	assert_true(bag.targets[yui].disabled)
	click_button(bag.targets[yui])
	assert_eq(story.party.item_count(&"gelatin"), 2)

	click_button(bag.targets[riku])
	assert_true(bag.visible)
	assert_eq(story.party.member_hp(riku), 9)
	assert_eq(bag.get_node("%Recovery").text, "Riku recovered 3 HP.")
	assert_eq(bag.get_node("%Slots").get_child(0).get_node("Count").text, "×1")
	assert_true(bag.targets[riku].has_focus())
	key(KEY_ENTER)
	assert_eq(story.party.member_hp(riku), 10)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	assert_eq(bag.get_node("%Recovery").text, "Riku recovered 1 HP.")
	assert_eq(bag.get_node("%Effect").text, "Your bag is empty.")
	assert_true(bag.get_node("%Close").has_focus())
	key(KEY_ESCAPE)
	assert_false(bag.visible)
	assert_true(button.has_focus())
	assert_true(forest.exploring)
	finish_step()
	assert_eq(forest.player.position, forest._feet(forest.cell))
	key(KEY_I)
	assert_true(bag.visible)
	assert_eq(bag.get_node("%Recovery").text, "")
	click_button(bag.get_node("%Close"))
	assert_false(bag.visible)


func test_closing_bag_preserves_pause_state_and_inventory() -> void:
	meet_fern_slime()
	story.party.add_item(&"gelatin")
	var battle = story.battle
	var bag = battle.get_node("BagMenu")
	await get_tree().process_frame
	click_button(battle.get_node("%Pause"))
	click_button(battle.get_node("%Bag"))
	assert_true(bag.visible)
	assert_eq(bag.get_node("%UseOn").text, "Party at full HP")
	key(KEY_ESCAPE)
	assert_false(bag.visible)
	assert_eq(battle.round_data.state, ClassicRound.State.PAUSED)
	click_button(battle.get_node("%Pause"))
	click_button(battle.get_node("%Bag"))
	click_button(bag.get_node("%Close"))
	assert_false(bag.visible)
	assert_eq(battle.round_data.state, ClassicRound.State.PLAYING)
	assert_eq(story.party.item_count(&"gelatin"), 1)


func test_field_party_strip_tracks_unlocked_members_health_and_special() -> void:
	var strip: HBoxContainer = story.get_node("PartyStrip")
	assert_true(strip.visible)
	var frame: Control = story.get_node("Frame")
	assert_gt(strip.position.y, frame.get_rect().end.y)
	assert_true(story.get_rect().encloses(strip.get_rect()))
	assert_true(frame.get_rect().encloses(story.dialogue.get_rect()))
	open_trail()
	assert_true(strip.visible)
	assert_eq(strip.get_child_count(), 1)
	var party: StoryParty = story.party
	var yui := StoryParty.Character.YUI
	var health: Label = strip.get_node("Yui/Health")
	var meter: ProgressBar = strip.get_node("Yui/Meter")
	assert_eq(health.text, "10/10")
	assert_eq(meter.value, 0.0)
	party.take_damage(yui, 4)
	assert_eq(health.text, "6/10")
	assert_eq(meter.value, 12.0)
	for step in StoryParty.STEPS_PER_SPECIAL_POINT:
		party.record_walk_step()
	assert_eq(meter.value, 13.0)
	party.charge_special(yui, 100)
	assert_eq(strip.get_node("Yui/Special").text, "Ready")
	party.spend_special(yui)
	assert_eq(meter.value, 0.0)
	party.add_item(&"gelatin")
	party.use_item(&"gelatin", yui)
	assert_eq(health.text, "9/10")
	party.unlock(StoryParty.Character.STOICA)
	party.unlock(StoryParty.Character.PATRICIA)
	assert_eq(strip.get_child_count(), 3)
	assert_false(strip.has_node("Riku"))
	party.unlock(StoryParty.Character.RIKU)
	await get_tree().process_frame
	for index in StoryParty.ROSTER.size():
		var card: Panel = strip.get_child(index)
		assert_eq(String(card.name), StoryParty.NAMES[StoryParty.ROSTER[index]])
		assert_true(strip.get_global_rect().encloses(card.get_global_rect()))
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = strip.get_node("Yui/Portrait").get_global_rect().get_center()
	press.pressed = true
	story.get_viewport().push_input(press, true)
	assert_eq(story.swipe_start, press.position - strip.get_node("Yui").global_position)
	press.pressed = false
	press.position.y -= 30
	story.get_viewport().push_input(press, true)
	assert_true(forest.moving)
	assert_false(story.get_node("MemberStats").visible)
	party.skills_for(yui).earn(&"hp", 10)
	assert_eq(health.text, "20/20")
	var save := party.snapshot()
	save.members.erase(StoryParty.Character.RIKU)
	party.restore(save)
	assert_false(strip.has_node("Riku"))
	assert_eq(health.text, "20/20")


func test_party_card_opens_member_stats_and_resumes_exploration() -> void:
	open_trail()
	var riku := StoryParty.Character.RIKU
	story.party.unlock(riku)
	story.party.skills_for(riku).earn(&"attack", 14)
	story.party.take_damage(riku, 2)
	story.party.charge_special(riku, 100)
	await get_tree().process_frame
	var overlay: ColorRect = story.get_node("MemberStats")
	var sheet = overlay.get_node("Sheet")
	var button: Button = story.get_node("PartyStrip/Riku/Inspect")
	click_button(button)
	assert_true(overlay.visible)
	assert_false(forest.can_process())
	assert_eq(sheet.get_node("Subject").text, "Riku")
	assert_eq(sheet.get_node("Role").text, "♥ 8/10 HP")
	assert_eq(sheet.levels[&"attack"].text, "2")
	assert_eq(sheet.progress[&"attack"].text, "4 / 20")
	assert_eq(sheet.get_node("Special/Caption").text, "Special · Ready")
	assert_eq(sheet.get_node("Special/Meter").value, 100.0)
	key(KEY_ESCAPE)
	assert_false(overlay.visible)
	assert_true(forest.exploring)
	assert_true(button.has_focus())
	key(KEY_ENTER)
	assert_true(overlay.visible)
	click_button(overlay.get_node("Close"))
	assert_false(overlay.visible)
	click_button(story.get_node("PartyStrip/Yui/Inspect"))
	assert_eq(sheet.get_node("Subject").text, "Yui")
	assert_eq(sheet.get_node("Special/Meter").value, 0.0)
	assert_true(story.party.special_ready(riku))
	click_button(button) # The dimmed backdrop covers this card.
	assert_false(overlay.visible)
	assert_true(forest.exploring)


func test_empty_gear_slots_are_squares_with_icons_and_accessible_names() -> void:
	open_trail()
	await get_tree().process_frame
	click_button(story.get_node("PartyStrip/Yui/Inspect"))
	await get_tree().process_frame
	var row: HBoxContainer = story.get_node("MemberStats/Sheet/Gear")
	var icons := {
		"Weapon": preload("res://assets/ui/icons/weapon_slot.png"),
		"Shield": preload("res://assets/ui/icons/shield_slot.png"),
		"Armor": preload("res://assets/ui/icons/armor_slot.png"),
	}
	for slot in icons:
		var button: Button = row.get_node(slot)
		assert_eq(button.size.x, button.size.y)
		assert_true(row.get_global_rect().encloses(button.get_global_rect()))
		assert_same(button.get_node("Icon").texture, icons[slot])
		assert_string_contains(button.tooltip_text, slot)
		assert_string_contains(button.accessibility_name, slot.to_lower())
		assert_string_contains(button.accessibility_name, "Empty")


func test_gear_picker_filters_each_slot_and_returns_to_the_inspected_member() -> void:
	open_trail()
	var stoica := StoryParty.Character.STOICA
	story.party.invite(stoica)
	for item in [&"gelatin", &"crab_claw", &"shell", &"bear_claw", &"bear_hide", &"black_bomb"]:
		story.party.add_item(item)
	var overlay = story.get_node("MemberStats")
	var bag = story.get_node("BagMenu")
	var card: Button = story.get_node("PartyStrip/Stoica/Inspect")
	var weapon: Button = overlay.get_node("Sheet/Gear/Weapon")
	var equip: Button = bag.get_node("Card/Gear/Equip")
	await get_tree().process_frame
	click_button(card)
	await get_tree().process_frame
	assert_eq(overlay.get_node("Sheet/Gear").get_child_count(), 3)
	click_button(weapon)
	await get_tree().process_frame
	assert_true(bag.visible)
	assert_false(forest.can_process())
	assert_eq(bag.items, [&"crab_claw", &"bear_claw"])
	assert_false(bag.get_node("%Targets").is_visible_in_tree())
	click_button(bag.get_node("%Slots").get_child(1))
	assert_string_contains(bag.get_node("%Effect").text, "+2 Attack")
	click_button(equip)
	assert_true(overlay.visible)
	assert_true(weapon.has_focus())
	assert_same(weapon.get_node("Icon").texture, StoryParty.ITEM_DATABASE[&"bear_claw"].icon)
	assert_string_contains(weapon.tooltip_text, "Bear Claw")
	assert_string_contains(weapon.tooltip_text, "+2 Attack")
	assert_eq(overlay.get_node("Sheet").levels[&"attack"].text, "1 +2")
	assert_eq(story.party.gear_bonus(StoryParty.Character.YUI, &"attack"), 0)
	click_button(weapon)
	assert_eq(bag.items, [&"crab_claw"])
	click_button(equip)
	assert_eq(story.party.item_count(&"bear_claw"), 1)
	assert_same(weapon.get_node("Icon").texture, StoryParty.ITEM_DATABASE[&"crab_claw"].icon)
	click_button(overlay.get_node("Sheet/Gear/Shield"))
	assert_eq(bag.items, [&"shell"])
	key(KEY_ESCAPE)
	assert_true(overlay.visible)
	assert_false(forest.can_process())
	assert_eq(story.party.item_count(&"shell"), 1)
	var armor: Button = overlay.get_node("Sheet/Gear/Armor")
	click_button(armor)
	assert_eq(bag.items, [&"bear_hide"])
	click_button(equip)
	click_button(armor)
	assert_true(bag.items.is_empty())
	assert_false(equip.is_visible_in_tree())
	assert_true(bag.get_node("Card/Gear/Unequip").has_focus())
	key(KEY_ENTER)
	assert_same(armor.get_node("Icon").texture, preload("res://assets/ui/icons/armor_slot.png"))
	assert_eq(armor.get_node("Bonus").text, "")
	assert_string_contains(armor.tooltip_text, "Empty")
	assert_eq(story.party.item_count(&"bear_hide"), 1)
	key(KEY_ESCAPE)
	assert_true(forest.exploring)
	assert_true(card.has_focus())
	key(KEY_I)
	assert_eq(bag.items, story.party.held_items())
	assert_false(bag.get_node("Card/Gear").visible)
	assert_true(bag.get_node("%Targets").is_visible_in_tree())


func test_battle_shows_gear_bonuses_without_equipment_controls() -> void:
	story.party.add_item(&"shell", 2)
	story.party.change_gear(StoryParty.Character.YUI, StoryItem.GearSlot.SHIELD, &"shell")
	meet_fern_slime()
	var sheet = story.battle.get_node("Stats/Sheet")
	assert_false(sheet.has_node("Gear"))
	assert_eq(sheet.levels[&"defence"].text, "1 +1")
	click_button(story.battle.get_node("%Bag"))
	var bag = story.battle.get_node("BagMenu")
	assert_eq(bag.selected, &"shell")
	assert_false(bag.get_node("Card/Gear").visible)
	assert_false(bag.get_node("%Targets").visible)


func test_member_stats_preserve_opening_dialogue() -> void:
	await get_tree().process_frame
	click_button(story.get_node("PartyStrip/Yui/Inspect"))
	assert_true(story.get_node("MemberStats").visible)
	key(KEY_ESCAPE)
	assert_eq(story.mode, story.Mode.INTRO)
	assert_true(story.dialogue.visible)
	assert_false(forest.exploring)


func window_sill(layer: TileMapLayer, anchor: Vector2i) -> PackedByteArray:
	var atlas := layer.tile_set.get_source(layer.get_cell_source_id(anchor)) as TileSetAtlasSource
	var tile := atlas.get_tile_texture_region(layer.get_cell_atlas_coords(anchor))
	var sill := Rect2i(tile.position + Vector2i(6, 23), Vector2i(20, 4))
	return atlas.texture.get_image().get_region(sill).get_data()


func test_shutters_animate_from_either_half_and_restore_the_intended_state() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(4, 2), "cat": Vector2i(4, 3)})
	var guild = story.guild
	var anchor := Vector2i(5, 1)
	var sill := window_sill(guild.ground, anchor)
	var shutter: AudioStreamPlayer = guild.get_node("Shutter")
	key(KEY_UP)
	assert_true(guild.swinging.is_empty())
	assert_false(shutter.playing)
	key(KEY_X)
	assert_true(shutter.playing)
	assert_eq(shutter.stream.resource_path, "res://assets/audio/world/shutter_close.wav")
	var swing: Tween = guild.swinging[anchor]
	key(KEY_X)
	assert_same(guild.swinging[anchor], swing)
	for x in [4, 6, 8]:
		swing.custom_step(0.08)
		assert_eq(guild.ground.get_cell_source_id(anchor), 2)
		assert_eq(guild.ground.get_cell_atlas_coords(anchor), Vector2i(x, 0))
		assert_true(window_sill(guild.ground, anchor) == sill, "Sill moved at shutter column %d" % x)
	swing.custom_step(0.08)
	assert_eq(guild.ground.get_cell_atlas_coords(anchor), guild.CLOSED)
	assert_true(window_sill(guild.ground, anchor) == sill, "Sill moved when the shutters closed")
	key(KEY_RIGHT)
	guild._physics_process(guild.STEP_TIME)
	key(KEY_UP)
	key(KEY_X)
	assert_true(shutter.playing)
	assert_eq(shutter.stream.resource_path, "res://assets/audio/world/shutter_open.wav")
	swing = guild.swinging[anchor]
	swing.custom_step(0.04)
	assert_eq(guild.ground.get_cell_atlas_coords(anchor), Vector2i(8, 0))
	var saved: Dictionary = guild.snapshot()
	guild.start(saved)
	assert_false(shutter.playing)
	assert_eq(guild.ground.get_cell_atlas_coords(anchor), guild.OPEN)
	assert_eq(guild.ground.get_cell_atlas_coords(Vector2i(11, 1)), guild.CLOSED)
	assert_true(guild.swinging.is_empty())


func test_hearth_ambience_follows_yui_and_the_saved_fire() -> void:
	var near := Vector2i(7, 3)
	story._enter_guild({"room": "Guild Hall", "cell": near, "cat": near + Vector2i.DOWN, "facing": Vector2i.UP})
	var guild = story.guild
	var fire = guild.get_node("Fireplace")
	assert_true(fire.playing)
	assert_true(fire.stream.loop)
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(fire.bus)), &"SFX")
	assert_false(get_node("/root/MusicDucking").effects.has(fire))
	fire._process(1.0)
	var loud: float = fire.volume_db
	guild.place_party(Vector2i(7, 9), Vector2i(7, 8))
	fire._process(1.0)
	assert_lt(fire.volume_db, loud)
	guild.place_party(near, near + Vector2i.DOWN)
	key(KEY_X)
	fire._process(0.05)
	assert_true(fire.playing)
	fire._process(1.0)
	assert_false(fire.playing)
	guild.start(guild.snapshot())
	assert_false(fire.playing)
	key(KEY_X)
	assert_true(fire.playing)
	fire._process(1.0)
	guild._arrive(guild.HALLWAY, Vector2i(2, 4), Vector2i(1, 4), Vector2i.UP)
	fire._process(1.0)
	assert_false(fire.playing)
	guild._arrive(guild.HALL, near, near + Vector2i.DOWN, Vector2i.UP)
	assert_true(fire.playing)


func test_old_hearth_saves_move_to_the_open_aisle() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(6, 3), "cat": Vector2i(7, 3)})
	var guild = story.guild
	assert_eq(guild.room, guild.HALL)
	assert_true(guild.can_enter(guild.cell))
	assert_true(guild.can_enter(guild.cat_cell))
	assert_false(guild.can_enter(Vector2i(6, 3)))
	assert_false(guild.can_enter(Vector2i(9, 3)))
	for x in range(1, 15):
		assert_true(guild.can_enter(Vector2i(x, 4)))


func test_lights_have_independent_switches_and_do_not_trigger_on_contact() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(7, 3), "cat": Vector2i(7, 4)})
	var guild = story.guild
	key(KEY_UP)
	assert_true(guild.fixtures.is_empty())
	key(KEY_X)
	guild.place_party(Vector2i(6, 2), Vector2i(6, 3))
	key(KEY_X)
	guild.place_party(Vector2i(6, 5), Vector2i(7, 5))
	key(KEY_DOWN)
	key(KEY_X)
	guild.start(guild.snapshot())
	var details: TileMapLayer = guild.layout.get_node("Details")
	var furniture: TileMapLayer = guild.layout.get_node("Furniture")
	assert_eq(details.get_cell_tile_data(Vector2i(6, 0)).get_custom_data("name"), "lantern_out")
	assert_eq(details.get_cell_tile_data(Vector2i(6, 6)).get_custom_data("name"), "cup_out")
	assert_eq(furniture.get_cell_tile_data(Vector2i(8, 2)).get_custom_data("name"), "hearth_cold")
	key(KEY_X)
	assert_eq(details.get_cell_tile_data(Vector2i(6, 6)).get_custom_data("name"), "cup_lit")


func test_hidden_item_on_stool_requires_input_from_above_or_facing_it() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(3, 8), "cat": Vector2i(4, 8)})
	var guild = story.guild
	assert_true(guild.can_enter(Vector2i(5, 5)))
	assert_true(guild.can_enter(Vector2i(2, 8)))
	assert_false(guild.can_enter(Vector2i(2, 7)))
	key(KEY_X) # Facing away.
	assert_eq(story.party.item_count(&"gelatin"), 0)
	key(KEY_LEFT)
	guild._physics_process(guild.STEP_TIME)
	assert_eq(guild.cell, guild.HIDDEN_STOOL)
	assert_eq(story.party.item_count(&"gelatin"), 0)
	key(KEY_X)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	var saved: Dictionary = guild.snapshot()
	guild.start(saved)
	key(KEY_X)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	assert_eq(story.mode, story.Mode.WALK)


func test_adjacent_hidden_item_and_blocked_passages_use_manual_inspection() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(2, 9), "cat": Vector2i(3, 9), "facing": Vector2i.UP})
	var guild = story.guild
	key(KEY_X)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	for end in [[guild.HALL, 1, 4, KEY_LEFT], [guild.HALLWAY, 1, 3, KEY_LEFT], [guild.HALLWAY, 14, 3, KEY_RIGHT]]:
		var at := Vector2i(end[1], end[2])
		guild._arrive(end[0], at, at + Vector2i.DOWN, Vector2i.DOWN)
		key(end[3])
		assert_eq(guild.cell, at)
		assert_eq(story.mode, story.Mode.WALK)
		key(KEY_X)
		assert_eq(story.mode, story.Mode.MESSAGE)
		assert_string_contains(story.dialogue.line_label.text, "corridor")


func test_manga_is_a_keepsake_even_when_someone_is_hurt() -> void:
	open_trail()
	var item := &"magical_girl_manga"
	var yui := StoryParty.Character.YUI
	story.party.take_damage(yui, 5)
	story.party.add_item(item)
	story.party.add_item(&"gelatin")
	key(KEY_I)
	var bag = story.get_node("BagMenu")
	assert_eq(bag.get_node("%ItemName").text, "Magical Girl Manga")
	assert_string_contains(bag.get_node("%Effect").text, "black cat")
	assert_false(bag.get_node("%Targets").visible)
	assert_eq(story.party.use_item(item, yui), 0)
	assert_eq(story.party.item_count(item), 1)
	bag._select_slot(1)
	assert_true(bag.get_node("%Targets").visible)
	assert_eq(story.party.use_item(&"gelatin", yui), 3)


func test_guildmaster_patrol_yields_to_party_and_pauses_for_conversation() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(9, 5), "cat": Vector2i(8, 5)})
	var guild = story.guild
	var master = guild.resident
	assert_true(master.visible)
	key(KEY_RIGHT)
	assert_eq(guild.cell, Vector2i(9, 5))
	assert_eq(story.mode, story.Mode.WALK)
	key(KEY_X)
	assert_eq(story.get_node("Dialogue/Speaker").text, "GUILDMASTER")
	assert_eq(master.animation, &"idle_left")
	guild._physics_process(3.0)
	assert_eq(master.cell, Vector2i(10, 5))
	for i in 4:
		key(KEY_X)
	assert_eq(story.mode, story.Mode.WALK)
	var visited := {}
	var clear := true
	for i in 400:
		guild._physics_process(0.05)
		visited[master.cell] = true
		if master.occupies(guild.cell) or master.occupies(guild.cat_cell):
			clear = false
	assert_true(clear)
	assert_true(visited.has(Vector2i(6, 5)))
	assert_true(visited.has(Vector2i(11, 4)))
	story.party.unlock(StoryParty.Character.STOICA)
	guild._arrive(guild.HALL, Vector2i(9, 5), Vector2i(8, 5), Vector2i.RIGHT)
	key(KEY_X)
	assert_string_contains(story.dialogue.line_label.text, "whole Beast Division")


func test_guild_crate_refills_with_a_different_bomb_after_sleep() -> void:
	story._enter_guild({"room": "Guild Hall", "cell": Vector2i(13, 7), "cat": Vector2i(13, 8), "facing": Vector2i.RIGHT})
	var party: StoryParty = story.party
	party.replenish.guild_crate = 1
	var first := party.crate_bomb
	assert_has(StoryParty.BOMBS, first)
	key(KEY_X)
	assert_eq(party.item_count(first), 1)
	var saved := party.snapshot()
	party.sleep()
	party.restore(saved)
	story.guild._inspect(Vector2i(14, 7))
	assert_eq(party.item_count(first), 1)
	party.sleep()
	assert_ne(party.crate_bomb, first)
	story.guild._inspect(Vector2i(14, 7))
	assert_eq(party.item_count(party.crate_bomb), 1)


func test_colored_bag_bombs_clear_their_color_and_respect_slime() -> void:
	meet_fern_slime()
	var battle = story.battle
	var data: StoryBattleRound = battle.round_data
	var bag = battle.get_node("BagMenu")
	await get_tree().process_frame
	for kind in range(1, 5):
		var item := StoryParty.BOMBS[kind - 1]
		story.party.add_item(item)
		data.cells.fill(0)
		data.cells[-1] = kind
		data.cells[-3] = ClassicRound.shaped_block(kind, Shape.HEART)
		data.cells[-2] = kind % 4 + 1
		data._slimed_until[kind] = data.bumps + 1
		assert_eq(data.use_bomb(item, Vector2i.ZERO), 0)
		assert_eq(story.party.item_count(item), 1)
		data._slimed_until.clear()
		click_button(battle.get_node("%Bag"))
		await get_tree().process_frame
		click_button(bag.get_node("Card/Bomb"))
		assert_false(bag.visible)
		assert_eq(data.last_cleared_kind, kind)
		assert_eq(data.last_clear_size, 2)
		assert_eq(story.party.item_count(item), 0)


func drag_bomb(from: Vector2, to: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.position = from
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	click.pressed = true
	story.get_viewport().push_input(click, true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to - from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	story.get_viewport().push_input(motion, true)
	click.position = to
	click.pressed = false
	click.button_mask = 0
	story.get_viewport().push_input(click, true)


func test_drag_black_bomb_onto_empty_cell_at_board_edge() -> void:
	meet_fern_slime()
	story.party.add_item(&"black_bomb")
	var battle = story.battle
	var data: StoryBattleRound = battle.round_data
	data.cells.fill(0)
	data.cells[-2] = 1
	data.cells[-3] = 4
	data.cells[-4] = 2
	data.cells[-5] = 3
	data._slimed_until[2] = 1
	data.black_bomb_radius = 3
	var bag = battle.get_node("BagMenu")
	await get_tree().process_frame
	click_button(battle.get_node("%Bag"))
	await get_tree().process_frame
	var slot: Vector2 = bag.get_node("%Slots").get_child(0).get_global_rect().get_center()
	var rect: Rect2 = battle.board.get_global_rect()
	drag_bomb(slot, rect.end + Vector2(16, 16))
	assert_true(bag.get_node("Card").visible)
	assert_eq(story.party.item_count(&"black_bomb"), 1)
	drag_bomb(slot, rect.position + Vector2(16, 16))
	assert_true(bag.visible)
	assert_eq(story.party.item_count(&"black_bomb"), 1)
	drag_bomb(slot, rect.end - Vector2(16, 16))
	assert_false(bag.visible)
	assert_eq(story.party.item_count(&"black_bomb"), 0)
	assert_eq(data.last_cleared_kind, ClassicRound.BLACK_KIND)
	assert_eq(data.last_clear_size, 2)
	assert_true(data.cells.has(2))
	assert_true(data.cells.has(3))


func test_aim_button_preserves_manual_pause_and_previews_the_blast() -> void:
	meet_fern_slime()
	story.party.add_item(&"black_bomb")
	var battle = story.battle
	var data: StoryBattleRound = battle.round_data
	data.cells.fill(0)
	data.cells[-1] = 4
	var bag = battle.get_node("BagMenu")
	await get_tree().process_frame
	click_button(battle.get_node("%Pause"))
	click_button(battle.get_node("%Bag"))
	await get_tree().process_frame
	click_button(bag.get_node("Card/Bomb"))
	var motion := InputEventMouseMotion.new()
	motion.position = battle.board.get_global_rect().end - Vector2(16, 16)
	story.get_viewport().push_input(motion, true)
	assert_eq(battle.board.hovered, PackedInt32Array([data.cells.size() - 1]))
	click_at(motion.position)
	assert_false(bag.visible)
	assert_eq(data.state, ClassicRound.State.PAUSED)
	assert_eq(story.party.item_count(&"black_bomb"), 0)


func test_wood_rabbits_leave_the_slime_quest_alone_and_drop_materials_only_on_victory() -> void:
	open_trail()
	assert_eq(forest.enemies.size(), 6)
	for i in 2:
		var rabbit: OverworldMonster = forest.map.get_node("Rabbit%d" % i)
		assert_lt(rabbit.health, forest.map.get_node("GreenSlime").health)
		assert_false(rabbit.pursues)
		story._start_battle(rabbit)
		finish_transition()
		var battle = story.battle
		var data: StoryBattleRound = battle.round_data
		assert_true(data.rise_on_clear)
		if i == 0:
			data.cells.fill(StoryParty.Character.PATRICIA)
			battle._on_clear(data.clear_at(Vector2i.ZERO), Vector2i.ZERO)
			var labels := result_labels(battle.get_node("%Items"))
			assert_has(labels, "Raw Rabbit Meat")
			assert_has(labels, "Rabbit Hide")
		else:
			data._rng.seed = 3 # First rise triggers the rabbit’s flee roll.
			battle.get_node("%Raise").pressed.emit()
			assert_eq(data.state, ClassicRound.State.FLED)
			assert_eq(battle.get_node("%ModalTitle").text, "Rabbit fled!")
		assert_true(battle.overlay.visible)
		battle.get_node("%PlayAgain").pressed.emit()
		assert_false(rabbit in forest.enemies)
		assert_eq(forest.target_count(), 3)
		assert_eq(story.party.item_count(&"raw_rabbit_meat"), 1)
		assert_eq(story.party.item_count(&"rabbit_hide"), 1)
		await get_tree().process_frame


func test_old_forest_save_keeps_progress_without_reusing_old_map_positions() -> void:
	var start: Vector2i = forest.cell
	var fern: OverworldMonster = forest.map.get_node("GreenSlime")
	forest.restore({
		"cell": Vector2i(14, 34), "cat": Vector2i(14, 35),
		"enemies": {"GreenSlime": Vector2i(12, 31)},
		"defeated": PackedStringArray(["BlueSlime"]), "last_gelatin_day": 1,
	})
	assert_eq(forest.cell, start)
	assert_eq(fern.cell, fern.home)
	assert_eq(forest.target_count(), 2)
	assert_has(forest.defeated, "BlueSlime")
	assert_eq(forest.last_gelatin_day, 1)


func test_older_saves_keep_rabbits_clear_of_existing_encounters() -> void:
	var saved: Dictionary = forest.snapshot()
	for i in 3:
		saved.enemies.erase("Rabbit%d" % i)
	var rabbit: OverworldMonster = forest.map.get_node("Rabbit0")
	saved.enemies.GreenSlime.cell = rabbit.home
	forest.restore(saved)
	assert_ne(rabbit.cell, rabbit.home)
	assert_true(forest.paths.is_point_solid(rabbit.home))
	assert_true(forest.paths.is_point_solid(rabbit.cell))


func test_battle_mana_potion_charges_only_the_selected_member() -> void:
	meet_fern_slime()
	var yui := StoryParty.Character.YUI
	var battle = story.battle
	var bag = battle.get_node("BagMenu")
	story.party.spend_special(yui)
	story.party.add_item(&"mana_potion")
	battle._open_bag()
	bag._select_slot(bag.items.find(&"mana_potion"))
	assert_false(bag.targets[yui].disabled)
	bag.targets[yui].pressed.emit()
	assert_false(bag.visible)
	assert_eq(story.party.special_charge(yui), 25)
	assert_eq(story.party.item_count(&"mana_potion"), 0)
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "25%")


func test_apothecary_controls_skip_unavailable_medicines_and_keep_the_party_still() -> void:
	story.rescue_seen = true
	story._enter_guild({"room": "Apothecary", "cell": Vector2i(6, 6), "cat": Vector2i(6, 7), "facing": Vector2i.UP})
	story.party.coins = 20
	story.party.add_item(&"gelatin", 4)
	story.party.add_item(&"bat_wings")
	story.party.add_item(&"feather")
	key(KEY_X)
	var menu = story.get_node("CraftingMenu")
	assert_true(menu.visible)
	key(KEY_S)
	var make = menu.recipes.get_node("mana_potion/Make")
	assert_true(make.has_focus())
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	story.get_viewport().push_input(pad, true)
	assert_eq(story.party.item_count(&"mana_potion"), 1)
	assert_true(make.disabled)
	assert_true(menu.close.has_focus())
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	story.get_viewport().push_input(pad, true)
	key(KEY_X)
	assert_eq(story.party.item_count(&"mint_salve"), 1)
	assert_true(menu.recipes.get_node("mint_salve/Make").has_focus())
	assert_eq(story.party.coins, 5)
	key(KEY_ESCAPE)
	assert_false(menu.visible)
	assert_true(story.guild.exploring)
	assert_eq(story.guild.cell, Vector2i(6, 6))
	assert_true(story.guild.held.is_empty())


func test_battle_star_elixir_shows_both_gains_and_skips_full_members() -> void:
	var yui := StoryParty.Character.YUI
	var stoica := StoryParty.Character.STOICA
	story.party.unlock(stoica)
	story.party.charge_special(stoica, 100)
	story.party.add_item(&"snake_venom")
	story.party.add_item(&"silver_whisker")
	story.party.coins = 20
	assert_true(story.party.craft(StoryParty.Shop.APOTHECARY, &"star_elixir"))
	meet_fern_slime()
	story.party.take_damage(yui, 4)
	var battle = story.battle
	var bag = battle.get_node("BagMenu")
	battle._open_bag()
	bag._select_slot(bag.items.find(&"star_elixir"))
	assert_true(bag.targets[stoica].disabled)
	assert_false(bag.targets[yui].disabled)
	assert_string_contains(bag.targets[yui].text, "12%")
	bag.targets[yui].pressed.emit()
	assert_false(bag.visible)
	assert_eq(story.party.item_count(&"star_elixir"), 0)
	assert_eq(story.party.member_hp(yui), 10)
	assert_eq(story.party.special_charge(yui), 62)
	assert_eq(story.party.special_charge(stoica), 100)
	assert_string_contains(battle.get_node("Stats/PartyStatus").text, "+4 HP, +50%")
