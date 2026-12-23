extends GutTest

const STYLE := preload("res://game/arcade/styles/shuffle.tres")
const STRATEGY := preload("res://game/arcade/styles/strategy.tres")
const State := ClassicRound.State
const W := ClassicRound.COLUMNS
const H := ClassicRound.ROWS
const FLOOR := (H - 1) * W

var game: ClassicRound


func before_each() -> void:
	game = ClassicRound.new(42, STYLE.rules_for(2), ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.enable_shuffle()


func sorted_blocks(cells: PackedByteArray) -> PackedByteArray:
	var blocks := cells.duplicate()
	blocks.sort()
	return blocks


func test_only_successful_clears_can_change_the_board() -> void:
	game.cells[0] = 2
	var opening := game.cells.duplicate()
	var tray := game.incoming.duplicate()
	game.advance(999.0)
	game.bump()
	game.score = game.hint_price
	assert_true(game.buy_hint())
	assert_eq(game.clear_at(Vector2i.ZERO), 0)
	game.toggle_pause()
	assert_eq(game.clear_at(Vector2i(0, H - 1)), 0)
	game.toggle_pause()
	assert_eq(game.bumps, 0)
	assert_eq(game.elapsed, 0.0)
	assert_eq(game.cells, opening)
	assert_eq(game.incoming, tray)
	assert_true(game.shuffle.before.is_empty())


func test_shuffle_preserves_strategy_outline_and_every_block_including_the_new_row() -> void:
	var strategy := ClassicRound.new(42, STRATEGY.rules_for(2), ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	strategy.rise_on_clear = true
	assert_eq(game.cells, strategy.cells)
	assert_eq(game.incoming, strategy.incoming)
	game.cells.fill(0)
	game.cells[FLOOR] = ClassicRound.shaped_block(2, ClassicRound.Shape.HEART, true)
	game.cells[FLOOR - W] = ClassicRound.BLACK_BOMB
	game.cells[FLOOR - W * 2] = 4
	game.cells[FLOOR + 8] = 2 | ClassicRound.BOMB_FLAG
	for x in range(3, 6):
		game.cells[FLOOR + x] = 1
	strategy.cells = game.cells.duplicate()
	var tap := Vector2i(4, H - 1)
	assert_eq(strategy.clear_at(tap), 300)
	assert_eq(game.clear_at(tap), 300)
	assert_eq(game.bumps, 1)
	assert_eq(game.incoming, strategy.incoming)
	assert_eq(game.shuffle.before, strategy.cells)
	assert_ne(game.cells.slice(FLOOR), strategy.cells.slice(FLOOR))
	assert_eq(sorted_blocks(game.cells), sorted_blocks(strategy.cells))
	assert_eq(game.cells.find(0, FLOOR), -1)
	for i in range(FLOOR - W * 3, FLOOR):
		assert_eq(game.cells[i] == 0, strategy.cells[i] == 0)
	var check := ClassicRound.new(1, game.settings)
	check.cells = game.cells.duplicate()
	check._refresh_hint()
	assert_eq(game.horde_colors, check.horde_colors)
	assert_eq(game.hint_price, check.hint_price)


func test_bomb_sweeps_leave_playable_rows_with_the_same_deal_as_strategy() -> void:
	var strategy := ClassicRound.new(42, STRATEGY.rules_for(12), ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.settings.rows = STYLE.rules_for(12).rows
	assert_eq(game.settings.rows, strategy.settings.rows)
	for turn in game.settings.rows:
		var tray := game.incoming.duplicate()
		assert_eq(tray, strategy.incoming)
		strategy.cells.fill(0)
		strategy.bump()
		game.cells.fill(0)
		game.cells[FLOOR] = ClassicRound.BLACK_BOMB if turn % 2 else 1 | ClassicRound.BOMB_FLAG
		assert_eq(game.clear_at(Vector2i(0, H - 1)), 1100)
		assert_true(game.last_sweep)
		assert_eq(game.bumps, turn + 1)
		assert_true(game.hinted_cells.is_empty())
		assert_eq(game.cells.count(0), FLOOR)
		assert_eq(sorted_blocks(game.cells.slice(FLOOR)), sorted_blocks(tray))
		if turn + 1 < game.settings.rows:
			assert_true(game.buy_hint())
			var index: int = game.hinted_cells.keys()[0]
			assert_false(game.group_at(Vector2i(index % W, H - 1)).is_empty())
	assert_eq(game.state, State.WON)


func test_dead_deal_regroups_existing_suits_and_blanks_without_filling_gaps() -> void:
	game.cells.fill(0)
	var heart := ClassicRound.shaped_block(1, ClassicRound.Shape.HEART, true)
	game.cells[FLOOR - W + 6] = heart
	for x in W:
		game.cells[FLOOR + x] = 1 + x % 4
	var before := sorted_blocks(game.cells)
	game._refresh_hint()
	assert_eq(game.hint_price, 0)
	game.shuffle.make_match(game.cells, W)
	assert_false(game.shuffle.no_moves)
	game._refresh_hint()
	assert_gt(game.hint_price, 0)
	assert_eq(sorted_blocks(game.cells), before)
	assert_eq(game.cells.count(heart), 1)
	assert_ne(game.cells[FLOOR - W + 6], 0)


func test_unmatchable_custom_row_ends_the_round_without_changing_colors() -> void:
	var rules := STYLE.rules_for(2)
	rules.grid_x = 3
	game = ClassicRound.new(42, rules)
	game.enable_shuffle()
	game.cells.fill(1)
	game.incoming = PackedByteArray([2, 3, 4])
	assert_gt(game.clear_at(Vector2i.ZERO), 0)
	assert_true(game.shuffle.no_moves)
	assert_eq(game.state, State.LOST)
	assert_eq(sorted_blocks(game.cells.slice(-3)), PackedByteArray([2, 3, 4]))


func test_overflow_on_last_clear_loses_before_shuffling() -> void:
	game.bumps = game.settings.rows - 1
	game.cells.fill(0)
	for y in H:
		game.cells[y * W] = 1
	for x in range(1, 4):
		game.cells[FLOOR + x] = 2
	assert_eq(game.clear_at(Vector2i(1, H - 1)), 300)
	assert_eq(game.state, State.LOST)
	assert_eq(game.bumps, game.settings.rows - 1)
	assert_true(game.shuffle.before.is_empty())
