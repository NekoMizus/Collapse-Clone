extends GutTest

const Menu := preload("res://game/menu/opening_menu.tscn")
const Profile := preload("res://game/autoload/player_profile.gd")
const Difficulty := StoryDifficulty.Mode

var viewport: SubViewport
var menu
var profile: Profile
var save_path: String


func before_each() -> void:
	save_path = "user://gut-menu-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	viewport = SubViewport.new()
	viewport.size = Vector2i(896, 720)
	viewport.gui_embed_subwindows = true
	add_child_autofree(viewport)
	viewport.notify_mouse_entered()
	await launch()


func launch() -> void:
	profile = Profile.new()
	profile.save_path = save_path
	add_child_autofree(profile)
	menu = Menu.instantiate()
	menu.profile = profile
	viewport.add_child(menu)
	await get_tree().process_frame


func relaunch() -> void:
	menu.free()
	profile.free()
	await launch()


func after_each() -> void:
	profile.flush()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	for bus: StringName in PlayerProfile.AUDIO_BUSES:
		PlayerProfile._apply_volume(bus)


func move_mouse(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)


func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	if control.get_viewport() is Window:
		point += Vector2(control.get_window().position)
	await click_at(point)


func click_at(point: Vector2) -> void:
	move_mouse(point)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		viewport.push_input(event, true)
	await get_tree().process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		viewport.push_input(event, true)
	await get_tree().process_frame


func open_grid(style_index := 0) -> void:
	await click(menu.choices.get_child(1))
	await click(menu.choices.get_child(0).get_child(style_index))


func test_arcade_styles_fit_three_columns_and_restore_focus() -> void:
	await click(menu.choices.get_child(1))
	var cards: HFlowContainer = menu.choices.get_child(0)
	var body: Rect2 = menu.get_node("Page/Body").get_global_rect()
	assert_eq(cards.get_child_count(), menu.styles.size())
	assert_eq(cards.get_child(0).position.y, cards.get_child(2).position.y)
	assert_gt(cards.get_child(3).position.y, cards.get_child(2).position.y)
	for card: Button in cards.get_children():
		assert_true(body.encloses(card.get_global_rect()))
		var heading: Rect2 = card.get_node("Heading").get_rect()
		var detail: Rect2 = card.get_node("Detail").get_rect()
		assert_false(heading.intersects(detail))
		assert_true(Rect2(Vector2.ZERO, card.size).encloses(detail))
	await key(KEY_RIGHT)
	await key(KEY_DOWN)
	assert_true(cards.get_child(4).has_focus())
	await key(KEY_ENTER)
	assert_eq(menu.style, menu.styles[4])
	await key(KEY_ESCAPE)
	cards = menu.choices.get_child(0)
	assert_true(cards.get_child(4).has_focus())
	await key(KEY_LEFT)
	await key(KEY_DOWN)
	assert_true(cards.get_child(6).has_focus())
	await key(KEY_RIGHT)
	assert_true(cards.get_child(7).has_focus())
	await key(KEY_LEFT)
	assert_true(cards.get_child(6).has_focus())


func slot_card(slot: int) -> Button:
	return menu.choices.get_child(slot - 1).get_child(0)


func new_story(slot: int, mode := Difficulty.NORMAL) -> void:
	await click(slot_card(slot))
	assert_eq(menu.page, menu.Page.DIFFICULTY)
	await click(menu.choices.get_child(mode))


func test_difficulty_prompt_defaults_to_normal_and_back_keeps_the_slot_empty() -> void:
	await click(menu.choices.get_child(0))
	await click(slot_card(2))
	assert_null(menu.game)
	assert_eq(menu.choices.get_child_count(), 5)
	assert_true(menu.choices.get_child(Difficulty.NORMAL).has_focus())
	for mode in Difficulty.values():
		var card: Button = menu.choices.get_child(mode)
		assert_string_contains(card.accessibility_name, StoryDifficulty.NAMES[mode])
		assert_true(menu.get_node("Page/Body").get_global_rect().encloses(card.get_global_rect()))
	await key(KEY_DOWN)
	assert_true(menu.choices.get_child(Difficulty.HARD).has_focus())
	await key(KEY_ESCAPE)
	assert_true(slot_card(2).has_focus())
	assert_eq(profile.story_slot(2), {})
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	assert_eq(menu.game.difficulty, Difficulty.NORMAL)
	assert_eq(profile.story_slot(2).difficulty, Difficulty.NORMAL)
	await click(menu.game.get_node("SaveExit"))
	assert_string_contains(slot_card(2).accessibility_name, "Normal")
	await click(slot_card(2))
	assert_eq(menu.game.difficulty, Difficulty.NORMAL)


func test_settings_changes_only_the_chosen_story_and_preserves_legacy_progress() -> void:
	var older := {"line": 1, "party": StoryParty.new().snapshot()}
	var other := {"line": 2, "difficulty": Difficulty.ADAPTIVE, "adaptive_rating": 4}
	assert_true(profile.save_story(1, older))
	assert_true(profile.save_story(3, other))
	await click(menu.choices.get_child(3))
	var slots := menu.choices.get_node("Difficulty") as HBoxContainer
	assert_string_contains(slots.get_child(0).text, "Easy")
	assert_true(slots.get_child(1).disabled)
	assert_string_contains(slots.get_child(2).text, "Adaptive")
	await click(slots.get_child(0))
	assert_true(menu.choices.get_child(Difficulty.EASY).has_focus())
	await click(menu.get_node("Page/Back"))
	assert_true(menu.choices.get_node("Difficulty").get_child(0).has_focus())
	assert_eq(profile.story_slot(1), older)
	await key(KEY_ENTER)
	await click(menu.choices.get_child(Difficulty.HARD))
	assert_eq(menu.page, menu.Page.SETTINGS)
	assert_string_contains(menu.choices.get_node("Difficulty").get_child(0).text, "Hard")
	await relaunch()
	assert_eq(profile.story_slot(1), older.merged({"difficulty": Difficulty.HARD}))
	assert_eq(profile.story_slot(2), {})
	assert_eq(profile.story_slot(3), other)
	await click(menu.choices.get_child(3))
	await click(menu.choices.get_node("Difficulty").get_child(2))
	assert_true(menu.choices.get_child(Difficulty.ADAPTIVE).has_focus())
	await click(menu.choices.get_child(Difficulty.SCALED))
	await relaunch()
	assert_eq(profile.story_slot(3), other.merged({"difficulty": Difficulty.SCALED}, true))
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	assert_eq(menu.game.line, 1)
	assert_eq(menu.game.difficulty, Difficulty.HARD)
	var story = menu.game
	story._explore()
	var fern: OverworldMonster = story.forest.map.get_node("GreenSlime")
	story._start_battle(fern)
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	assert_eq(story.battle.round_data.max_health, 3 * fern.health)
	assert_eq(story.battle.round_data.settings.rise_speed, 3.0 * fern.encounter.rise_speed)


func test_adaptive_result_reaches_the_next_battle_after_reload() -> void:
	await click(menu.choices.get_child(0))
	await new_story(3, Difficulty.ADAPTIVE)
	var story = menu.game
	story.line = story.OPENING.size()
	story._explore()
	story._start_battle(story.forest.map.get_node("GreenSlime"))
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	var fight: StoryBattleRound = story.battle.round_data
	fight.cells.fill(StoryParty.Character.YUI)
	var points := fight.clear_at(Vector2i.ZERO)
	story.battle._on_clear(points, Vector2i.ZERO)
	assert_eq(profile.story_slot(3).adaptive_rating, 0)
	await click(story.battle.get_node("%PlayAgain"))
	assert_gt(profile.story_slot(3).adaptive_rating, 0)
	await relaunch()
	await click(menu.choices.get_child(0))
	await click(slot_card(3))
	story = menu.game
	assert_eq(story.difficulty, Difficulty.ADAPTIVE)
	var dew: OverworldMonster = story.forest.map.get_node("BlueSlime")
	var scaled := StoryDifficulty.new(Difficulty.SCALED, story.party)
	var baseline := scaled.apply(dew.encounter.duplicate(true), dew.health)
	story._start_battle(dew)
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	assert_gt(story.battle.round_data.max_health, baseline)
	assert_eq(profile.story_slot(1), {})
	assert_eq(profile.story_slot(2), {})


func test_sparkle_plays_once_per_hover_and_skips_locked_levels() -> void:
	var sparkle: AudioStreamPlayer = menu.get_node("HoverSparkle")
	assert_eq(sparkle.bus, &"SFX")
	var card: Rect2 = menu.choices.get_child(1).get_global_rect()
	move_mouse(card.get_center())
	assert_true(sparkle.playing)
	var playback := sparkle.get_stream_playback()
	move_mouse(card.get_center() + Vector2(8, 0))
	assert_same(sparkle.get_stream_playback(), playback)
	await open_grid()
	var grid: GridContainer = menu.choices.get_child(0)
	sparkle.stop()
	move_mouse(grid.get_child(1).get_global_rect().get_center())
	assert_false(sparkle.playing)
	move_mouse(grid.get_child(0).get_global_rect().get_center())
	assert_true(sparkle.playing)


func test_cards_and_back_actions_play_distinct_navigation_chimes() -> void:
	var sound: AudioStreamPlayer = menu.get_node("NavigationSound")
	assert_eq(sound.bus, &"SFX")
	move_mouse(menu.choices.get_child(0).get_global_rect().get_center())
	await key(KEY_ESCAPE)
	assert_false(sound.playing)
	await click(menu.choices.get_child(0))
	assert_eq(menu.page, menu.Page.SLOTS)
	assert_true(sound.playing)
	assert_same(sound.stream, menu.SELECT_CHIME)
	await click(menu.get_node("Page/Back"))
	assert_same(sound.stream, menu.BACK_CHIME)
	await key(KEY_ENTER)
	assert_same(sound.stream, menu.SELECT_CHIME)
	await key(KEY_ESCAPE)
	assert_eq(menu.page, menu.Page.HOME)
	assert_true(sound.playing)
	assert_same(sound.stream, menu.BACK_CHIME)


func test_exit_game_can_be_canceled_and_submenus_still_offer_back() -> void:
	var button: Button = menu.get_node("Page/Back")
	var dialog: ConfirmationDialog = menu.get_node("ConfirmExit")
	assert_eq(button.text, "Exit game")
	assert_false(button.get_global_rect().intersects(menu.get_node("Page/Keys").get_global_rect()))
	for i in menu.choices.get_child_count():
		await key(KEY_DOWN)
	assert_true(button.has_focus())
	await key(KEY_ENTER)
	assert_true(dialog.visible)
	assert_true(dialog.get_cancel_button().has_focus())
	await key(KEY_ESCAPE)
	assert_false(dialog.visible)
	assert_true(button.has_focus())
	await click(button)
	assert_true(dialog.visible)
	await click(dialog.get_cancel_button())
	assert_false(dialog.visible)
	await click(menu.choices.get_child(3))
	assert_eq(button.text, "‹   Back")
	await click(button)
	assert_eq(menu.page, menu.Page.HOME)
	assert_eq(button.text, "Exit game")
	assert_false(dialog.visible)


func test_exit_game_keeps_the_menu_open_if_pending_changes_cannot_be_saved() -> void:
	await click(menu.get_node("Page/Back"))
	profile.set_volume(&"Music", 41)
	assert_eq(DirAccess.make_dir_absolute(save_path + ".tmp"), OK)
	await click(menu.get_node("ConfirmExit").get_ok_button())
	assert_true(menu.get_node("SaveError").visible)
	assert_true(profile.dirty)
	assert_eq(DirAccess.remove_absolute(save_path + ".tmp"), OK)
	await relaunch()
	assert_eq(profile.volume(&"Music"), 41)


func test_beam_counts_across_menu_pages_and_restarts_after_gameplay() -> void:
	var timer: Timer = menu.get_node("BeamTimer")
	var beam: AudioStreamPlayer = menu.get_node("MagicBeam")
	assert_eq(beam.bus, &"SFX")
	assert_eq(timer.wait_time, 20.0)
	assert_false(timer.is_stopped())
	assert_false(beam.playing)
	# Move this countdown near its end while preserving the normal repeat interval.
	timer.start(0.2)
	timer.wait_time = 20.0
	await click(menu.choices.get_child(0))
	assert_lte(timer.time_left, 0.2)
	await wait_for_signal(timer.timeout, 1.0)
	assert_true(beam.playing)
	assert_gt(timer.time_left, 19.0)
	await new_story(1)
	assert_true(timer.is_stopped())
	assert_false(beam.playing)
	assert_false(menu.get_node("HoverSparkle").playing)
	await click(menu.game.get_node("SaveExit"))
	assert_gt(timer.time_left, 19.0)
	assert_false(beam.playing)


func test_classic_unlocks_on_victory_and_reopens_at_the_next_harder_level() -> void:
	assert_eq(menu.choices.get_child_count(), 4)
	await open_grid()
	var grid: GridContainer = menu.choices.get_child(0)
	assert_eq(grid.get_child_count(), 12)
	for i in grid.get_child_count():
		assert_eq(grid.get_child(i).disabled, i > 0)
	var sound: AudioStreamPlayer = menu.get_node("NavigationSound")
	sound.stop()
	await click(grid.get_child(1))
	assert_null(menu.game)
	assert_false(sound.playing)
	await click(grid.get_child(0))
	assert_true(sound.playing)
	assert_same(sound.stream, menu.SELECT_CHIME)
	assert_false(menu.get_node("MenuMusic").playing)
	var rules: ClassicSettings = menu.game.round_data.settings
	assert_eq(rules.rows, 1)
	assert_eq(rules.rise_speed, ClassicSettings.DEFAULT_RISE_SPEED)

	await finish_tutorial_clears()
	menu.game.round_data.cells[0] = 1
	await click(menu.game.get_node("%Raise"))
	assert_eq(menu.game.round_data.state, ClassicRound.State.LOST)
	assert_eq(profile.levels_cleared(&"classic"), 0)
	await click(menu.game.get_node("%PlayAgain"))
	assert_eq(menu.game.round_data.state, ClassicRound.State.PLAYING)
	assert_eq(profile.levels_cleared(&"classic"), 0)

	await finish_tutorial_clears()
	await click(menu.game.get_node("%Raise"))
	assert_eq(menu.game.round_data.state, ClassicRound.State.WON)
	var file := FileAccess.open(save_path, FileAccess.READ)
	assert_not_null(file)
	assert_eq(file.get_var(false).arcade[&"classic"], 1)
	file.close()
	# Closing on the victory overlay must already have written the unlock.
	await relaunch()
	await open_grid()
	grid = menu.choices.get_child(0)
	assert_false(grid.get_child(1).disabled)
	assert_true(grid.get_child(2).disabled)
	assert_string_contains(grid.get_child(0).accessibility_name, "Cleared")
	await click(grid.get_child(1))
	assert_gt(menu.game.round_data.settings.rows, rules.rows)
	assert_gt(menu.game.round_data.settings.rise_speed, rules.rise_speed)
	assert_string_contains(menu.game.get_node("Mode").text, "02")
	await click(menu.game.get_node("%Escape"))
	assert_eq(menu.page, menu.Page.LEVELS)
	assert_true(menu.get_node("MenuMusic").playing)
	assert_same(menu.get_node("NavigationSound").stream, menu.BACK_CHIME)
	await click(menu.choices.get_child(0).get_child(0))
	await finish_tutorial_clears()
	await click(menu.game.get_node("%Raise"))
	await click(menu.game.get_node("%PlayAgain"))
	assert_eq(profile.levels_cleared(&"classic"), 1)
	assert_eq(menu.page, menu.Page.LEVELS)


func test_strategy_clear_wins_and_unlocks_only_strategy() -> void:
	profile.record_clear(&"strategy", 1)
	await open_grid(1)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var round_data: ClassicRound = arcade.round_data
	assert_string_contains(arcade.get_node("Mode").text, "STRATEGY")
	assert_eq(arcade.reveal.size.x, arcade.board.size.x)
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("%RaiseHint").text, "Each clear")
	await click(arcade.close_book)
	round_data.cells.fill(1)
	await click(arcade.board)
	assert_eq(round_data.bumps, 1)
	assert_eq(arcade.get_node("%Bumps").text, "1 / 22")
	assert_true(arcade.board.rising)
	arcade.board._process(1.0)
	round_data.cells.fill(2)
	round_data.bumps = round_data.settings.rows - 1
	await click(arcade.board)
	assert_eq(round_data.state, ClassicRound.State.WON)
	assert_true(arcade.overlay.visible)
	await relaunch()
	assert_eq(profile.levels_cleared(&"strategy"), 2)
	assert_eq(profile.levels_cleared(&"classic"), 0)


func test_arcade_previews_and_clears_mixed_suits_for_points_only() -> void:
	profile.record_clear(&"classic", 1)
	await open_grid()
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var round_data: ClassicRound = arcade.round_data
	assert_eq(round_data._block_set, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	var saved := profile.data.duplicate(true)
	var yui := ClassicSettings.Favor.YUI
	var heart := ClassicRound.shaped_block(yui, ClassicRound.Shape.HEART, true)
	var spade := ClassicRound.shaped_block(yui, ClassicRound.Shape.SPADE)
	round_data.cells.fill(0)
	round_data.incoming.fill(ClassicRound.shaped_block(ClassicSettings.Favor.RIKU, ClassicRound.Shape.SPADE))
	round_data.incoming[0] = yui
	round_data.incoming[1] = heart
	round_data.incoming[2] = spade
	arcade._sync_incoming()
	var preview := round_data.incoming.duplicate()
	for x in preview.size():
		assert_same(arcade.next_faces[x].texture, arcade.board.block_texture(preview[x]))
	var blank_tile: AtlasTexture = arcade.next_faces[1].texture
	assert_eq(blank_tile.region, Rect2(15 * 32, 0, 32, 32))
	var face_tile: AtlasTexture = arcade.next_faces[2].texture
	assert_eq(face_tile.region, Rect2(3 * 32, 2 * 32, 32, 32))
	await click(arcade.get_node("%Raise"))
	arcade.board._process(1.0)
	assert_eq(round_data.cells.slice(-preview.size()), preview)
	var point: Vector2 = arcade.board.global_position + Vector2(16, arcade.board.size.y - 16)
	move_mouse(point)
	assert_eq(arcade.board.hovered.size(), 3)
	var lit_blank: AtlasTexture = arcade.board.block_texture(heart, true)
	assert_eq(lit_blank.region, Rect2(15 * 32, 32, 32, 32))
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.pressed = true
	viewport.push_input(press, true)
	press.pressed = false
	viewport.push_input(press, true)
	assert_eq(round_data.last_cleared_kind, yui)
	assert_eq(round_data.score, 300)
	assert_eq(arcade.pop.text, "+300")
	assert_eq(profile.data, saved)


func test_story_slots_resume_their_own_party_and_forest() -> void:
	await click(menu.choices.get_child(0))
	assert_eq(menu.choices.get_child_count(), 3)
	await new_story(2, Difficulty.EASY)
	var story = menu.game
	for i in story.OPENING.size():
		story.dialogue.finish_line()
		story._advance()
		story.forest._physics_process(story.forest.STEP_TIME)
	assert_eq(story.mode, story.Mode.WALK)
	story.party.unlock(StoryParty.Character.RIKU)
	story.party.take_damage(StoryParty.Character.YUI, 4)
	story.party.skills_for(StoryParty.Character.RIKU).earn(&"speed", 13)
	story.forest.enemies[0].health = 1
	story._start_battle(story.forest.enemies[0], StoryBattleRound.Opening.PLAYER_FIRST)
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	await click(story.battle.get_node("%PlayAgain"))
	assert_eq(story.forest.target_count(), 2)
	var cell: Vector2i = story.forest.cell
	await click(story.get_node("SaveExit"))
	assert_eq(menu.page, menu.Page.SLOTS)
	await new_story(1)
	assert_eq(menu.game.mode, menu.game.Mode.INTRO)
	assert_eq(menu.game.forest.target_count(), 3)
	await click(menu.game.get_node("SaveExit"))
	await relaunch()
	await click(menu.choices.get_child(0))
	assert_string_contains(slot_card(2).accessibility_name, "1/3")
	assert_string_contains(slot_card(3).accessibility_name, "Empty")
	await click(slot_card(2))
	story = menu.game
	assert_eq(story.mode, story.Mode.WALK)
	assert_eq(story.forest.cell, cell)
	assert_eq(story.forest.target_count(), 2)
	assert_eq(story.get_node("GreenMark").modulate.a, 0.25)
	assert_eq(story.party.member_hp(StoryParty.Character.YUI), 6)
	assert_eq(story.party.special_charge(StoryParty.Character.YUI), 12)
	assert_eq(story.party.special_charge(StoryParty.Character.RIKU), 0)
	assert_eq(story.party.item_count(&"gelatin"), 1)
	var skills: StorySkills = story.party.skills_for(StoryParty.Character.RIKU)
	assert_eq(skills.level(&"speed"), 2)
	assert_eq(skills.experience(&"speed"), 3)

	await click(story.get_node("Bag"))
	await click(story.get_node("BagMenu").targets[StoryParty.Character.YUI])
	await relaunch() # Reload from disk while the field bag is still open.
	await click(menu.choices.get_child(0))
	await click(slot_card(2))
	assert_eq(menu.game.party.member_hp(StoryParty.Character.YUI), 9)
	assert_eq(menu.game.party.item_count(&"gelatin"), 0)
	assert_eq(menu.game.mode, menu.game.Mode.WALK)


func test_gear_saves_immediately_and_back_keeps_the_opening_dialogue() -> void:
	await click(menu.choices.get_child(0))
	await new_story(2)
	var story = menu.game
	var bag = story.get_node("BagMenu")
	var shield = story.get_node("MemberStats/Sheet/Gear/Shield")
	await click(story.get_node("PartyStrip/Yui/Inspect"))
	await click(shield)
	assert_true(bag.items.is_empty())
	assert_true(bag.get_node("%Close").has_focus())
	await click(bag.get_node("%Close"))
	assert_true(shield.has_focus())
	story.party.add_item(&"shell")
	await click(shield)
	await click(bag.get_node("Card/Gear/Equip"))
	await relaunch()
	await click(menu.choices.get_child(0))
	await click(slot_card(2))
	story = menu.game
	assert_eq(story.party.equipped(StoryParty.Character.YUI, StoryItem.GearSlot.SHIELD), &"shell")
	assert_eq(story.party.item_count(&"shell"), 0)
	assert_eq(story.mode, story.Mode.INTRO)
	assert_true(story.dialogue.visible)


func test_ember_checkpoint_survives_interruption_and_wake_up_without_another_drop() -> void:
	await click(menu.choices.get_child(0))
	await new_story(1, Difficulty.EASY)
	var story = menu.game
	story.line = story.OPENING.size()
	story._explore()
	var ember: OverworldMonster = story.forest.map.get_node("RedSlime")
	ember.health = 1
	story._start_battle(ember, StoryBattleRound.Opening.PLAYER_FIRST)
	story.transition.advance(story.transition.current_animation_length)
	story.transition.advance(story.transition.current_animation_length)
	await click(story.battle.get_node("%PlayAgain"))
	assert_eq(story.mode, story.Mode.RESCUE)
	assert_false(profile.story_slot(1).rescue_seen)
	await relaunch()
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	assert_eq(menu.game.mode, menu.game.Mode.RESCUE)
	assert_eq(menu.game.party.item_count(&"gelatin"), 1)
	menu.game.get_node("Rescue").timeline.custom_step(10.0)
	await key(KEY_ENTER)
	assert_false(profile.story_slot(1).rescue_seen)
	await key(KEY_ENTER)
	assert_true(profile.story_slot(1).rescue_seen)
	assert_eq(menu.game.mode, menu.game.Mode.WAKE)
	assert_true(menu.game.guild.get_node("Quilt").visible)
	await relaunch()
	await click(menu.choices.get_child(0))
	assert_string_contains(slot_card(1).accessibility_name, "Yui’s Room")
	await click(slot_card(1))
	assert_eq(menu.game.mode, menu.game.Mode.WAKE)
	assert_eq(menu.game.party.item_count(&"gelatin"), 1)
	menu.game.guild.wake.custom_step(3.0)
	assert_eq(menu.game.mode, menu.game.Mode.MESSAGE)
	assert_false(menu.game.guild.get_node("Quilt").visible)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	assert_eq(menu.game.mode, menu.game.Mode.WALK)
	await click(menu.game.get_node("SaveExit"))
	assert_null(menu.game)
	await click(slot_card(1))
	assert_eq(menu.game.mode, menu.game.Mode.WALK)
	assert_eq(menu.game.party.item_count(&"gelatin"), 1)


func test_mission_board_controls_and_daily_offers_survive_relaunch() -> void:
	var party := StoryParty.new()
	party.unlock(StoryParty.Character.STOICA)
	var guild := {"room": "Guild Hall", "cell": Vector2i(10, 8), "cat": Vector2i(10, 9), "facing": Vector2i.UP}
	assert_true(profile.save_story(1, {"rescue_seen": true, "party": party.snapshot(), "guild": guild}))
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	await key(KEY_X)
	var board = menu.game.get_node("MissionBoard")
	assert_true(board.visible)
	assert_eq(menu.game.mode, menu.game.Mode.FIELD_MENU)
	assert_false(menu.game.guild.exploring)
	assert_eq(board.cards.get_child_count(), 3)
	assert_true(board.cards.get_child(0).accept.has_focus())
	var offers: Array = board.offers.duplicate()
	await key(KEY_LEFT)
	assert_true(board.cards.get_child(2).accept.has_focus())
	await key(KEY_D)
	assert_true(board.cards.get_child(0).accept.has_focus())
	await key(KEY_ESCAPE)
	assert_false(board.visible)
	assert_true(menu.game.guild.exploring)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert_true(board.cards.get_child(1).accept.has_focus())
	pad(JOY_BUTTON_B)
	assert_false(board.visible)
	assert_eq(menu.game.guild.cell, guild.cell)
	assert_eq(menu.game.assignment, menu.game.Assignment.AVAILABLE)
	await click(menu.game.get_node("Window"))
	assert_eq(board.offers, offers)
	await click(board.close)
	await click(menu.game.get_node("SaveExit"))
	await relaunch()
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	await key(KEY_X)
	board = menu.game.get_node("MissionBoard")
	assert_eq(board.offers, offers)
	await click(board.cards.get_child(2).accept)
	assert_false(board.visible)
	assert_eq(menu.game.job, offers[2])
	assert_eq(menu.game.assignment, menu.game.Assignment.ACTIVE)
	assert_eq(profile.story_slot(1).job, offers[2])


func test_completed_opening_migrates_and_all_guild_rooms_resume() -> void:
	assert_true(profile.save_story(1, {"rescue_seen": true, "forest": {"defeated": PackedStringArray(["RedSlime"])}}))
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	assert_eq(menu.game.mode, menu.game.Mode.WAKE)
	menu.game.guild.wake.custom_step(3.0)
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	var guild = menu.game.guild
	assert_eq(guild.room, guild.YUI)
	assert_eq(guild.cell, Vector2i(3, 3))
	assert_false(guild.can_enter(Vector2i(2, 3)))
	assert_false(guild.can_enter(Vector2i(2, 2)))
	# Step onto the carpet, walk off it sideways, and try the plain edge.
	guild_walk("RRRDDDDD")
	assert_eq(guild.room, guild.YUI)
	assert_eq(guild.cell, Vector2i(6, 8))
	guild_walk("LD")
	assert_eq(guild.cell, Vector2i(5, 8))
	guild_walk("RD")
	assert_eq(guild.room, guild.HALLWAY)
	assert_eq(guild.cell, Vector2i(7, 2))
	guild_walk("DDLLLLLD")
	assert_eq(guild.room, guild.HALL)
	assert_eq(guild.cell, Vector2i(2, 4))
	guild_walk("RRRRRDDDDLLU")
	assert_eq(menu.game.mode, menu.game.Mode.WALK)
	await key(KEY_X)
	assert_eq(menu.game.mode, menu.game.Mode.MESSAGE)
	assert_string_contains(menu.game.dialogue.line_label.text, "guest book")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	guild_walk("RRRRRU")
	assert_eq(menu.game.mode, menu.game.Mode.WALK)
	await click(menu.game.get_node("Window"))
	assert_string_contains(menu.game.dialogue.line_label.text, "lost hen")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	await click(menu.game.get_node("SaveExit"))
	assert_string_contains(slot_card(1).accessibility_name, "Guild Hall")
	await click(slot_card(1))
	guild = menu.game.guild
	assert_eq(guild.room, guild.HALL)
	assert_eq(guild.cell, Vector2i(10, 8))
	assert_eq(guild.cat_cell, Vector2i(9, 8))
	guild_walk("LLUUUURRRRRU")
	assert_eq(guild.room, guild.HALLWAY)
	assert_eq(guild.cell, Vector2i(13, 4))
	guild_walk("UUL")
	pad(JOY_BUTTON_DPAD_UP)
	assert_eq(guild.facing, Vector2i.UP)
	assert_eq(guild.room, guild.HALLWAY)
	pad(JOY_BUTTON_A)
	assert_eq(guild.room, guild.STOICA)
	await relaunch()
	await click(menu.choices.get_child(0))
	assert_string_contains(slot_card(1).accessibility_name, "Stoica’s Room")
	await click(slot_card(1))
	guild = menu.game.guild
	assert_eq(guild.room, guild.STOICA)
	assert_eq(guild.cell, Vector2i(6, 8))
	guild_walk("D")
	assert_eq(guild.room, guild.HALLWAY)
	assert_eq(guild.cell, Vector2i(12, 2))
	guild_walk("RDDD")
	assert_eq(guild.room, guild.HALL)
	guild_walk("LLLLLLLLLLLU")
	assert_eq(guild.room, guild.HALLWAY)
	guild_walk("RRRRRUU")
	await key(KEY_X)
	assert_eq(guild.room, guild.YUI)
	assert_eq(guild.cell, Vector2i(6, 8))
	assert_false(menu.game.forest.exploring)


func pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		viewport.push_input(event, true)


func guild_walk(route: String) -> void:
	var guild = menu.game.guild
	var keys := {"U": KEY_UP, "D": KEY_DOWN, "L": KEY_LEFT, "R": KEY_RIGHT}
	for step in route:
		var event := InputEventKey.new()
		event.keycode = keys[step]
		event.pressed = true
		viewport.push_input(event, true)
		event.pressed = false
		viewport.push_input(event, true)
		guild._physics_process(guild.STEP_TIME)
		assert_true(guild.can_enter(guild.cell))
		assert_eq(guild.cell.distance_squared_to(guild.cat_cell), 1)


func test_southgate_house_slots_show_the_room_in_current_and_older_saves() -> void:
	var rooms := {"house": "Ben’s House", "holt": "Holt’s House", "bakery": "Bakery"}
	var slot := 1
	for location in rooms:
		profile.save_story(slot, {"rescue_seen": true, "location": location, "guild": {"room": rooms[location]}})
		slot += 1
	await click(menu.choices.get_child(0))
	slot = 1
	for room in rooms.values():
		assert_string_contains(slot_card(slot).accessibility_name, "Southgate  ·  " + room)
		slot += 1


func test_deleting_one_story_slot_persists_and_allows_a_new_story() -> void:
	assert_true(profile.save_story(1, {"line": 1}))
	assert_true(profile.save_story(2, {"line": 2}))
	profile.record_clear(&"classic", 1)
	profile.set_volume(&"Music", 42)
	await click(menu.choices.get_child(0))
	assert_eq(slot_card(3).get_parent().get_child_count(), 1)
	var delete: Button = slot_card(2).get_parent().get_node("Delete")
	await key(KEY_DOWN)
	assert_true(slot_card(2).has_focus())
	await key(KEY_RIGHT)
	assert_true(delete.has_focus())
	await key(KEY_ENTER)
	var dialog: ConfirmationDialog = menu.confirm_delete
	assert_string_contains(dialog.dialog_text, "slot 2")
	assert_true(dialog.get_cancel_button().has_focus())
	await key(KEY_ESCAPE)
	assert_false(dialog.visible)
	assert_eq(menu.page, menu.Page.SLOTS)
	assert_eq(profile.story_slot(2), {"line": 2})
	await click(delete)
	await click(dialog.get_ok_button())
	assert_string_contains(slot_card(2).accessibility_name, "Empty")
	assert_true(slot_card(2).has_focus())
	await relaunch()
	assert_eq(profile.story_slot(1), {"line": 1})
	assert_eq(profile.story_slot(2), {})
	assert_eq(profile.levels_cleared(&"classic"), 1)
	assert_eq(profile.volume(&"Music"), 42)
	await click(menu.choices.get_child(0))
	await new_story(2)
	assert_eq(menu.game.mode, menu.game.Mode.INTRO)
	assert_eq(menu.game.line, 0)


func test_settings_deletes_the_profile_and_resets_live_and_saved_volume() -> void:
	for slot in range(1, profile.SLOT_COUNT + 1):
		assert_true(profile.save_story(slot, {"line": slot}))
	profile.record_clear(&"classic", 1)
	await click(menu.choices.get_child(3))
	var master: HSlider = menu.choices.get_child(0).get_node("Slider")
	master.value = 0
	var delete_all: Button = menu.choices.get_node("Delete")
	await click(delete_all)
	var dialog: ConfirmationDialog = menu.confirm_delete
	assert_string_contains(dialog.dialog_text, "Arcade")
	assert_true(dialog.get_cancel_button().has_focus())
	await click(dialog.get_cancel_button())
	assert_eq(profile.story_slot(3), {"line": 3})
	assert_eq(profile.volume(&"Master"), 0)
	assert_eq(profile.levels_cleared(&"classic"), 1)
	# Simulate a temporary file left by an interrupted write.
	var temp := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	temp.store_var(profile.data)
	temp.close()
	await click(delete_all)
	await click(dialog.get_ok_button())
	assert_eq(profile.data, {})
	assert_false(profile.dirty)
	assert_false(FileAccess.file_exists(save_path + ".tmp"))
	for i in menu.VOLUME_LABELS.size():
		assert_eq(menu.choices.get_child(i).get_node("Slider").value, 100.0)
	for bus in profile.AUDIO_BUSES.values():
		var index := AudioServer.get_bus_index(bus)
		assert_false(AudioServer.is_bus_mute(index))
		assert_almost_eq(AudioServer.get_bus_volume_linear(index), 1.0, 0.001)
	await wait_seconds(0.5)
	assert_false(FileAccess.file_exists(save_path))
	await relaunch()
	assert_eq(profile.data, {})
	await open_grid()
	assert_false(menu.choices.get_child(0).get_child(0).disabled)
	assert_true(menu.choices.get_child(0).get_child(1).disabled)


func test_failed_story_deletion_preserves_the_slot_and_pending_settings() -> void:
	assert_true(profile.save_story(2, {"line": 2}))
	await click(menu.choices.get_child(0))
	await click(slot_card(2).get_parent().get_node("Delete"))
	profile.set_volume(&"Music", 41)
	# A directory at the staging path prevents the atomic write.
	assert_eq(DirAccess.make_dir_absolute(save_path + ".tmp"), OK)
	await click(menu.confirm_delete.get_ok_button())
	assert_true(menu.get_node("SaveError").visible)
	assert_string_contains(menu.get_node("SaveError").dialog_text, "slot 2")
	assert_string_contains(slot_card(2).accessibility_name, "Continue story")
	assert_eq(profile.story_slot(2), {"line": 2})
	assert_true(profile.dirty)
	assert_eq(DirAccess.remove_absolute(save_path + ".tmp"), OK)
	await relaunch()
	assert_eq(profile.story_slot(2), {"line": 2})
	assert_eq(profile.volume(&"Music"), 41)


func test_volume_sliders_apply_immediately_and_reload_independently() -> void:
	var theme_player: AudioStreamPlayer = menu.get_node("MenuMusic")
	assert_true(theme_player.playing)
	assert_true(theme_player.stream.has_loop())
	assert_eq(theme_player.bus, &"Music")
	var title_playback := theme_player.get_stream_playback()
	await click(menu.choices.get_child(3))
	assert_eq(theme_player.get_stream_playback(), title_playback)
	var master: HSlider = menu.choices.get_child(0).get_node("Slider")
	var music: HSlider = menu.choices.get_child(1).get_node("Slider")
	var effects: HSlider = menu.choices.get_child(2).get_node("Slider")
	assert_true(master.has_focus())
	await key(KEY_LEFT)
	assert_eq(profile.volume(&"Master"), 99)
	music.value = 35
	effects.value = 0
	var music_volume := AudioServer.get_bus_index(&"MusicVolume")
	assert_almost_eq(AudioServer.get_bus_volume_linear(music_volume), 0.35, 0.001)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")))
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Music")), &"MusicVolume")
	await key(KEY_ESCAPE)
	assert_eq(menu.page, menu.Page.HOME)
	assert_eq(theme_player.get_stream_playback(), title_playback)
	await relaunch()
	await click(menu.choices.get_child(3))
	assert_eq(menu.choices.get_child(0).get_node("Slider").value, 99.0)
	assert_eq(menu.choices.get_child(1).get_node("Slider").value, 35.0)
	assert_eq(menu.choices.get_child(2).get_node("Slider").value, 0.0)


func test_guild_manga_and_stoica_survive_a_relaunch() -> void:
	var item := &"magical_girl_manga"
	var stoica := StoryParty.Character.STOICA
	assert_true(profile.save_story(1, {"rescue_seen": true}))
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	var game = menu.game
	game.guild.wake.custom_step(3.0)
	assert_string_contains(game.dialogue.line_label.text, "Beast Division")
	await key(KEY_X)
	await key(KEY_X)
	guild_walk("DRRRRRRRU")
	assert_eq(game.guild.cell, Vector2i(10, 4))
	await key(KEY_X)
	assert_string_contains(game.dialogue.line_label.text, "My magical girl manga")
	await key(KEY_X)
	assert_true(game.get_node("Dialogue/Choices/Take").has_focus())
	pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(game.get_node("Dialogue/Choices/Leave").has_focus())
	pad(JOY_BUTTON_A)
	assert_eq(game.mode, game.Mode.WALK)
	assert_eq(game.party.item_count(item), 0)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	await get_tree().process_frame
	await click(game.get_node("Dialogue/Choices/Take"))
	assert_eq(game.party.item_count(item), 1)
	await key(KEY_X)
	await key(KEY_X)
	await key(KEY_X)
	assert_string_contains(game.dialogue.line_label.text, "in my bag")
	assert_false(game.get_node("Dialogue/Choices").visible)
	await key(KEY_X)
	await key(KEY_X)
	guild_walk("LLLDDDDD")
	assert_eq(game.guild.room, game.guild.HALLWAY)
	guild_walk("RRRRRU")
	await key(KEY_X)
	assert_eq(game.guild.room, game.guild.STOICA)
	assert_true(game.guild.resident.visible)
	guild_walk("UUUU")
	assert_eq(game.guild.cell, Vector2i(7, 5))
	assert_eq(game.mode, game.Mode.WALK)
	assert_null(game.party.skills_for(stoica))
	await key(KEY_X)
	for speaker in ["YUI", "STOICA", "YUI", "STOICA"]:
		assert_eq(game.get_node("Dialogue/Speaker").text, speaker)
		if speaker == "STOICA":
			assert_same(game.dialogue.voice.stream, game.dialogue.voices[game.dialogue.STOICA][0])
		assert_null(game.party.skills_for(stoica))
		await key(KEY_X)
		await key(KEY_X)
	assert_string_contains(game.dialogue.line_label.text, "Stoica joined")
	assert_not_null(game.party.skills_for(stoica))
	assert_true(game.get_node("PartyStrip").cards.has(stoica))
	assert_eq(game.guild.followers.size(), 1)
	assert_same(game.guild.followers[0].sprite_frames, preload("res://assets/overworld/party/stoica.tres"))
	var stoica_cell: Vector2i = game.guild.followers[0].cell
	assert_eq(stoica_cell.distance_squared_to(game.guild.cat_cell), 1)
	assert_false(game.guild.resident.visible)
	await relaunch()
	await click(menu.choices.get_child(0))
	await click(slot_card(1))
	game = menu.game
	assert_eq(game.guild.room, game.guild.STOICA)
	assert_eq(game.party.item_count(item), 1)
	assert_not_null(game.party.skills_for(stoica))
	assert_false(game.guild.resident.visible)
	assert_true(game.guild.can_enter(Vector2i(7, 4)))
	assert_eq(game.guild.followers[0].cell, stoica_cell)


func test_arcade_bomb_hover_and_click_clear_distant_matches() -> void:
	profile.record_clear(&"classic", 1)
	await open_grid()
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	var bomb := 3 | ClassicRound.BOMB_FLAG
	data.cells.fill(0)
	data.cells[8 * 12 + 6] = bomb
	data.cells[-1] = 3
	data.cells[-5] = 1
	data._refresh_hint()
	var sprite: AtlasTexture = arcade.board.block_texture(bomb)
	assert_eq(sprite.region, Rect2(32, 0, 16, 16))
	assert_eq(sprite.atlas.get_size(), Vector2(64, 48))
	move_mouse(arcade.board.get_global_rect().get_center())
	assert_eq(arcade.board.hovered.size(), 2)
	await click(arcade.board)
	assert_eq(data.score, 200)
	assert_eq(data.cells.count(1), 1)
	assert_eq(data.bumps, 0)


func test_strategy_black_bomb_previews_square_and_raises_once() -> void:
	profile.record_clear(&"strategy", 1)
	await open_grid(1)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	data.black_bomb_radius = 2
	data.cells.fill(0)
	for y in range(6, 11):
		for x in range(4, 9):
			data.cells[y * 12 + x] = 1 + x % 4
	data.cells[8 * 12 + 6] = ClassicRound.BLACK_BOMB
	data._refresh_hint()
	var tray := data.incoming.duplicate()
	move_mouse(arcade.board.get_global_rect().get_center())
	assert_eq(arcade.board.hovered.size(), 25)
	await click(arcade.board)
	assert_eq(data.score, 3500)
	assert_eq(data.bumps, 1)
	assert_eq(data.cells.slice(-12), tray)
	assert_same(arcade.block_sound.stream, arcade.BLAST_SOUND)


func test_panic_drops_one_block_keeps_timed_rows_and_saves_its_own_unlock() -> void:
	profile.record_clear(&"panic", 1)
	await open_grid(2)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	assert_string_contains(arcade.get_node("Mode").text, "PANIC")
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("%RaiseHint").text, "drops one block")
	await click(arcade.close_book)
	var data: ClassicRound = arcade.round_data
	data.cells.fill(0)
	for x in range(4, 9):
		data.cells[8 * 12 + x] = 1
	var tray := data.incoming.duplicate()
	await click(arcade.board)
	assert_eq(data.score, 1500)
	assert_eq(data.bumps, 0)
	assert_eq(data.cells.count(0), data.cells.size() - 1)
	assert_gte(data.drop_index, data.cells.size() - 12)
	assert_gt(arcade.board.slide_time, 0.0)
	assert_false(arcade.board.rising)
	arcade.board._process(1.0)
	arcade._process(data.row_seconds)
	assert_eq(data.bumps, 1)
	assert_eq(data.drop_index, -1)
	assert_eq(data.cells.slice(-12), tray)
	data.bumps = data.settings.rows - 1
	await click(arcade.get_node("%Raise"))
	await relaunch()
	assert_eq(profile.levels_cleared(&"panic"), 2)
	assert_eq(profile.levels_cleared(&"classic"), 0)
	assert_eq(profile.levels_cleared(&"strategy"), 0)


func finish_tutorial_clears() -> void:
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	for step in 3:
		assert_eq(arcade.tutorial.step, step)
		assert_eq(data.hinted_cells.size(), 3 if step == 0 else 1)
		if data.hinted_cells.is_empty():
			return
		var index: int = data.hinted_cells.keys()[0]
		if step == 1:
			assert_eq(data.cells[index], arcade.Tutorial.BLUE_BOMB)
		elif step == 2:
			assert_eq(data.cells[index], ClassicRound.BLACK_BOMB)
		if data.drop_on_clear and step > 0:
			assert_eq(index, data.drop_index)
		var preview: PackedInt32Array = arcade.tutorial.blast_preview
		if step == 0:
			assert_true(preview.is_empty())
		else:
			var cell := Vector2i(index % 12, floori(index / 12.0))
			assert_eq(preview, data.group_at(cell))
			assert_gt(preview.size(), 1)
			assert_eq(arcade.board.preview_tiles.size(), preview.size())
			for affected in preview:
				assert_true(arcade.board.preview_tiles.has(affected))
				if affected != index:
					assert_true(data.group_at(Vector2i(affected % 12, floori(affected / 12.0))).is_empty())
		var expected_count := preview.size()
		var point: Vector2 = arcade.board.global_position + arcade.board._position_for(index) + Vector2(16, 16)
		move_mouse(point)
		for down in [true, false]:
			var press := InputEventMouseButton.new()
			press.button_index = MOUSE_BUTTON_LEFT
			press.position = point
			press.pressed = down
			viewport.push_input(press, true)
		arcade.board._process(1.0)
		if step > 0:
			assert_eq(data.last_clear_size, expected_count)
		assert_eq(data.bumps, step + 1 if data.rise_on_clear else 0)
		await get_tree().process_frame
	assert_eq(arcade.tutorial.step, 3)
	assert_true(arcade.board.preview_tiles.is_empty())
	assert_eq(arcade.get_node("%Raise").disabled, arcade.style.id == &"shuffle")


func test_tutorials_are_repeatable_guided_and_unlock_regular_levels() -> void:
	for index in 3:
		await open_grid(index)
		var grid = menu.choices.get_child(0)
		assert_string_contains(grid.get_child(0).accessibility_name, "tutorial")
		assert_true(grid.get_child(1).disabled)
		await click(grid.get_child(0))
		var arcade = menu.game
		var style: ArcadeStyle = arcade.style
		var start: PackedByteArray = arcade.round_data.cells.duplicate()
		var tray: PackedByteArray = arcade.round_data.incoming.duplicate()
		assert_true(arcade.get_node("Lesson").visible)
		var shade: ColorRect = arcade.get_node("FocusShade")
		assert_true(shade.visible)
		assert_eq(shade.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_gt(arcade.get_node("Lesson").z_index, shade.z_index)
		await click(arcade.get_node("%Help"))
		assert_false(shade.visible)
		await click(arcade.close_book)
		assert_true(shade.visible)
		assert_true(arcade.get_node("%Raise").disabled)
		arcade._process(100.0)
		await key(KEY_SPACE)
		assert_eq(arcade.round_data.bumps, 0)
		assert_eq(arcade.round_data.clear_at(Vector2i(1, 15)), 0)
		assert_eq(arcade.round_data.cells, start)
		await finish_tutorial_clears()
		var focus: Rect2 = shade.material.get_shader_parameter("target")
		assert_true(focus.encloses(arcade.get_node("IncomingFrame").get_rect()))
		assert_true(focus.encloses(arcade.get_node("%Raise").get_rect()))
		var after: PackedByteArray = arcade.round_data.cells.duplicate()
		await click(arcade.get_node("%Restart"))
		assert_eq(arcade.round_data.cells, start)
		assert_eq(arcade.round_data.incoming, tray)
		assert_eq(arcade.round_data.score, 0)
		await finish_tutorial_clears()
		assert_eq(arcade.round_data.cells, after)
		if style.rise_on_clear:
			await key(KEY_SPACE)
		else:
			arcade._process(arcade.round_data.row_seconds)
		assert_eq(arcade.round_data.state, ClassicRound.State.WON)
		assert_false(shade.visible)
		assert_eq(profile.levels_cleared(style.id), 1)
		await click(arcade.get_node("%PlayAgain"))
		await click(menu.choices.get_child(0).get_child(1))
		assert_null(menu.game.tutorial)
		assert_false(menu.game.get_node("FocusShade").visible)
		assert_false(menu.game.get_node("Lesson").visible)
		assert_eq(menu.game.round_data.settings.rows, 22)
		await relaunch()


func test_puzzle_retries_the_picture_and_unlocks_only_on_a_full_clear() -> void:
	await open_grid(3)
	var grid: GridContainer = menu.choices.get_child(0)
	assert_string_contains(grid.get_child(0).accessibility_name, "Flower")
	assert_true(grid.get_child(1).disabled)
	await click(grid.get_child(0))
	var arcade = menu.game
	var opening: PackedByteArray = arcade.round_data.cells.duplicate()
	assert_false(arcade.get_node("IncomingFrame").visible)
	assert_false(arcade.get_node("%Raise").visible)
	assert_false(arcade.get_node("%LimitLine").visible)
	assert_true(arcade.get_node("%Hint").visible)
	await key(KEY_SPACE)
	assert_eq(arcade.round_data.cells, opening)
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("%Goal").text, "5 clicks")
	await click(arcade.close_book)
	await play_picture([0, 62, 53, 89, 113])
	assert_eq(arcade.get_node("%Bumps").text, "0 / 5")
	assert_eq(arcade.get_node("%ModalTitle").text, "Out of clicks!")
	assert_eq(profile.levels_cleared(&"puzzle"), 0)
	await click(arcade.get_node("%PlayAgain"))
	assert_eq(arcade.round_data.cells, opening)
	assert_eq(arcade.get_node("%Bumps").text, "5 / 5")
	await play_picture([0, 113, 136, 110])
	assert_eq(arcade.round_data.state, ClassicRound.State.WON)
	assert_true(arcade.overlay.visible)
	await click(arcade.get_node("%PlayAgain"))
	assert_false(menu.choices.get_child(0).get_child(1).disabled)
	await relaunch()
	assert_eq(profile.levels_cleared(&"puzzle"), 1)
	assert_eq(profile.levels_cleared(&"classic"), 0)


func play_picture(moves: Array) -> void:
	var board = menu.game.board
	for index in moves:
		var point: Vector2 = board.global_position + board._position_for(index) + Vector2(16, 16)
		await click_at(point)
		board._process(1.0)


func test_relapse_guides_both_ends_and_pushes_one_pair_per_input() -> void:
	await open_grid(4)
	await click(menu.choices.get_child(0).get_child(0))
	var arcade = menu.game
	var top: PackedByteArray = arcade.round_data.risers.incoming.duplicate()
	assert_true(arcade.top_button.disabled)
	await click(arcade.top_button)
	await key(KEY_SPACE)
	arcade._process(100.0)
	assert_eq(arcade.round_data.bumps, 0)
	await finish_tutorial_clears()
	assert_false(arcade.top_button.disabled)
	await click(arcade.get_node("%Restart"))
	assert_eq(arcade.round_data.risers.incoming, top)
	await finish_tutorial_clears()
	await click(arcade.top_button)
	assert_eq(arcade.round_data.state, ClassicRound.State.WON)
	assert_eq(arcade.round_data.cells.slice(0, 12), top)
	assert_eq(profile.levels_cleared(&"relapse"), 1)
	await click(arcade.get_node("%PlayAgain"))
	await click(menu.choices.get_child(0).get_child(1))
	arcade = menu.game
	var game: ClassicRound = arcade.round_data
	assert_eq(game.settings.rows, 22)
	assert_eq(game.settings.rise_speed, 8.5)
	assert_false(arcade.get_node("%LimitLine").visible)
	arcade._process(game.row_seconds * 0.5)
	assert_gt(arcade.top_reveal.size.x, 0.0)
	assert_eq(arcade.top_reveal.size.x, arcade.reveal.size.x)
	await click(arcade.get_node("%Help"))
	assert_true(arcade.top_button.disabled)
	assert_string_contains(arcade.guide.get_node("%Goal").text, "22 row pairs")
	await click(arcade.close_book)
	for button in [arcade.top_button, arcade.get_node("%TrayButton"), arcade.get_node("%Raise")]:
		var before := game.bumps
		var lower := game.incoming.duplicate()
		top = game.risers.incoming.duplicate()
		await click(button)
		assert_eq(game.bumps, before + 1)
		assert_eq(game.cells.slice(0, 12), top)
		assert_eq(game.cells.slice(-12), lower)
		assert_true(arcade.board.rising)
	await key(KEY_SPACE)
	assert_eq(game.bumps, 4)
	assert_eq(game.risers.smallest_gap, 2)
	assert_eq(game.state, ClassicRound.State.PLAYING)
	await key(KEY_SPACE)
	assert_eq(game.state, ClassicRound.State.LOST)
	assert_eq(arcade.get_node("%ModalTitle").text, "Collision!")
	await click(arcade.get_node("%PlayAgain"))
	game = arcade.round_data
	assert_eq(game.bumps, 0)
	game.bumps = game.settings.rows - 1
	arcade._process(game.row_seconds)
	await relaunch()
	assert_eq(profile.levels_cleared(&"relapse"), 2)
	assert_eq(profile.levels_cleared(&"classic"), 0)


func test_shuffle_tutorial_ends_with_a_real_clear_and_saves_its_own_progress() -> void:
	await click(menu.choices.get_child(1))
	var card: Button = menu.choices.get_child(0).get_child(7)
	assert_string_contains(card.accessibility_name, "Shuffle")
	assert_string_contains(card.accessibility_name, "each clear")
	assert_true(menu.get_node("Page/Body").get_global_rect().encloses(card.get_global_rect()))
	await click(card)
	var grid: GridContainer = menu.choices.get_child(0)
	assert_eq(grid.get_child_count(), 12)
	assert_true(grid.get_child(1).disabled)
	await click(grid.get_child(0))
	var arcade = menu.game
	assert_false(arcade.get_node("%Raise").visible)
	assert_false(arcade.get_node("%TrayButton").visible)
	await finish_tutorial_clears()
	var after: PackedByteArray = arcade.round_data.cells.duplicate()
	await click(arcade.get_node("%Restart"))
	await finish_tutorial_clears()
	var data: ClassicRound = arcade.round_data
	assert_eq(data.cells, after)
	assert_false(arcade.get_node("FocusShade").visible)
	await key(KEY_SPACE)
	await click(arcade.get_node("IncomingFrame"))
	assert_eq(data.bumps, 3)
	assert_true(data.hinted_cells.is_empty())
	await play_picture([data._best_group[0]])
	assert_eq(data.bumps, 4)
	assert_eq(data.state, ClassicRound.State.WON)
	await relaunch()
	assert_eq(profile.levels_cleared(&"shuffle"), 1)
	assert_eq(profile.levels_cleared(&"strategy"), 0)


func test_shuffle_waits_for_clears_and_freezes_the_turn_during_help_and_pause() -> void:
	profile.record_clear(&"shuffle", 1)
	await open_grid(7)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var board = arcade.board
	var data: ClassicRound = arcade.round_data
	board.set_process(false)
	assert_eq(data.settings.rows, 22)
	assert_eq(arcade.reveal.size.x, board.size.x)
	assert_false(arcade.is_processing())
	await key(KEY_SPACE)
	await click(arcade.get_node("IncomingFrame"))
	assert_eq(data.bumps, 0)
	var tray := data.incoming.duplicate()
	var point: Vector2 = board.global_position + board._position_for(data._best_group[0]) + Vector2(16, 16)
	await click_at(point)
	assert_eq(data.bumps, 1)
	assert_eq(data.shuffle.before.slice(-12), tray)
	assert_gt(board.slide_time, board.SLIDE_TIME)
	board._process(board.SLIDE_TIME + 0.1)
	var remaining: float = board.slide_time
	await click_at(point)
	await key(KEY_P)
	board._process(1.0)
	assert_eq(board.slide_time, remaining)
	await key(KEY_P)
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("%RaiseHint").text, "shuffle")
	board._process(1.0)
	assert_eq(board.slide_time, remaining)
	await click(arcade.close_book)
	board._process(1.0)
	assert_eq(board.slide_time, 0.0)
	assert_eq(data.bumps, 1)
	await click(arcade.get_node("%Restart"))
	assert_eq(arcade.round_data.bumps, 0)
	assert_true(arcade.round_data.shuffle.before.is_empty())


func test_gravity_tutorial_lets_you_play_through_the_first_flip() -> void:
	await click(menu.choices.get_child(1))
	var card: Button = menu.choices.get_child(0).get_child(6)
	assert_string_contains(card.accessibility_name, "Gravity")
	assert_string_contains(card.accessibility_name, "10 turns")
	assert_true(menu.get_node("Page/Body").get_global_rect().encloses(card.get_global_rect()))
	await click(card)
	var grid: GridContainer = menu.choices.get_child(0)
	assert_eq(grid.get_child_count(), 12)
	assert_true(grid.get_child(1).disabled)
	await click(grid.get_child(0))
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	var tray: Panel = arcade.get_node("IncomingFrame")
	var frame: Panel = arcade.get_node("BoardFrame")
	assert_gt(tray.position.y, frame.get_rect().end.y)
	assert_eq(data.settings.rows, 11)
	assert_eq(arcade.reveal.size.x, arcade.board.size.x)
	await key(KEY_SPACE)
	assert_eq(data.bumps, 0)
	await finish_tutorial_clears()
	await click(arcade.get_node("%TrayButton"))
	assert_false(arcade.get_node("FocusShade").visible)
	assert_eq(data.bumps, 4)
	await key(KEY_SPACE)
	arcade.board._process(1)
	await play_picture([180])
	assert_eq(data.bumps, 6)
	assert_gt(data.last_clear_size, 2)
	for i in 3:
		await key(KEY_SPACE)
	assert_string_contains(arcade.get_node("Lesson/Title").text, "next turn")
	await click(arcade.get_node("%Raise"))
	arcade.board._process(1)
	await get_tree().process_frame
	assert_eq(data.bumps, 10)
	assert_true(data.pushing_down)
	assert_lt(tray.get_rect().end.y, frame.position.y)
	assert_string_contains(arcade.get_node("%Raise").accessibility_name, "top")
	var row := data.incoming.duplicate()
	await click(arcade.get_node("%TrayButton"))
	assert_eq(data.bumps, 11)
	assert_eq(data.cells.slice(0, 12), row)
	assert_eq(data.state, ClassicRound.State.WON)
	await relaunch()
	assert_eq(profile.levels_cleared(&"gravity"), 1)
	assert_eq(profile.levels_cleared(&"strategy"), 0)


func test_gravity_pause_guide_and_restart_during_a_flip() -> void:
	profile.record_clear(&"gravity", 1)
	await open_grid(6)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	var board = arcade.board
	var tray: Panel = arcade.get_node("IncomingFrame")
	var start := tray.position
	board.set_process(false)
	arcade._process(999.0)
	assert_eq(data.bumps, 0)
	assert_eq(data.settings.rows, 22)
	for i in 10:
		await key(KEY_SPACE)
	assert_true(data.pushing_down)
	assert_eq(board.flip_remaining, 1.0)
	board._process(board.SLIDE_TIME + board.FLIP_TIME / 2)
	assert_almost_eq(board.flip_remaining, 0.5, 0.001)
	await key(KEY_P)
	board._process(2)
	await key(KEY_SPACE)
	assert_eq(data.bumps, 10)
	assert_almost_eq(board.flip_remaining, 0.5, 0.001)
	await key(KEY_P)
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("Cover/Rows/LimitHint").text, "10 turns")
	board._process(2)
	assert_almost_eq(board.flip_remaining, 0.5, 0.001)
	await click(arcade.close_book)
	await click(arcade.get_node("%Restart"))
	assert_eq(arcade.round_data.bumps, 0)
	assert_false(arcade.round_data.pushing_down)
	assert_eq(board.flip_remaining, 0.0)
	assert_eq(tray.position, start)
	assert_string_contains(arcade.get_node("Lesson/Title").text, "10 turns")


func test_gravity_warns_at_the_bottom_then_returns_to_bottom_pushes_after_retry() -> void:
	profile.record_clear(&"gravity", 1)
	await open_grid(6)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var data: ClassicRound = arcade.round_data
	var line: ColorRect = arcade.get_node("%LimitLine")
	for i in 13:
		await key(KEY_SPACE)
	assert_eq(data.bumps, 13)
	assert_true(line.visible)
	assert_eq(line.get_rect().end.y, arcade.board.size.y)
	assert_string_contains(arcade.get_node("Lesson/Tip").text, "red line")
	await key(KEY_SPACE)
	assert_eq(data.state, ClassicRound.State.LOST)
	assert_string_contains(arcade.get_node("%ModalBody").text, "bottom")
	await click(arcade.get_node("%PlayAgain"))
	assert_false(line.visible)
	assert_eq(line.position.y, 0.0)
	data = arcade.round_data
	data.bumps = 19
	data.cells.fill(1)
	await click(arcade.board)
	assert_eq(data.bumps, 20)
	assert_false(data.pushing_down)
	assert_string_contains(arcade.get_node("%Raise").accessibility_name, "bottom")
	assert_string_contains(arcade.get_node("Lesson/Title").text, "2 turns left")
	await key(KEY_SPACE)
	await key(KEY_SPACE)
	assert_eq(data.state, ClassicRound.State.WON)
	await relaunch()
	assert_eq(profile.levels_cleared(&"gravity"), 2)
	assert_eq(profile.levels_cleared(&"strategy"), 0)


func test_slider_tutorial_moves_from_the_start_and_unlocks_its_own_levels() -> void:
	await click(menu.choices.get_child(1))
	var card: Button = menu.choices.get_child(0).get_child(5)
	assert_string_contains(card.accessibility_name, "Slider")
	assert_true(menu.get_node("Page/Body").get_global_rect().encloses(card.get_global_rect()))
	await click(card)
	var grid: GridContainer = menu.choices.get_child(0)
	assert_true(grid.get_child(1).disabled)
	await click(grid.get_child(0))
	var arcade = menu.game
	arcade.set_process(false)
	await click(arcade.get_node("%Restart"))
	var data: ClassicRound = arcade.round_data
	var opening := data.cells.duplicate()
	arcade._process(0.25)
	assert_eq(arcade.board._position_for(159).x, 92.0)
	arcade._process(29.75)
	await key(KEY_SPACE)
	assert_ne(data.cells, opening)
	assert_eq(data.slider.distance, 15.0)
	assert_eq(data.elapsed, 0.0)
	assert_eq(data.bumps, 0)
	await finish_tutorial_clears()
	arcade._process(2)
	assert_eq(data.slider.distance, 16.0)
	assert_eq(data.bumps, 0)
	await click(arcade.get_node("%Restart"))
	assert_eq(arcade.round_data.cells, opening)
	assert_eq(arcade.round_data.slider.distance, 0.0)
	await finish_tutorial_clears()
	await key(KEY_SPACE)
	assert_eq(profile.levels_cleared(&"slider"), 1)
	await click(arcade.get_node("%PlayAgain"))
	await click(menu.choices.get_child(0).get_child(1))
	arcade = menu.game
	data = arcade.round_data
	assert_eq(data.settings.rows, 22)
	assert_eq(data.settings.rise_speed, 8.5)
	data.bumps = data.settings.rows - 1
	arcade._process(data.row_seconds)
	assert_eq(data.state, ClassicRound.State.WON)
	await relaunch()
	assert_eq(profile.levels_cleared(&"slider"), 2)
	assert_eq(profile.levels_cleared(&"classic"), 0)


func test_slider_freezes_mid_slide_and_refreshes_stationary_hover_hints_and_clicks() -> void:
	profile.record_clear(&"slider", 1)
	await open_grid(5)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var board = arcade.board
	arcade.set_process(false)
	board.set_process(false)
	var data: ClassicRound = arcade.round_data
	data.slider = ClassicRound.SlidingRows.new()
	data.cells.fill(0)
	for x in 12:
		data.cells[180 + x] = 2 + x % 2
	for index in [170, 184, 185]:
		data.cells[index] = 1
	data.score = 500
	var point: Vector2 = board.global_position + Vector2(3.5, 14.5) * 32
	move_mouse(point)
	assert_true(board.hovered.is_empty())
	arcade._process(0.25)
	var pos: Vector2 = board._position_for(170)
	assert_eq(pos.x, 68.0)
	assert_eq(board._position_for(184).x, 124.0)
	assert_eq(board.slide_time, 0.0)
	await key(KEY_P)
	arcade._process(10)
	board._process(10)
	assert_eq(board._position_for(170), pos)
	assert_eq(data.slider.distance, 0.125)
	await key(KEY_P)
	arcade._process(1.6)
	assert_eq(board.hovered.size(), 3)
	assert_eq(board.slide_time, 0.0)
	assert_eq(arcade.get_node("%Hint").text, "150")
	await click(arcade.get_node("%Hint"))
	assert_eq(data.hinted_cells.size(), 3)
	await click_at(point)
	assert_eq(data.score, 650)
	assert_true(data.hinted_cells.is_empty())
	await click(arcade.get_node("%Help"))
	assert_string_contains(arcade.guide.get_node("Cover/Rows/LimitHint").text, "wrap")
	arcade._process(10)
	assert_almost_eq(data.slider.distance, 0.925, 0.00001)
	await click(arcade.close_book)
	await key(KEY_SPACE)
	assert_eq(data.bumps, 1)


func test_slider_wrapped_fragments_and_stationary_pointer_target_the_visible_tile() -> void:
	profile.record_clear(&"slider", 1)
	await open_grid(5)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	var board = arcade.board
	arcade.set_process(false)
	var data: ClassicRound = arcade.round_data
	data.slider = ClassicRound.SlidingRows.new()
	data.cells.fill(0)
	for x in 12:
		data.cells[180 + x] = 2 + x % 2
	for index in [177, 178, 179]:
		data.cells[index] = 1
	data.cells[180] = ClassicRound.BOMB_FLAG | 4
	data._refresh_hint()
	var left: Vector2 = board.global_position + Vector2(3, 464)
	var right: Vector2 = board.global_position + Vector2(381, 464)
	move_mouse(left)
	assert_true(board.hovered.is_empty())
	arcade._process(0.375)
	assert_eq(board.pointer_cell, Vector2i(11, 14))
	assert_eq(board.hovered.size(), 3)
	move_mouse(right)
	assert_eq(board.pointer_cell, Vector2i(11, 14))
	move_mouse(right + Vector2(0, 32))
	assert_eq(board.pointer_cell, Vector2i(0, 15))
	assert_eq(board.hovered, PackedInt32Array([180]))
	await click_at(left)
	assert_eq(data.last_clear_size, 3)
	assert_eq(data.score, 300)
	assert_lt(arcade.pop.position.x, board.global_position.x)
	assert_eq(data.cells[180], ClassicRound.BOMB_FLAG | 4)


func test_slider_can_tap_a_falling_bomb_on_the_wrapped_side() -> void:
	profile.record_clear(&"slider", 1)
	await open_grid(5)
	await click(menu.choices.get_child(0).get_child(1))
	var arcade = menu.game
	arcade.set_process(false)
	var data: ClassicRound = arcade.round_data
	data.slider = ClassicRound.SlidingRows.new()
	data.cells.fill(0)
	data.cells[179] = ClassicRound.BOMB_FLAG | 4
	data.cells[191] = 1
	data.cells[181] = 2
	arcade._process(1.04)
	assert_eq(data.slider.falls, {180: 1})
	var point: Vector2 = arcade.board.global_position + Vector2(380, 464)
	move_mouse(point)
	assert_eq(arcade.board.hovered, PackedInt32Array([180]))
	await click_at(point)
	assert_eq(data.score, 100)
	assert_true(data.slider.falls.is_empty())
	assert_eq(data.cells.count(0), 190)


func test_battle_mode_setup_victory_defeat_and_exit_leave_all_saves_untouched() -> void:
	for slot in range(1, profile.SLOT_COUNT + 1):
		assert_true(profile.save_story(slot, {"line": slot, "party": StoryParty.new().snapshot()}))
	profile.record_clear(&"classic", 1)
	var before := profile.data.duplicate(true)
	var saved := FileAccess.get_file_as_bytes(save_path)
	await click(menu.choices.get_child(2))
	var practice = menu.game
	var picker: Control = practice.picker
	assert_true(menu.get_node("MenuMusic").playing)
	await click(practice.regions["Mountain"])
	await click(practice.cards["Alpha Wolf"])
	await click(picker.get_node("Configure"))
	var panel: Control = practice.panel
	await click(panel.member_buttons[StoryParty.Character.STOICA])
	await click(panel.get_node("Presets").get_child(1))
	await click(panel.opening)
	await click(panel.difficulty)
	await click(panel.specials)
	await click(panel.rescue)
	await click(panel.seed_input)
	for character in "13x7":
		var typed := InputEventKey.new()
		typed.unicode = character.unicode_at(0)
		typed.keycode = typed.unicode as Key
		typed.pressed = true
		viewport.push_input(typed, true)
	await click(panel.get_node("Battle"))
	var fight = practice.battle
	assert_true(menu.get_node("MenuMusic").stream_paused)
	assert_eq(fight.random_seed, 137)
	assert_eq(fight.enemy_title, "Alpha Wolf")
	assert_true(fight.party.special_ready(StoryParty.Character.STOICA))
	assert_eq(fight.party.member_hp(StoryParty.Character.YUI), 50)
	assert_eq(fight.round_data.damage_dealt, 1)
	assert_eq(fight.round_data.max_health, 216)
	assert_false(fight.allow_kuro_rescue)
	# Finish by clicking a real match, including the Panic drop and result overlay.
	fight.round_data.health = 1
	var index: int = fight.round_data._best_group[0]
	var width: int = fight.round_data.settings.grid_x
	var cell := Vector2(index % width, floori(float(index) / width))
	await click_at(fight.board.get_global_transform() * ((cell + Vector2(0.5, 0.5)) * fight.TILE))
	assert_eq(fight.round_data.state, ClassicRound.State.WON)
	await click(fight.get_node("%PlayAgain"))
	fight = practice.battle
	assert_eq(fight.round_data.health, 215)
	fight.round_data.state = ClassicRound.State.LOST
	fight._sync_controls()
	await get_tree().process_frame
	await click(fight.get_node("Overlay/Note/Summary/ChangeSetup"))
	assert_true(panel.visible)
	assert_false(menu.get_node("MenuMusic").stream_paused)
	await click(panel.get_node("Battle"))
	await click(practice.battle.get_node("%Escape"))
	assert_true(picker.visible)
	assert_true(practice.cards["Alpha Wolf"].has_focus())
	assert_eq(practice.candidates.size(), 3)
	await click(picker.get_node("Battle"))
	practice.battle.round_data.state = ClassicRound.State.FLED
	practice.battle._sync_controls()
	await get_tree().process_frame
	await click(practice.battle.get_node("Overlay/Note/Summary/ChooseEnemy"))
	assert_true(picker.visible)
	await key(KEY_ESCAPE)
	assert_null(menu.game)
	assert_true(menu.choices.get_child(2).has_focus())
	assert_eq(profile.data, before)
	assert_eq(FileAccess.get_file_as_bytes(save_path), saved)


func test_battle_mode_has_keyboard_and_controller_focus_routes() -> void:
	var body: Rect2 = menu.get_node("Page/Body").get_global_rect()
	for choice in menu.choices.get_children():
		assert_true(body.encloses(choice.get_global_rect()))
	await key(KEY_DOWN)
	for button in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]:
		for down in [true, false]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.pressed = down
			viewport.push_input(event, true)
		await get_tree().process_frame
	assert_not_null(menu.game)
	if not menu.game:
		return
	var practice = menu.game
	assert_true(practice.cards["Fern Slime"].has_focus())
	for i in 7:
		await key(KEY_DOWN)
	assert_eq(practice.setup.opponent, "Alpha Wolf")
	assert_gt(practice.get_node("Page/Picker/Scroll").scroll_vertical, 0)
	await key(KEY_RIGHT)
	assert_true(practice.get_node("Page/Picker/Battle").has_focus())
	await key(KEY_ENTER)
	assert_not_null(practice.battle)
