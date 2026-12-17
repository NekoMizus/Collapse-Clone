extends GutTest

const Demo := preload("res://game/main.tscn")
var game


func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(896, 720)
	add_child_autofree(viewport)
	viewport.notify_mouse_entered()
	game = Demo.instantiate()
	viewport.add_child(game)
	# Drive the row clock explicitly in these input tests.
	game.set_process(false)
	# Container layout is deferred. Click the toolbar after its buttons are placed.
	await get_tree().process_frame


func move_to(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	game.get_viewport().push_input(event, true)


func click_at(point: Vector2) -> void:
	move_to(point)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		game.get_viewport().push_input(event, true)


func press_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		game.get_viewport().push_input(event, true)


func test_horde_hover_and_click_produce_a_visible_sweep_score() -> void:
	game.round_data.cells.fill(0)
	for i in range(180, 183):
		game.round_data.cells[i] = 4
	var origin: Vector2 = game.board.global_position
	move_to(origin + Vector2(16, 496))
	assert_eq(game.board.hovered.size(), 3)
	move_to(origin + Vector2(112, 496))
	assert_eq(game.board.hovered.size(), 0)
	click_at(origin + Vector2(16, 496))
	assert_eq(game.get_node("%Score").text, "1,300")
	assert_string_contains(game.get_node("%Pop").text, "Sweep")
	assert_eq(game.board.hovered.size(), 0)
	press_key(KEY_P)
	assert_false(game.pop_motion.is_running())
	press_key(KEY_ESCAPE)
	assert_true(game.pop_motion.is_running())


func test_tray_reveal_can_be_forced_and_pause_blocks_board_actions() -> void:
	game._process(4.0)
	assert_eq(game.get_node("%Reveal").size.x, 192.0)
	var tray: Button = game.get_node("%TrayButton")
	click_at(tray.global_position + Vector2(310, 16))
	assert_eq(game.round_data.bumps, 1)
	assert_eq(game.get_node("%Reveal").size.x, 0.0)
	var pause_button: Button = game.get_node("%Pause")
	click_at(pause_button.get_global_rect().get_center())
	assert_eq(game.round_data.state, ClassicRound.State.PAUSED)
	assert_false(game.get_node("%Overlay").visible)
	assert_eq(pause_button.icon, preload("res://assets/ui/play.png"))
	var slide_before: float = game.board.slide_time
	game.board._process(1.0)
	assert_eq(game.board.slide_time, slide_before)
	game._process(10.0)
	click_at(tray.global_position + Vector2(310, 16))
	press_key(KEY_SPACE)
	assert_eq(game.round_data.bumps, 1)
	assert_eq(game.get_node("%Reveal").size.x, 0.0)
	click_at(pause_button.get_global_rect().get_center())
	assert_eq(game.round_data.state, ClassicRound.State.PLAYING)
	assert_eq(pause_button.icon, preload("res://assets/ui/pause.png"))
	game._process(4.0)
	assert_eq(game.get_node("%Reveal").size.x, 192.0)
	var raise_button: Button = game.get_node("%Raise")
	click_at(raise_button.get_global_rect().get_center())
	assert_eq(game.round_data.bumps, 2)


func test_clearing_each_character_plays_its_cue_before_another_block_takes_its_place() -> void:
	var names := ["patricia", "riku", "stoica", "yui"]
	var tile: Vector2 = game.board.global_position + Vector2(176, 496)
	var player: AudioStreamPlayer = game.block_sound
	for index in names.size():
		game.round_data.cells.fill(0)
		var bottom := (ClassicRound.ROWS - 1) * ClassicRound.COLUMNS + 5
		for offset in 3:
			game.round_data.cells[bottom - offset] = index + 1
		game.round_data.cells[bottom - ClassicRound.COLUMNS] = (index + 1) % names.size() + 1
		game.board.reset_view(game.round_data)
		move_to(tile)
		assert_false(player.playing)
		click_at(tile)
		assert_true(player.playing)
		assert_eq(player.stream.resource_path, "res://assets/audio/%s.wav" % names[index])
		player.stop()
		game.board._process(1.0)
		click_at(tile) # The single remaining face cannot clear.
		assert_true(player.playing)
		assert_eq(player.stream, preload("res://assets/audio/miss.wav"))
		player.stop()


func test_clear_sound_pitch_tracks_group_size_even_on_sweeps() -> void:
	var tile: Vector2 = game.board.global_position + game.board.size - Vector2(16, 16)
	var counts := [4, 9, 15, ClassicRound.COLUMNS * ClassicRound.ROWS, 3]
	var pitches := [1.122462, 2.0, 4.0, 4.0, 1.0]
	for i in counts.size():
		var cells: PackedByteArray = game.round_data.cells
		cells.fill(0)
		for offset in counts[i]:
			cells[cells.size() - 1 - offset] = 2
		game.board.reset_view(game.round_data)
		click_at(tile)
		assert_true(game.round_data.last_sweep)
		assert_almost_eq(game.block_sound.pitch_scale, pitches[i], 0.0001, "%d blocks" % counts[i])


func test_an_unclearable_pair_plays_one_fixed_pitch_miss_only_during_play() -> void:
	var cells: PackedByteArray = game.round_data.cells
	cells.fill(0)
	var row := (ClassicRound.ROWS - 1) * ClassicRound.COLUMNS
	for x in 9:
		cells[row + x] = 1
	cells[row + 10] = 2
	cells[row + 11] = 2
	game.board.reset_view(game.round_data)
	var tile: Vector2 = game.board.global_position + Vector2(16, 496)
	click_at(tile)
	var player: AudioStreamPlayer = game.block_sound
	assert_eq(player.pitch_scale, 2.0)
	player.stop()
	var pair := tile + Vector2(6 * 32, 0)
	watch_signals(game.board)
	click_at(pair) # The pair is still sliding toward the center.
	game.board._process(1.0)
	click_at(tile) # Now empty.
	move_to(pair)
	press_key(KEY_P)
	click_at(pair)
	assert_false(player.playing)
	assert_signal_not_emitted(game.board, "clear_rejected")
	press_key(KEY_P)
	click_at(pair)
	assert_signal_emit_count(game.board, "clear_rejected", 1)
	assert_eq(player.stream, preload("res://assets/audio/miss.wav"))
	assert_true(player.playing)
	assert_eq(player.pitch_scale, 1.0)
	assert_eq(game.round_data.score, 900)
	assert_eq(game.round_data.cells.count(2), 2)


func test_paused_board_ignores_clears_and_restart_begins_a_fresh_round() -> void:
	game._raise_row()
	game.board._process(1.0)
	game._process(3.0)
	game.round_data.cells.fill(0)
	for i in range(180, 186):
		game.round_data.cells[i] = 4
	var tile: Vector2 = game.board.global_position + Vector2(16, 496)
	move_to(tile)
	press_key(KEY_P)
	click_at(tile)
	assert_eq(game.round_data.cells.count(4), 6)
	assert_eq(game.round_data.score, 0)
	assert_false(game.block_sound.playing)
	click_at(game.get_node("%Restart").get_global_rect().get_center())
	assert_eq(game.round_data.state, ClassicRound.State.PLAYING)
	assert_eq(game.round_data.cells.count(0), 156)
	assert_eq(game.round_data.bumps, 0)
	assert_eq(game.round_data.elapsed, 0.0)
	assert_eq(game.get_node("%Pause").icon, preload("res://assets/ui/pause.png"))


func test_last_safe_bump_shows_limit_then_loss_screen() -> void:
	for i in 13:
		game._raise_row()
	assert_true(game.get_node("%LimitLine").visible)
	game._raise_row()
	assert_eq(game.get_node("%ModalTitle").text, "Stack overflow!")
	assert_true(game.get_node("%Overlay").visible)
	click_at(game.get_node("%Restart").get_global_rect().get_center())
	assert_eq(game.round_data.state, ClassicRound.State.PLAYING)
	assert_false(game.get_node("%Overlay").visible)


func test_book_blocks_gameplay_then_resumes_at_the_same_time() -> void:
	game._process(3.5)
	var book: Button = game.get_node("%Help")
	var original: PackedByteArray = game.round_data.cells.duplicate()
	click_at(book.get_global_rect().get_center())
	assert_true(game.guide.visible)
	assert_true(game.close_book.has_focus())
	game._process(12.0)
	press_key(KEY_P)
	click_at(game.get_node("%Restart").get_global_rect().get_center())
	click_at(game.get_node("%Raise").get_global_rect().get_center())
	assert_true(game.guide.visible)
	assert_eq(game.round_data.state, ClassicRound.State.PAUSED)
	assert_eq(game.round_data.cells, original)
	assert_eq(game.round_data.elapsed, 3.5)
	assert_eq(game.round_data.bumps, 0)
	press_key(KEY_ESCAPE)
	assert_false(game.guide.visible)
	assert_true(book.has_focus())
	assert_eq(game.round_data.state, ClassicRound.State.PLAYING)
	game._process(4.5)
	assert_eq(game.round_data.bumps, 1)


func test_closing_book_preserves_a_manual_pause_or_finished_round() -> void:
	var book: Button = game.get_node("%Help")
	press_key(KEY_P)
	click_at(book.get_global_rect().get_center())
	assert_true(game.guide.visible)
	click_at(game.close_book.get_global_rect().get_center())
	assert_false(game.guide.visible)
	assert_eq(game.round_data.state, ClassicRound.State.PAUSED)
	press_key(KEY_P)
	for i in 14:
		game._raise_row()
	click_at(book.get_global_rect().get_center())
	assert_true(game.guide.visible)
	press_key(KEY_ESCAPE)
	assert_false(game.guide.visible)
	assert_true(game.get_node("%Overlay").visible)
	assert_eq(game.round_data.state, ClassicRound.State.LOST)
