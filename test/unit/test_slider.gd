extends GutTest

const STYLE := preload("res://game/arcade/styles/slider.tres")
const SlidingRows := ClassicRound.SlidingRows
const W := ClassicRound.COLUMNS
const FLOOR := (ClassicRound.ROWS - 1) * W

var game: ClassicRound


func make_round(rules: ClassicSettings) -> ClassicRound:
	var data := ClassicRound.new(42, rules, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	data.slider = SlidingRows.new()
	return data


func before_each() -> void:
	game = make_round(STYLE.rules_for(2))


func test_opposing_rows_wrap_whole_blocks_without_touching_the_tray_or_score() -> void:
	var rules := STYLE.rules_for(2)
	rules.grid_x = 5
	rules.grid_y = 4
	game = make_round(rules)
	game.cells.fill(2)
	var blank := ClassicRound.shaped_block(4, ClassicRound.Shape.CLUB, true)
	game.cells[4] = blank
	game.cells[5] = ClassicRound.BLACK_BOMB
	game.cells[14] = 1 | ClassicRound.BOMB_FLAG
	game.cells[15] = 3
	var tray := game.incoming.duplicate()
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_eq(game.cells[0], blank)
	assert_eq(game.cells[9], ClassicRound.BLACK_BOMB)
	assert_eq(game.cells[10], 1 | ClassicRound.BOMB_FLAG)
	assert_eq(game.cells[19], 3)
	assert_eq(game.incoming, tray)
	assert_eq(game.bumps, 0)
	assert_eq(game.score, 0)
	assert_eq(game.elapsed, SlidingRows.SHIFT_SECONDS)


func test_one_space_gap_catches_a_block_halfway_across_the_seam() -> void:
	# The top block would land on support again if only the endpoint were checked.
	game.cells.fill(0)
	game.cells[FLOOR - 1] = 3
	game.cells[-1] = 1
	game.cells[FLOOR + 1] = 2
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_eq(game.slider.halfway[FLOOR], 3)
	assert_eq(game.slider.first_falls, {FLOOR: 1})
	assert_eq(game.cells.slice(-2), PackedByteArray([1, 3]))
	assert_eq(game.cells[FLOOR], 2)
	assert_eq(game.cells.count(0), game.cells.size() - 3)
	assert_true(game.slider.second_falls.is_empty())


func test_end_of_slide_drops_through_multiple_gaps_without_packing_columns() -> void:
	game.cells.fill(0)
	for x in [2, 3]:
		game.cells[FLOOR + x] = 1
		game.cells[FLOOR - W + x] = 2
	game.cells[FLOOR + 4] = 1
	game.cells[FLOOR - 2 * W + 3] = 4
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_true(game.slider.first_falls.is_empty())
	assert_eq(game.cells.slice(FLOOR + 1, FLOOR + 5), PackedByteArray([1, 1, 1, 2]))
	assert_eq(game.cells.slice(FLOOR - W + 2, FLOOR - W + 4), PackedByteArray([4, 2]))
	assert_eq(game.cells.count(0), game.cells.size() - 6)
	assert_eq(game.slider.second_falls.size(), 2)


func test_hint_and_groups_follow_new_neighbors_but_do_not_match_across_edges() -> void:
	game.cells.fill(0)
	for x in W:
		game.cells[FLOOR + x] = 2 + x % 2
	game.cells[FLOOR + 4] = 1
	game.cells[FLOOR + 5] = 1
	game.cells[FLOOR - W + 2] = 1
	game.score = 1000
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_eq(game.group_at(Vector2i(3, 14)).size(), 3)
	assert_eq(game.hint_price, 150)
	assert_true(game.buy_hint())
	assert_eq(game.hinted_cells.size(), 3)
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_true(game.hinted_cells.is_empty())
	assert_eq(game.hint_price, 0)
	assert_eq(game.score, 850)
	assert_eq(game.horde_colors[FLOOR - W + 4], 0)
	game.cells.fill(0)
	for x in 3:
		game.cells[FLOOR + x] = 1
	game.advance(SlidingRows.SHIFT_SECONDS)
	assert_true(game.group_at(Vector2i(0, 15)).is_empty())
	assert_false(game.can_buy_hint())


func test_manual_rise_keeps_slide_time_and_pause_freezes_both_clocks() -> void:
	game.advance(1.5)
	game.toggle_pause()
	var before := game.cells.duplicate()
	game.advance(30)
	game.bump()
	assert_eq(game.cells, before)
	assert_eq(game.elapsed, 1.5)
	assert_eq(game.slider.time_left, 0.5)
	game.toggle_pause()
	var row := game.incoming.duplicate()
	game.bump()
	assert_eq(game.cells.slice(-W), row)
	game.advance(0.5)
	assert_eq(game.cells.slice(-W), row.slice(1) + row.slice(0, 1))
	assert_eq(game.elapsed, 0.5)
	assert_eq(game.bumps, 1)


func test_tied_rise_goes_first_and_winning_or_losing_stops_slides() -> void:
	game.settings.rise_speed = 30
	game.settings.rows = 2
	var row := game.incoming.duplicate()
	game.advance(2.0)
	assert_eq(game.cells.slice(-W), row.slice(1) + row.slice(0, 1))
	row = game.incoming.duplicate()
	game.advance(20)
	assert_eq(game.state, ClassicRound.State.WON)
	assert_eq(game.cells.slice(-W), row)
	assert_eq(game.slider.shifts, 1)
	game = make_round(game.settings)
	game.cells[0] = 1
	game.advance(20)
	assert_eq(game.state, ClassicRound.State.LOST)
	assert_eq(game.cells[0], 1)
	assert_eq(game.slider.shifts, 0)


func test_long_frame_matches_small_steps_with_independent_clocks() -> void:
	game.settings.rise_speed = 24
	var split := make_round(game.settings)
	game.advance(10)
	for i in 600:
		split.advance(1.0 / 60.0)
	assert_eq(game.bumps, 4)
	assert_eq(game.slider.shifts, 5)
	assert_eq(game.cells, split.cells)
	assert_almost_eq(game.slider.time_left, split.slider.time_left, 0.00001)
	assert_almost_eq(game.elapsed, split.elapsed, 0.00001)
