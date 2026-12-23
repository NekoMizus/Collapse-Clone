extends GutTest

const STYLE := preload("res://game/arcade/styles/gravity.tres")
const STRATEGY := preload("res://game/arcade/styles/strategy.tres")
const State := ClassicRound.State
const W := ClassicRound.COLUMNS
const H := ClassicRound.ROWS
const FLOOR := (H - 1) * W

var game: ClassicRound


func before_each() -> void:
	game = ClassicRound.new(42, STYLE.rules_for(2), ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.rise_on_clear = STYLE.rise_on_clear
	game.flip_gravity = STYLE.flip_gravity


func test_gravity_waits_like_strategy_and_only_successful_pushes_count() -> void:
	assert_eq(game.settings.rows, STRATEGY.rules_for(2).rows)
	assert_eq(STYLE.rules_for(12).rise_speed, STRATEGY.rules_for(12).rise_speed)
	for turn in 9:
		game.bump()
		assert_false(game.pushing_down)
		assert_false(game.just_flipped)
	game.advance(999.0)
	game.score = game.hint_price
	assert_true(game.buy_hint())
	assert_eq(game.clear_at(Vector2i.ZERO), 0)
	game.toggle_pause()
	game.bump()
	game.toggle_pause()
	assert_eq(game.bumps, 9)
	assert_false(game.pushing_down)
	game.cells.fill(1)
	game.cells[FLOOR] |= ClassicRound.BOMB_FLAG
	var row := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i(0, H - 1)), W * H * 100 + 1000)
	assert_true(game.last_sweep)
	assert_eq(game.bumps, 10)
	assert_true(game.pushing_down)
	assert_true(game.just_flipped)
	assert_eq(game.cells.slice(0, W), row)
	assert_eq(game.cells.count(0), FLOOR)
	assert_true(game.hinted_cells.is_empty())


func test_tenth_row_joins_before_columns_change_ends_and_new_matches_are_hinted() -> void:
	game.bumps = 9
	game.cells.fill(0)
	var heart := ClassicRound.shaped_block(1, ClassicRound.Shape.HEART, true)
	game.cells[FLOOR - W] = heart
	game.cells[FLOOR] = 2
	game.cells[FLOOR + 1] = 1
	for x in W:
		game.incoming[x] = 3 + x % 2
	game.incoming[2] = 1
	game.black_bomb_radius = 1
	game.incoming[5] = ClassicRound.BLACK_BOMB
	game.bump()
	assert_eq(game.cells.slice(0, 3), PackedByteArray([heart, 1, 1]))
	assert_eq(game.cells[W], 2)
	assert_eq(game.cells[2 * W], 3)
	assert_eq(game.cells[W + 1], 4)
	assert_eq(game.cells[5], ClassicRound.BLACK_BOMB)
	assert_eq(game.cells.count(0), FLOOR - 3)
	assert_eq(game.moved_from[0], FLOOR - 2 * W)
	assert_eq(game.moved_from[2 * W], FLOOR)
	assert_eq(game.horde_colors.slice(0, 3), PackedByteArray([1, 1, 1]))
	assert_eq(game.hint_price, 150)
	game.score = 150
	assert_true(game.buy_hint())
	assert_eq(game.hinted_cells.size(), 3)
	assert_eq(game.clear_at(Vector2i(2, 0)), 300)
	assert_eq(game.bumps, 11)
	assert_true(game.pushing_down)
	assert_false(game.just_flipped)


func test_top_clear_packs_upward_and_toward_center_before_pushing_down() -> void:
	game.bumps = 10
	game.cells.fill(0)
	game.cells[0] = 2
	game.cells[W] = 1
	game.cells[2 * W] = 1
	game.cells[3 * W] = 1
	game.cells[4 * W] = 3
	game.cells[W - 1] = 4
	var row := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i(0, 2)), 300)
	assert_eq(game.cells.slice(0, W), row)
	assert_eq(game.cells[W + 5], 2)
	assert_eq(game.cells[2 * W + 5], 3)
	assert_eq(game.cells[W + 6], 4)
	assert_eq(game.cells.count(0), FLOOR - 3)


func test_cycle_repeats_every_ten_turns_without_changing_the_deal() -> void:
	var strategy := ClassicRound.new(42, STRATEGY.rules_for(12), ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.settings.rows = strategy.settings.rows
	for turn in range(1, 43):
		assert_eq(game.incoming, strategy.incoming)
		game.cells.fill(0)
		strategy.cells.fill(0)
		var row := game.incoming.duplicate()
		game.bump()
		strategy.bump()
		var top := turn in range(10, 20) or turn in range(30, 40)
		assert_eq(game.pushing_down, top)
		assert_eq(game.just_flipped, turn in [10, 20, 30, 40])
		assert_eq(game.cells.slice(0, W) if top else game.cells.slice(-W), row)
	assert_eq(game.state, State.WON)
	assert_eq(game.bumps, 42)
	assert_false(strategy.pushing_down)


func test_twentieth_push_carries_uneven_columns_back_to_the_floor() -> void:
	game.bumps = 19
	game.cells.fill(0)
	game.cells[1] = 1
	game.cells[W + 1] = 2
	game.cells[2] = ClassicRound.BLACK_BOMB
	var row := game.incoming.duplicate()
	game.bump()
	assert_false(game.pushing_down)
	assert_eq(game.cells[FLOOR + 1], 2)
	assert_eq(game.cells[FLOOR - W + 1], 1)
	assert_eq(game.cells[FLOOR - 2 * W + 1], row[1])
	assert_eq(game.cells[FLOOR + 2], ClassicRound.BLACK_BOMB)
	assert_eq(game.cells[FLOOR - W + 2], row[2])
	assert_eq(game.moved_from[FLOOR + 1], 2 * W + 1)
	game.bump()
	assert_eq(game.cells[FLOOR - W + 1], 2)


func test_blocked_bottom_loses_before_flip_even_at_the_goal() -> void:
	game.settings.rows = 20
	game.bumps = 19
	game.cells.fill(0)
	for y in H:
		game.cells[y * W + 2] = 1
	assert_true(game.limit_row_occupied())
	var before := game.cells.duplicate()
	game.bump()
	assert_eq(game.state, State.LOST)
	assert_eq(game.bumps, 19)
	assert_eq(game.cells, before)
	assert_true(game.pushing_down)


func test_clearing_full_column_rescues_last_push_and_flips_on_a_win() -> void:
	game.settings.rows = 20
	game.bumps = 19
	game.cells.fill(2)
	var row := game.incoming.duplicate()
	assert_gt(game.clear_at(Vector2i.ZERO), 0)
	assert_eq(game.state, State.WON)
	assert_eq(game.bumps, 20)
	assert_false(game.pushing_down)
	assert_eq(game.cells.slice(-W), row)
