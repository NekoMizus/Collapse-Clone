extends GutTest

const Puzzle := preload("res://game/arcade/puzzle_round.gd")
const STYLE := preload("res://game/arcade/styles/puzzle.tres")
const State := ClassicRound.State

# Zero-based indices on the settled board before each click, read left to right.
const SOLUTIONS := {
	"Flower": [0, 113, 136, 110],
	"Valentine": [0, 76, 148, 173],
	"Ribbon": [37, 0, 170, 173],
	"Crown": [0, 89, 113, 181, 172],
	"Rocket": [51, 0, 137, 148, 172],
	"Toadstool": [0, 108, 16, 119, 112, 149],
	"Cupcake": [63, 64, 125, 147, 24, 173],
	"Parade": [144, 147, 150, 117, 117, 117, 117],
	"Butterfly": [0, 146, 88, 152, 91, 89, 172],
	"Lantern": [50, 99, 74, 76, 135, 161, 1],
	"Castle": [72, 111, 65, 73, 79, 159, 113, 184],
	"Gumballs": [134, 110, 75, 87, 108, 119, 149, 149, 100, 74, 147, 136, 173],
}


func play(puzzle: Puzzle, moves: Array) -> void:
	for index: int in moves:
		var cell := Vector2i(index % ClassicRound.COLUMNS, floori(index / float(ClassicRound.COLUMNS)))
		var before := puzzle.clicks_left
		assert_gt(puzzle.clear_at(cell), 0, "%s at %s" % [puzzle.picture.title, cell])
		assert_eq(puzzle.clicks_left, before - 1)


func test_every_picture_starts_full_and_has_a_winning_route() -> void:
	assert_eq(STYLE.level_count, Puzzle.Puzzles.LEVELS.size())
	assert_eq(STYLE.level_count, SOLUTIONS.size())
	for level in range(1, STYLE.level_count + 1):
		var puzzle := Puzzle.new(level, STYLE.rules_for(level))
		var title: String = puzzle.picture.title
		assert_eq(puzzle.picture.rows.size(), ClassicRound.ROWS, title)
		for row: String in puzzle.picture.rows:
			assert_eq(row.length(), ClassicRound.COLUMNS, title)
		assert_eq(puzzle.cells.size(), ClassicRound.COLUMNS * ClassicRound.ROWS, title)
		for block in puzzle.cells:
			if not ClassicRound.block_kind(block) in [1, 2, 3, 4] or ClassicRound.is_bomb(block):
				fail_test("Invalid block in " + title)
				return
		play(puzzle, SOLUTIONS[title])
		assert_eq(puzzle.state, State.WON, title)
		assert_eq(puzzle.cells.count(0), puzzle.cells.size(), title)
		assert_gte(puzzle.clicks_left, 0, title)
		assert_eq(puzzle.score, puzzle.cells.size() * ClassicRound.BLOCK_POINTS + ClassicRound.SWEEP_BONUS)


func test_time_manual_raises_and_misses_never_change_the_picture_or_spend_clicks() -> void:
	var puzzle := Puzzle.new(9, STYLE.rules_for(9))
	var opening := puzzle.cells.duplicate()
	var clicks := puzzle.clicks_left
	puzzle.advance(600.0)
	puzzle.bump()
	assert_eq(puzzle.clear_at(Vector2i(3, 1)), 0) # Isolated butterfly antenna.
	puzzle.toggle_pause()
	assert_eq(puzzle.clear_at(Vector2i.ZERO), 0)
	puzzle.toggle_pause()
	assert_eq(puzzle.cells, opening)
	assert_true(puzzle.incoming.is_empty())
	assert_eq(puzzle.state, State.PLAYING)
	assert_eq(puzzle.clicks_left, clicks)
	play(puzzle, [0])
	assert_eq(puzzle.clear_at(Vector2i.ZERO), 0)
	assert_eq(puzzle.clicks_left, clicks - 1)


func test_last_click_wins_only_if_it_empties_the_board() -> void:
	var puzzle := Puzzle.new(3, STYLE.rules_for(3))
	play(puzzle, [0, 109, 170, 173])
	assert_eq(puzzle.clicks_left, 0)
	assert_eq(puzzle.state, State.LOST)
	assert_eq(puzzle.cells.count(0), puzzle.cells.size() - 8)
	assert_false(puzzle.can_buy_hint())
	var retry := Puzzle.new(3, STYLE.rules_for(3))
	play(retry, SOLUTIONS.Ribbon)
	assert_eq(retry.clicks_left, 0)
	assert_eq(retry.state, State.WON)


func test_no_matches_loses_even_with_clicks_left() -> void:
	var puzzle := Puzzle.new(6, STYLE.rules_for(6))
	play(puzzle, [16, 85, 36, 47, 123, 149])
	assert_eq(puzzle.clicks_left, 1)
	assert_eq(puzzle.cells.count(0), puzzle.cells.size() - 6)
	assert_eq(puzzle.state, State.LOST)
	assert_eq(puzzle.clear_at(Vector2i(5, 15)), 0)
	assert_false(puzzle.can_buy_hint())


func test_hint_costs_ten_times_classic_for_the_same_board_and_no_clicks() -> void:
	var puzzle := Puzzle.new(2, STYLE.rules_for(2))
	assert_false(puzzle.buy_hint())
	play(puzzle, [0, 76])
	var classic := ClassicRound.new(0, STYLE.base_rules)
	classic.cells = puzzle.cells.duplicate()
	classic._refresh_hint()
	assert_eq(puzzle.hint_price, 10 * classic.hint_price)
	var before := puzzle.score
	var clicks := puzzle.clicks_left
	assert_true(puzzle.buy_hint())
	assert_eq(puzzle.score, before - 10 * classic.hint_price)
	assert_true(puzzle.hinted_cells.has(148))
	assert_false(puzzle.buy_hint())
	assert_eq(puzzle.clicks_left, clicks)
