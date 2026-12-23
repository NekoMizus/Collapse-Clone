extends GutTest

const STYLE := preload("res://game/arcade/styles/relapse.tres")
const State := ClassicRound.State
const W := ClassicRound.COLUMNS
const MID := 8 * W

var game: ClassicRound


func before_each() -> void:
	game = ClassicRound.new(42, STYLE.rules_for(2), ClassicRound.BlockSet.SUITS_WITH_BLANKS, STYLE.two_sided)


func test_opening_and_timed_push_move_both_stacks_exactly_one_row() -> void:
	assert_eq(game.risers.smallest_gap, 10)
	var before := game.cells.duplicate()
	assert_eq(before.slice(0, 3 * W).count(0), 0)
	assert_eq(before.slice(-3 * W).count(0), 0)
	assert_eq(before.count(0), 10 * W)
	var top := game.risers.incoming.duplicate()
	var bottom := game.incoming.duplicate()
	assert_eq(top.size(), W)
	assert_ne(top, bottom)
	game.advance(game.row_seconds * 0.75)
	assert_eq(game.cells, before)
	game.toggle_pause()
	game.advance(100)
	game.bump()
	assert_eq(game.cells, before)
	game.toggle_pause()
	game.advance(game.row_seconds * 0.5)
	assert_eq(game.bumps, 1)
	assert_almost_eq(game.elapsed, game.row_seconds * 0.25, 0.0001)
	assert_eq(game.cells.slice(0, W), top)
	assert_eq(game.cells.slice(W, MID), before.slice(0, MID - W))
	assert_eq(game.cells.slice(MID, -W), before.slice(MID + W))
	assert_eq(game.cells.slice(-W), bottom)
	assert_ne(game.risers.incoming, top)
	assert_ne(game.incoming, bottom)


func test_gravity_and_column_packing_are_independent_at_each_end() -> void:
	game.cells.fill(0)
	for x in 3:
		game.cells[x] = 1
	game.cells[W] = 2
	game.cells[2 * W] = 3
	game.cells[-W + 11] = 4
	game.cells[-2 * W + 11] = 2
	game.risers.measure(game.cells)
	assert_eq(game.clear_at(Vector2i.ZERO), 300)
	assert_eq(game.cells[5], 2)
	assert_eq(game.cells[W + 5], 3)
	assert_eq(game.cells[-W + 6], 4)
	assert_eq(game.cells[-2 * W + 6], 2)
	assert_eq(game.moved_from[5], W)
	assert_eq(game.moved_from[15 * W + 6], 15 * W + 11)
	assert_eq(game.bumps, 0)


func test_color_bomb_reaches_both_stacks_but_neither_tray() -> void:
	game.cells.fill(0)
	game.cells[0] = ClassicRound.BOMB_FLAG | 1
	game.cells[-1] = 1
	game.cells[-2] = 2
	game.risers.measure(game.cells)
	var top := game.risers.incoming.duplicate()
	var bottom := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i.ZERO), 200)
	assert_eq(game.cells[-W + 6], 2)
	assert_eq(game.risers.incoming, top)
	assert_eq(game.incoming, bottom)


func fill_column(x: int, upper: int, lower: int) -> void:
	for y in upper:
		game.cells[y * W + x] = 1
	for y in lower:
		game.cells[-(y + 1) * W + x] = 2


func test_each_stack_can_pass_the_middle_where_the_other_leaves_room() -> void:
	game.cells.fill(0)
	fill_column(5, 9, 4)
	fill_column(6, 4, 9)
	game.risers.incoming.fill(3)
	game.incoming.fill(4)
	game.risers.measure(game.cells)
	game.bump()
	assert_eq(game.state, State.PLAYING)
	assert_eq(game.risers.smallest_gap, 1)
	assert_eq(game.cells[9 * W + 5], 1)
	assert_eq(game.cells[6 * W + 6], 2)
	assert_true(game.risers.from_top(9 * W + 5))
	assert_false(game.risers.from_top(6 * W + 6))
	assert_eq(game.clear_at(Vector2i(5, 9)), 1300)
	assert_eq(game.risers.smallest_gap, 5)
	assert_eq(game.state, State.PLAYING)


func test_two_spaces_mean_contact_on_the_next_push_even_at_the_goal() -> void:
	game.advance(4 * game.row_seconds)
	assert_eq(game.risers.smallest_gap, 2)
	assert_eq(game.state, State.PLAYING)
	game.bumps = game.settings.rows - 1
	var before := game.cells.duplicate()
	game.bump()
	assert_eq(game.state, State.LOST)
	assert_eq(game.cells, before)
	assert_eq(game.bumps, game.settings.rows - 1)


func test_one_space_loses_without_overwriting_either_stack() -> void:
	game.cells.fill(0)
	fill_column(6, 11, 4)
	game.risers.measure(game.cells)
	var before := game.cells.duplicate()
	game.bump()
	assert_eq(game.state, State.LOST)
	assert_eq(game.cells, before)


func test_can_rescue_a_column_and_survive_the_final_pair() -> void:
	game.cells.fill(0)
	fill_column(5, 10, 5)
	game.risers.measure(game.cells)
	game._refresh_hint()
	game.score = game.hint_price
	assert_true(game.buy_hint())
	assert_eq(game.hinted_cells.size(), 10)
	assert_eq(game.clear_at(Vector2i(5, 9)), 1000)
	assert_eq(game.risers.smallest_gap, 11)
	game.bumps = game.settings.rows - 1
	game.bump()
	assert_eq(game.state, State.WON)
	assert_eq(game.bumps, game.settings.rows)


func test_inward_column_shift_can_bring_the_stacks_into_contact() -> void:
	game.cells.fill(0)
	fill_column(4, 11, 0)
	fill_column(5, 3, 5)
	game.cells[5] = 3
	game.cells[W + 5] = 3
	game.cells[2 * W + 5] = 3
	game.risers.measure(game.cells)
	assert_eq(game.clear_at(Vector2i(5, 0)), 300)
	assert_eq(game.state, State.LOST)
	assert_eq(game.risers.smallest_gap, 0)
	assert_eq(game.cells.count(0), game.cells.size() - 16)


func test_shift_that_would_overlap_keeps_all_uncleared_blocks() -> void:
	game.cells.fill(0)
	fill_column(4, 12, 0)
	fill_column(5, 0, 6)
	for y in 3:
		game.cells[y * W + 5] = 3
	game.risers.measure(game.cells)
	assert_eq(game.clear_at(Vector2i(5, 0)), 300)
	assert_eq(game.state, State.LOST)
	assert_eq(game.cells.count(0), game.cells.size() - 18)
	assert_true(game.moved_from.is_empty())
