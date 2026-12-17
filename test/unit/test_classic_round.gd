extends GutTest

var game: ClassicRound


func before_each() -> void:
	game = ClassicRound.new(1234)


func put(x: int, y: int, kind: int) -> void:
	game.cells[y * ClassicRound.COLUMNS + x] = kind


func test_three_full_opening_rows_with_an_available_move() -> void:
	var has_move := false
	for y in ClassicRound.ROWS:
		for x in ClassicRound.COLUMNS:
			var tile := game.cells[y * ClassicRound.COLUMNS + x]
			if y < 13:
				assert_eq(tile, 0)
			else:
				assert_between(tile, 1, 4)
				has_move = has_move or not game.group_at(Vector2i(x, y)).is_empty()
	assert_true(has_move)
	assert_eq(game.bumps, 0)
	assert_eq(game.score, 0)


func test_diagonals_pairs_and_neighboring_flat_array_indices_do_not_count() -> void:
	game.cells.fill(0)
	put(1, 12, 2)
	put(2, 13, 2)
	put(3, 14, 2)
	put(4, 14, 2)
	put(11, 13, 1)
	put(0, 14, 1)
	put(1, 14, 1)
	var original := game.cells.duplicate()
	for pos in [Vector2i(2, 13), Vector2i(4, 14), Vector2i(0, 14), Vector2i(-1, 13), Vector2i(12, 13)]:
		assert_eq(game.clear_at(pos), 0)
	assert_eq(game.cells, original)
	assert_eq(game.score, 0)


func test_clear_follows_turns_scores_each_block_once_and_settles_in_order() -> void:
	game.cells.fill(0)
	put(0, 13, 3)
	put(0, 14, 4)
	put(0, 15, 1)
	put(1, 15, 1)
	put(1, 14, 1)
	put(2, 14, 1)
	put(10, 15, 1) # Disconnected member of the same color.
	assert_eq(game.clear_at(Vector2i(0, 15)), 400)
	assert_eq(game.score, 400)
	assert_false(game.last_sweep)
	assert_eq(game.cells[14 * 12 + 5], 3)
	assert_eq(game.cells[15 * 12 + 5], 4)
	assert_eq(game.cells[15 * 12 + 6], 1)
	assert_eq(game.cells.count(0), 189)


func test_sweep_adds_bonus_once_and_keeps_incoming_row() -> void:
	game.cells.fill(0)
	for x in 3:
		put(x, 15, 4)
	var preview := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i(1, 15)), 1300)
	assert_true(game.last_sweep)
	assert_eq(game.clear_at(Vector2i(1, 15)), 0)
	assert_eq(game.score, 1300)
	assert_eq(game.incoming, preview)
	assert_eq(game.state, ClassicRound.State.PLAYING)


func test_manual_bump_sends_full_preview_and_restarts_row_clock() -> void:
	var previous := game.cells.duplicate()
	var preview := game.incoming.duplicate()
	game.advance(2.5)
	game.bump()
	assert_eq(game.cells.slice(0, 180), previous.slice(12))
	assert_eq(game.cells.slice(180), preview)
	assert_eq(game.bumps, 1)
	assert_eq(game.elapsed, 0.0)
	assert_eq(game.score, 0)


func test_clock_bumps_on_deadline_and_carries_remainder() -> void:
	game.advance(7.75)
	assert_eq(game.bumps, 0)
	game.advance(0.5)
	assert_eq(game.bumps, 1)
	assert_almost_eq(game.elapsed, 0.25, 0.001)


func test_pause_freezes_raising_clearing_and_preview_until_resume() -> void:
	game.advance(3.0)
	var original := game.cells.duplicate()
	game.toggle_pause()
	game.advance(20)
	game.bump()
	assert_eq(game.clear_at(Vector2i(1, 15)), 0)
	assert_eq(game.cells, original)
	assert_eq(game.elapsed, 3.0)
	assert_eq(game.bumps, 0)
	game.toggle_pause()
	game.advance(5)
	assert_eq(game.bumps, 1)


func test_filling_top_row_is_safe_until_the_following_bump() -> void:
	for i in 13:
		game.bump()
	assert_eq(game.state, ClassicRound.State.PLAYING)
	assert_eq(game.cells.count(0), 0)
	game.bump()
	assert_eq(game.state, ClassicRound.State.LOST)
	assert_eq(game.bumps, 13)
	game.toggle_pause()
	game.advance(60)
	assert_eq(game.state, ClassicRound.State.LOST)


func test_twentieth_successful_bump_wins_and_round_stops() -> void:
	for i in 19:
		game.cells.fill(0)
		game.bump()
		assert_eq(game.state, ClassicRound.State.PLAYING)
	game.advance(8)
	assert_eq(game.bumps, 20)
	assert_eq(game.state, ClassicRound.State.WON)
	var final_cells := game.cells.duplicate()
	game.bump()
	game.advance(30)
	game.toggle_pause()
	assert_eq(game.cells, final_cells)
	assert_eq(game.state, ClassicRound.State.WON)


func test_overflow_on_the_final_bump_loses() -> void:
	game.bumps = 19
	put(11, 0, 1)
	game.advance(8)
	assert_eq(game.state, ClassicRound.State.LOST)
	assert_eq(game.bumps, 19)
