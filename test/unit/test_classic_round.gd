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


func test_horde_colors_include_pairs_and_mixed_shapes_and_refresh_after_clear() -> void:
	game.cells.fill(0)
	put(0, 15, 1)
	put(1, 15, ClassicRound.shaped_block(1, ClassicRound.Shape.CLUB, true))
	put(1, 14, ClassicRound.shaped_block(1, ClassicRound.Shape.HEART))
	put(2, 15, 2)
	put(3, 15, 2)
	for x in range(4, 8):
		put(x, 15, 3)
	game._refresh_hint()
	assert_eq(game.horde_colors.count(1), 3)
	assert_eq(game.horde_colors.count(2), 2)
	assert_eq(game.horde_colors.count(3), 4)
	assert_true(game.group_at(Vector2i(2, 15)).is_empty())
	assert_eq(game.clear_at(Vector2i(2, 15)), 0)
	game.clear_at(Vector2i(0, 15))
	assert_eq(game.horde_colors, game.cells)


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


func raise_test_row(row: PackedByteArray) -> void:
	game.cells.fill(0)
	game.incoming = row
	game.bump()


func test_hint_selects_the_highest_reward_and_breaks_ties_in_reading_order() -> void:
	raise_test_row(PackedByteArray([1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4]))
	game.score = 500
	var original := game.cells.duplicate()
	assert_eq(game.hint_price, 200)
	assert_true(game.buy_hint())
	assert_eq(game.hinted_cells.size(), 4)
	for x in range(3, 7):
		assert_true(game.hinted_cells.has(15 * ClassicRound.COLUMNS + x))
	assert_eq(game.score, 300)
	assert_false(game.buy_hint())
	assert_eq(game.score, 300)
	assert_eq(game.cells, original)


func test_sweep_hint_costs_half_the_full_clear_reward_and_accepts_exact_balance() -> void:
	raise_test_row(PackedByteArray([0, 0, 0, 0, 4, 4, 4, 0, 0, 0, 0, 0]))
	assert_eq(game.hint_price, 650)
	game.score = 649
	assert_false(game.buy_hint())
	assert_eq(game.score, 649)
	assert_true(game.hinted_cells.is_empty())
	game.score = 650
	game.toggle_pause()
	assert_false(game.buy_hint())
	game.toggle_pause()
	assert_true(game.buy_hint())
	assert_eq(game.score, 0)
	assert_eq(game.clear_at(Vector2i(5, 15)), 1300)
	assert_eq(game.hint_price, 0)
	assert_true(game.hinted_cells.is_empty())


func test_board_with_only_pairs_and_singles_offers_no_hint() -> void:
	raise_test_row(PackedByteArray([1, 1, 2, 3, 2, 2, 4, 4, 3, 2, 1, 3]))
	game.score = 500
	assert_eq(game.horde_colors.slice(-12), PackedByteArray([1, 1, 0, 0, 2, 2, 4, 4, 0, 0, 0, 0]))
	assert_eq(game.hint_price, 0)
	assert_false(game.buy_hint())
	assert_eq(game.score, 500)


func test_acceleration_counts_manual_and_timed_rows_and_uses_new_interval_immediately() -> void:
	var settings := ClassicSettings.new()
	settings.grid_x = 7
	settings.grid_y = 20
	settings.rise_speed = 12.0
	settings.rise_increase = 3.0
	settings.rows = 11
	game = ClassicRound.new(1234, settings)
	assert_eq(game.cells.size(), 140)
	assert_eq(game.incoming.size(), 7)
	for i in 4:
		game.bump()
	game.advance(9.25) # Row five takes five seconds, then row six takes four.
	assert_eq(game.bumps, 6)
	assert_almost_eq(game.elapsed, 0.25, 0.0001)
	assert_eq(game.row_seconds, 4.0)
	for i in 4:
		game.bump()
	assert_almost_eq(game.row_seconds, 60.0 / 18, 0.0001)
	game.advance(game.row_seconds)
	assert_eq(game.state, ClassicRound.State.WON)
	assert_eq(game.bumps, 11)


func test_each_favored_character_gets_the_extra_draw_weight() -> void:
	for favored in range(5):
		var settings := ClassicSettings.new()
		settings.favor = favored as ClassicSettings.Favor
		settings.rows = 200
		settings.grid_x = 32
		game = ClassicRound.new(884, settings)
		var totals := [0, 0, 0, 0, 0]
		for _row in 100:
			for kind in game.incoming:
				totals[kind] += 1
			game.cells.fill(0)
			game.bump()
		for kind in range(1, 5):
			var expected := 800 if favored == 0 else (1280 if kind == favored else 640)
			assert_between(totals[kind], expected - 100, expected + 100)


func test_arcade_deals_all_shapes_with_blanks_and_faces_and_keeps_the_color_draws() -> void:
	var settings := ClassicSettings.new()
	settings.rows = 100
	settings.favor = ClassicSettings.Favor.YUI
	var plain := ClassicRound.new(187, settings)
	var arcade := ClassicRound.new(187, settings, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	var seen := {}
	for i in arcade.cells.size():
		if arcade.cells[i] != ClassicRound.BLACK_BOMB:
			assert_eq(ClassicRound.block_kind(arcade.cells[i]), plain.cells[i])
	for row in 80:
		for i in arcade.incoming.size():
			var block := arcade.incoming[i]
			if block != ClassicRound.BLACK_BOMB:
				assert_eq(ClassicRound.block_kind(block), plain.incoming[i])
			seen[block] = true
		plain.cells.fill(0)
		arcade.cells.fill(0)
		plain.bump()
		arcade.bump()
	for kind in range(1, 5):
		for shape: ClassicRound.Shape in ClassicRound.Shape.values():
			assert_has(seen, ClassicRound.shaped_block(kind, shape))
			assert_has(seen, ClassicRound.shaped_block(kind, shape, true))


func test_hint_multiplier_scales_per_block_and_zero_allows_one_free_hint() -> void:
	for multiplier in [0.0, 0.25, 1.5]:
		var settings := ClassicSettings.new()
		settings.hint_multiplier = multiplier
		settings.grid_x = 5
		game = ClassicRound.new(25, settings)
		raise_test_row(PackedByteArray([3, 3, 3, 3, 1]))
		assert_eq(game.hint_price, roundi(400 * multiplier))
		game.score = game.hint_price
		assert_true(game.buy_hint())
		assert_eq(game.score, 0)
		assert_false(game.buy_hint())
		raise_test_row(PackedByteArray([1, 2, 1, 2, 1]))
		assert_false(game.can_buy_hint())


func test_round_snapshots_encounter_settings_and_enemy_stats() -> void:
	var settings := ClassicSettings.new()
	settings.grid_x = 5
	settings.enemy_stats = {&"health": 30}
	game = ClassicRound.new(3, settings)
	settings.grid_x = 7
	settings.enemy_stats[&"health"] = 100
	assert_eq(game.settings.grid_x, 5)
	assert_eq(game.settings.enemy_stats[&"health"], 30)


func test_single_surviving_column_settles_to_the_center_of_an_odd_board() -> void:
	var rules := ClassicSettings.new()
	rules.grid_x = 5
	rules.grid_y = 4
	for outer_column in [0, 4]:
		game = ClassicRound.new(1, rules)
		game.cells.fill(0)
		game.cells[15 + outer_column] = 2
		for x in range(1, 4):
			game.cells[15 + x] = 3
		assert_eq(game.clear_at(Vector2i(2, 3)), 300)
		assert_eq(game.kind_at(Vector2i(2, 3)), 2)
		assert_eq(game.moved_from[17], 15 + outer_column)


func test_strategy_only_raises_once_after_a_successful_clear() -> void:
	game.rise_on_clear = true
	game.cells.fill(0)
	put(0, 15, 1)
	put(1, 15, 1)
	var preview := game.incoming.duplicate()
	game.advance(120.0)
	assert_eq(game.elapsed, 0.0)
	assert_eq(game.clear_at(Vector2i(0, 15)), 0)
	assert_eq(game.bumps, 0)
	for x in range(2, 6):
		put(x, 15, 1)
	assert_eq(game.clear_at(Vector2i(0, 15)), 1600)
	assert_true(game.last_sweep)
	assert_eq(game.bumps, 1)
	assert_eq(game.cells.slice(-ClassicRound.COLUMNS), preview)


func test_strategy_checks_overflow_after_settling_even_on_last_clear() -> void:
	game.rise_on_clear = true
	game.cells.fill(0)
	for y in ClassicRound.ROWS:
		put(0, y, 1)
	for x in range(1, 4):
		put(x, 15, 2)
	game.bumps = game.settings.rows - 1
	assert_eq(game.clear_at(Vector2i(1, 15)), 300)
	assert_eq(game.state, ClassicRound.State.LOST)
	assert_eq(game.bumps, game.settings.rows - 1)


func test_bomb_targets_disconnected_blocks_once_and_preserves_the_tray() -> void:
	game.cells.fill(0)
	put(0, 15, 2 | ClassicRound.BOMB_FLAG)
	put(3, 15, ClassicRound.shaped_block(2, ClassicRound.Shape.HEART, true))
	put(4, 15, 3)
	put(8, 15, 2 | ClassicRound.BOMB_FLAG)
	put(10, 15, ClassicRound.shaped_block(2, ClassicRound.Shape.CLUB))
	var tray := game.incoming.duplicate()
	game._refresh_hint()
	assert_eq(game.hint_price, 200)
	game.score = 200
	assert_true(game.buy_hint())
	assert_true(game.hinted_cells.has(15 * ClassicRound.COLUMNS))
	assert_eq(game.group_at(Vector2i(0, 15)).size(), 4)
	assert_eq(game.clear_at(Vector2i(0, 15)), 400)
	assert_eq(game.last_cleared_kind, 2)
	assert_eq(game.cells.count(3), 1)
	assert_eq(game.cells.count(0), game.cells.size() - 1)
	assert_eq(game.incoming, tray)
	assert_eq(game.bumps, 0)


func test_matching_a_horde_consumes_its_bomb_without_detonating_it() -> void:
	game.cells.fill(0)
	var bomb := 1 | ClassicRound.BOMB_FLAG
	put(0, 15, 1)
	put(1, 15, bomb)
	put(2, 15, 1)
	put(9, 15, 1)
	game._refresh_hint()
	assert_eq(game.group_at(Vector2i(0, 15)).size(), 3)
	assert_eq(game.group_at(Vector2i(1, 15)).size(), 4)
	assert_eq(game.clear_at(Vector2i(0, 15)), 300)
	assert_eq(game.cells.count(bomb), 0)
	assert_eq(game.cells.count(1), 1)


func test_strategy_tapping_a_bomb_sweeps_then_raises_once() -> void:
	game.rise_on_clear = true
	game.cells.fill(0)
	put(0, 15, 1)
	put(1, 15, 1)
	put(2, 15, 1 | ClassicRound.BOMB_FLAG)
	put(9, 15, 1)
	var tray := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i(2, 15)), 1400)
	assert_eq(game.bumps, 1)
	assert_eq(game.cells.slice(-tray.size()), tray)


func test_bombs_are_uncommon_in_both_arcade_and_story_deals() -> void:
	for deck in [ClassicRound.BlockSet.SUITS, ClassicRound.BlockSet.SUITS_WITH_BLANKS]:
		var round_data := ClassicRound.new(60, null, deck)
		var bombs := 0
		var black_bombs := 0
		var colors := {}
		for row in 1000:
			for block in round_data._new_row():
				if block == ClassicRound.BLACK_BOMB:
					black_bombs += 1
				elif ClassicRound.is_bomb(block):
					bombs += 1
					colors[ClassicRound.block_kind(block)] = true
		assert_between(bombs, 150, 250)
		assert_between(black_bombs, 150, 250)
		assert_eq(colors.size(), 4)


func test_black_bomb_clips_at_edges_ignores_gaps_and_does_not_chain() -> void:
	game.black_bomb_radius = 2
	game.cells.fill(0)
	put(0, 15, ClassicRound.BLACK_BOMB)
	put(2, 13, 1)
	put(1, 14, 2 | ClassicRound.BOMB_FLAG)
	put(2, 15, ClassicRound.BLACK_BOMB)
	put(3, 15, 2)
	put(11, 14, 3)
	game._refresh_hint()
	assert_eq(game.hint_price, 250)
	game.score = 250
	assert_true(game.buy_hint())
	assert_true(game.hinted_cells.has(15 * ClassicRound.COLUMNS + 2))
	var target := Vector2i(0, 15)
	assert_eq(game.group_at(target).size(), 4)
	game.toggle_pause()
	assert_eq(game.clear_at(target), 0)
	game.toggle_pause()
	assert_eq(game.clear_at(target), 400)
	assert_eq(game.cells.count(2), 1)
	assert_eq(game.cells.count(3), 1)
	assert_eq(game.last_cleared_kind, ClassicRound.BLACK_KIND)


func test_black_bomb_inspector_settings_apply_to_new_rounds() -> void:
	var config := ClassicRound.BLACK_BOMB_SETTINGS
	var original_radius := config.radius
	var original_force := config.force_opening_bomb
	config.force_opening_bomb = true
	config.radius = 2
	var arcade := ClassicRound.new(7, null, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	config.radius = 1
	var story := StoryBattleRound.new(60, null, 7)
	config.radius = original_radius
	config.force_opening_bomb = original_force
	assert_eq(arcade.cells[-18], ClassicRound.BLACK_BOMB)
	assert_eq(story.cells[-18], ClassicRound.BLACK_BOMB)
	assert_eq(arcade.group_at(Vector2i(6, 14)).size(), 15)
	assert_eq(story.group_at(Vector2i(6, 14)).size(), 9)


func test_panic_drops_only_after_a_clear_and_uses_the_only_open_column() -> void:
	game = ClassicRound.new(17, null, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.drop_on_clear = true
	game.cells.fill(2)
	for y in 3:
		put(4, y, 1)
	put(7, 0, 3)
	game.advance(2.0)
	var tray := game.incoming.duplicate()
	assert_eq(game.clear_at(Vector2i(7, 0)), 0)
	assert_eq(game.drop_index, -1)
	assert_eq(game.clear_at(Vector2i(4, 1)), 300)
	assert_eq(game.drop_index, 2 * ClassicRound.COLUMNS + 4)
	assert_ne(game.cells[game.drop_index], 0)
	assert_eq(game.cells.count(0), 2)
	assert_eq(game.cells[7], 3)
	assert_eq(game.incoming, tray)
	assert_eq(game.elapsed, 2.0)
	assert_eq(game.bumps, 0)


func test_panic_blast_can_drop_both_bomb_types_and_preserves_sweeps() -> void:
	game = ClassicRound.new(81, null, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.drop_on_clear = true
	var black := 0
	var colored := 0
	var columns := {}
	for i in 600:
		game.cells.fill(0)
		put(0, 15, ClassicRound.BLACK_BOMB)
		game.clear_at(Vector2i(0, 15))
		var dropped := game.cells[game.drop_index]
		columns[game.drop_index] = true
		if dropped == ClassicRound.BLACK_BOMB:
			black += 1
		elif ClassicRound.is_bomb(dropped):
			colored += 1
	assert_gt(black, 0)
	assert_gt(colored, 0)
	assert_eq(columns.size(), ClassicRound.COLUMNS)
	for index in columns:
		assert_gte(index, game.cells.size() - ClassicRound.COLUMNS)
	assert_eq(game.score, 600 * 1100)
	assert_eq(game.cells.count(0), game.cells.size() - 1)
