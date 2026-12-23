class_name ClassicRound
extends RefCounted

# Defaults retained for callers that use the standalone Classic board.
const COLUMNS := ClassicSettings.DEFAULT_GRID_X
const ROWS := ClassicSettings.DEFAULT_GRID_Y
const TARGET := ClassicSettings.DEFAULT_ROWS
const ROW_SECONDS := 60.0 / ClassicSettings.DEFAULT_RISE_SPEED
const OPENING_ROWS := 3
const TURNS_PER_FLIP := 10
const BlockShuffle := preload("res://game/board/block_shuffle.gd")
const OpposedRows := preload("res://game/board/opposed_rows.gd")
const SlidingRows := preload("res://game/board/sliding_rows.gd")
const MIN_GROUP := 3
const BLOCK_POINTS := 100
const SWEEP_BONUS := 1000
const SHAPE_SHIFT := 4
const BOMB_FLAG := 0x08
const KIND_MASK := BOMB_FLAG - 1
const BOMB_ODDS := 60
const BLACK_KIND := 5
const BLACK_BOMB := BOMB_FLAG | BLACK_KIND
const BLACK_BOMB_SETTINGS := preload("res://game/board/black_bomb_settings.tres")
const BLANK_FLAG := 0x80
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

enum State { PLAYING, PAUSED, WON, LOST, FLED }
enum Shape { SQUARE, SPADE, DIAMOND, CLUB, HEART }
enum BlockSet { SQUARES, SUITS, SUITS_WITH_BLANKS }

var settings: ClassicSettings
var black_bomb_radius: int
var row_seconds: float:
	get:
		@warning_ignore("integer_division")
		var speed := settings.rise_speed + (bumps / 5) * settings.rise_increase
		return 60.0 / speed

# Zero is empty. The low three bits hold the color, then a bomb flag, three shape bits
# and the top bit marks a blank. The whole byte travels with the block.
var cells := PackedByteArray()
var incoming := PackedByteArray()
var shuffle: BlockShuffle
var risers: OpposedRows
var slider: SlidingRows
var score := 0
var bumps := 0
var elapsed := 0.0
var rise_on_clear := false
var flip_gravity := false
var pushing_down: bool:
	get:
		return flip_gravity and bumps % (2 * TURNS_PER_FLIP) >= TURNS_PER_FLIP
var just_flipped: bool:
	get:
		return flip_gravity and bumps > 0 and bumps % TURNS_PER_FLIP == 0
var drop_on_clear := false
var drop_index := -1
var state := State.PLAYING
var last_sweep := false
var last_cleared_kind := 0
var last_cleared_blocks := PackedByteArray()
var last_clear_size: int:
	get:
		return last_cleared_blocks.size()
var hint_price := 0
var hinted_cells: Dictionary[int, bool] = {}
# Character color for connected pairs and larger hordes, zero for lone or locked blocks.
var horde_colors := PackedByteArray()
var _best_group := PackedInt32Array()
# Destination -> previous cell for the most recent clear or gravity flip.
var moved_from: Dictionary[int, int] = {}
var _rng := RandomNumberGenerator.new()
var _shape_rng: RandomNumberGenerator
var _bomb_rng: RandomNumberGenerator
var _block_set: BlockSet


func _init(random_seed: int = -1, encounter: ClassicSettings = null, block_set := BlockSet.SQUARES, two_sided := false) -> void:
	settings = encounter.duplicate(true) if encounter else ClassicSettings.new()
	if two_sided:
		risers = OpposedRows.new(settings.grid_x)
	_block_set = block_set
	if random_seed >= 0:
		_rng.seed = random_seed
	_deal_opening()
	var bomb_settings := BLACK_BOMB_SETTINGS
	black_bomb_radius = clampi(bomb_settings.radius, 1, 31)
	if bomb_settings.force_opening_bomb and not incoming.is_empty():
		cells[-2 * settings.grid_x + (settings.grid_x >> 1)] = BLACK_BOMB
	if risers:
		risers.measure(cells)
	_refresh_hint()


func _deal_opening() -> void:
	cells.resize(settings.grid_x * settings.grid_y)
	var depth := mini(OPENING_ROWS, (settings.grid_y - 1) >> 1) if risers else OPENING_ROWS
	for y in range(settings.grid_y - depth, settings.grid_y):
		_deal_opening_row(y, y == settings.grid_y - 1)
	incoming = _color_row()
	if risers:
		for y in depth:
			_deal_opening_row(y, y == 0)
		risers.incoming = _color_row()
	if _block_set != BlockSet.SQUARES:
		_shape_rng = RandomNumberGenerator.new()
		_shape_rng.seed = _rng.state
		# Keep bombs independent of color, suit and combat rolls.
		_bomb_rng = RandomNumberGenerator.new()
		_bomb_rng.seed = _rng.state ^ 0xB04B
		_deal_shapes(cells)
		_deal_shapes(incoming)
		if risers:
			_deal_shapes(risers.incoming)


func _deal_opening_row(y: int, ensure_match: bool) -> void:
	var row := _color_row()
	if ensure_match:
		var x := _rng.randi_range(0, settings.grid_x - MIN_GROUP)
		row[x + 1] = row[x]
		row[x + 2] = row[x]
	for x in settings.grid_x:
		cells[y * settings.grid_x + x] = row[x]


func _draw_color() -> int:
	# The fifth ticket belongs to the favored character.
	var tickets := 4 if settings.favor == ClassicSettings.Favor.NEUTRAL else 5
	var draw := _rng.randi_range(1, tickets)
	return settings.favor if draw == 5 else draw


func _color_row() -> PackedByteArray:
	var row := PackedByteArray()
	for x in settings.grid_x:
		row.append(_draw_color())
	return row


func _new_row() -> PackedByteArray:
	var row := _color_row()
	if _shape_rng:
		_deal_shapes(row)
	return row


static func shaped_block(kind: int, shape: Shape, blank := false) -> int:
	return kind | (shape << SHAPE_SHIFT) | (BLANK_FLAG if blank else 0)


static func shape_of(block: int) -> Shape:
	return ((block & ~BLANK_FLAG) >> SHAPE_SHIFT) as Shape


static func is_blank(block: int) -> bool:
	return (block & BLANK_FLAG) != 0


static func is_bomb(block: int) -> bool:
	return (block & BOMB_FLAG) != 0


func _deal_shapes(blocks: PackedByteArray) -> void:
	for i in blocks.size():
		if blocks[i] != 0:
			var shape := _shape_rng.randi_range(Shape.SQUARE, Shape.HEART) as Shape
			var blank := _block_set == BlockSet.SUITS_WITH_BLANKS and _shape_rng.randi_range(1, 5) == 1
			match _bomb_rng.randi_range(1, BOMB_ODDS):
				1: blocks[i] |= BOMB_FLAG
				2: blocks[i] = BLACK_BOMB
				_: blocks[i] = shaped_block(blocks[i], shape, blank)


static func block_kind(block: int) -> int:
	return block & KIND_MASK


func kind_at(cell: Vector2i) -> int:
	if not Rect2i(0, 0, settings.grid_x, settings.grid_y).has_point(cell):
		return 0
	return block_kind(cells[cell.y * settings.grid_x + cell.x])


func group_at(cell: Vector2i) -> PackedInt32Array:
	if state != State.PLAYING or kind_at(cell) == 0:
		return PackedInt32Array()
	var start := cell.y * settings.grid_x + cell.x
	if cells[start] == BLACK_BOMB:
		return _blast_at(start)
	if is_bomb(cells[start]):
		var kind := block_kind(cells[start])
		return _all_of_kind(kind) if _can_clear_kind(kind) else PackedInt32Array()
	var seen := PackedByteArray()
	seen.resize(cells.size())
	var group := _group_from(start, seen)
	return group if group.size() >= MIN_GROUP else PackedInt32Array()


func _can_clear_kind(_kind: int) -> bool:
	return true


func _blast_at(start: int) -> PackedInt32Array:
	# Keep the detonator first so scoring and battle feedback identify the move.
	var targets := PackedInt32Array()
	# A bag bomb can be aimed at an empty or locked cell.
	if cells[start] and _can_clear_kind(block_kind(cells[start])):
		targets.append(start)
	var width := settings.grid_x
	@warning_ignore("integer_division")
	var center := Vector2i(start % width, start / width)
	var area := Rect2i(center, Vector2i.ONE).grow(black_bomb_radius)
	area = area.intersection(Rect2i(0, 0, width, settings.grid_y))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var index := y * width + x
			if index != start and cells[index] and _can_clear_kind(block_kind(cells[index])):
				targets.append(index)
	return targets


func _all_of_kind(kind: int) -> PackedInt32Array:
	var matches := PackedInt32Array()
	for index in cells.size():
		if block_kind(cells[index]) == kind:
			matches.append(index)
	return matches


func _group_from(start: int, seen: PackedByteArray) -> PackedInt32Array:
	var group := PackedInt32Array()
	var kind := block_kind(cells[start])
	seen[start] = 1
	if not _can_clear_kind(kind):
		return group
	group.append(start)
	var head := 0
	while head < group.size():
		var index := group[head]
		head += 1
		@warning_ignore("integer_division")
		var pos := Vector2i(index % settings.grid_x, index / settings.grid_x)
		for direction in DIRECTIONS:
			var next := pos + direction
			if not Rect2i(0, 0, settings.grid_x, settings.grid_y).has_point(next):
				continue
			var neighbor := next.y * settings.grid_x + next.x
			if seen[neighbor] == 0 and block_kind(cells[neighbor]) == kind:
				seen[neighbor] = 1
				group.append(neighbor)
	return group


func _clear_points(blocks: int, sweep: bool) -> int:
	return blocks * BLOCK_POINTS + (SWEEP_BONUS if sweep else 0)


func is_finished() -> bool:
	return state in [State.WON, State.LOST, State.FLED]


func _refresh_hint() -> void:
	hinted_cells.clear()
	_best_group.clear()
	horde_colors.resize(cells.size())
	horde_colors.fill(0)
	hint_price = 0
	if is_finished():
		return
	var occupied := cells.size() - cells.count(0)
	var seen := PackedByteArray()
	seen.resize(cells.size())
	var best_points := 0
	var checked_bombs := 0
	for index in cells.size():
		if cells[index] == 0 or seen[index] != 0:
			continue
		if cells[index] == BLACK_BOMB:
			var blast_size := _blast_at(index).size()
			var blast_points := _clear_points(blast_size, blast_size == occupied)
			if blast_points > best_points:
				best_points = blast_points
				_best_group = PackedInt32Array([index])
			continue
		var group := _group_from(index, seen)
		var kind := block_kind(cells[index])
		var bomb := -1
		for member in group:
			if group.size() >= 2:
				horde_colors[member] = kind
			if is_bomb(cells[member]):
				bomb = member
		var count := group.size()
		if bomb >= 0:
			# Price the entire blast once per color, but mark the bomb to tap.
			if checked_bombs & (1 << kind):
				continue
			checked_bombs |= 1 << kind
			count = _all_of_kind(kind).size()
		elif count < MIN_GROUP:
			continue
		var points := _clear_points(count, count == occupied)
		if points > best_points:
			best_points = points
			_best_group = PackedInt32Array([bomb]) if bomb >= 0 else group
	if best_points > 0:
		hint_price = roundi(best_points * settings.hint_multiplier)


func can_buy_hint() -> bool:
	return state == State.PLAYING and hinted_cells.is_empty() and not _best_group.is_empty() and score >= hint_price


func buy_hint() -> bool:
	if not can_buy_hint():
		return false
	score -= hint_price
	for index in _best_group:
		hinted_cells[index] = true
	return true


func clear_at(cell: Vector2i) -> int:
	return _clear_blocks(group_at(cell))


func _clear_blocks(group: PackedInt32Array, source_kind := 0) -> int:
	if group.is_empty():
		return 0
	last_cleared_kind = source_kind if source_kind else block_kind(cells[group[0]])
	last_cleared_blocks.clear()
	for index in group:
		last_cleared_blocks.append(cells[index])
		cells[index] = 0
	_settle()
	last_sweep = cells.count(0) == cells.size()
	var points := _clear_points(last_clear_size, last_sweep)
	score += points
	# Award a sweep before the replacement lands, then include it in the hint search.
	if drop_on_clear:
		_drop_block()
	_finish_clear()
	return points


func enable_shuffle() -> void:
	rise_on_clear = true
	# Use a separate stream from the suits and bombs, even for seeded replays.
	shuffle = BlockShuffle.new(_rng.state ^ 0x5A17)


func _finish_clear() -> void:
	if shuffle:
		_push_row()
	elif rise_on_clear:
		bump()
	else:
		_refresh_hint()


func _drop_block() -> void:
	# After settling, every non-full column has a clear path from the top.
	var columns := PackedInt32Array()
	for x in settings.grid_x:
		if cells[x] == 0:
			columns.append(x)
	var column := columns[_rng.randi_range(0, columns.size() - 1)]
	var block := PackedByteArray([_draw_color()])
	if _shape_rng:
		_deal_shapes(block)
	_land_block(column, block[0])


func _land_block(column: int, block: int) -> void:
	drop_index = column
	while drop_index + settings.grid_x < cells.size() and cells[drop_index + settings.grid_x] == 0:
		drop_index += settings.grid_x
	cells[drop_index] = block


func _settle() -> void:
	moved_from.clear()
	if slider:
		slider.falls.clear()
	var settled := PackedByteArray()
	settled.resize(cells.size())
	_pack_columns(settled, pushing_down)
	if risers:
		_pack_columns(settled, true)
		if state == State.LOST:
			# Horizontal compaction would overlap the stacks. Keep both
			# sets of blocks visible instead of overwriting a destination.
			moved_from.clear()
			return
		risers.measure(settled)
		if risers.smallest_gap == 0:
			state = State.LOST
	cells = settled


func _pack_columns(settled: PackedByteArray, from_top: bool) -> void:
	var first_row := 0 if from_top else settings.grid_y - 1
	var step := 1 if from_top else -1
	# Pack each half toward the center. Within a column, keep the vertical order.
	@warning_ignore("integer_division")
	var middle := settings.grid_x / 2
	var left_destination := middle - 1
	for direction in [1, -1]:
		var center := middle if direction > 0 else middle - 1
		var edge: int = -1 if direction < 0 else settings.grid_x
		var column := middle if direction > 0 else left_destination
		for x in range(center, edge, direction):
			var end_row := settings.grid_y if from_top else -1
			if risers:
				end_row = risers.top_heights[x] if from_top else risers.top_heights[x] - 1
			var target_row := first_row
			for y in range(first_row, end_row, step):
				var source := y * settings.grid_x + x
				if cells[source] == 0:
					continue
				var dest := target_row * settings.grid_x + column
				if from_top and settled[dest]:
					state = State.LOST
					return
				settled[dest] = cells[source]
				if dest != source:
					moved_from[dest] = source
				target_row += step
			if target_row != first_row:
				column += direction
		# On odd boards either half can fill the single center column.
		if direction > 0 and column == middle and settings.grid_x % 2 == 1:
			left_destination = middle


func advance(seconds: float) -> void:
	if rise_on_clear or state != State.PLAYING:
		return
	while seconds > 0.0 and state == State.PLAYING:
		# Stop at each rise so the incoming row only moves after it joins the board.
		var step := minf(seconds, maxf(0.0, row_seconds - elapsed))
		if slider:
			_advance_slider(step)
		seconds -= step
		elapsed += step
		if elapsed >= row_seconds - 1e-9:
			bump()


func _advance_slider(seconds: float) -> bool:
	var before := slider.revision
	slider.advance(seconds, cells, settings.grid_x)
	if slider.revision == before:
		return false
	moved_from.clear()
	_refresh_hint()
	return true


func limit_row_occupied() -> bool:
	var start := -settings.grid_x if pushing_down else 0
	for x in settings.grid_x:
		if cells[start + x] != 0:
			return true
	return false


func bump() -> void:
	if not shuffle:
		_push_row()


func _push_row() -> void:
	if state != State.PLAYING:
		return
	elapsed = 0.0
	if slider:
		slider.falls.clear()
	# A pair closes two spaces. Contact and overlap both lose, even on the final push.
	var blocked := risers.smallest_gap <= 2 if risers else limit_row_occupied()
	if blocked:
		state = State.LOST
		_refresh_hint()
		return
	if risers:
		cells = risers.push(cells, incoming)
	elif pushing_down:
		cells = incoming + cells.slice(0, -settings.grid_x)
	else:
		cells = cells.slice(settings.grid_x)
		cells.append_array(incoming)
	bumps += 1
	drop_index = -1
	moved_from.clear()
	# The visible row enters from its original edge. Then the whole stack
	# settles against the new tray before we look for matches and hints.
	if just_flipped:
		_settle()
	if shuffle:
		shuffle.mix(cells)
	if bumps == settings.rows:
		state = State.WON
	else:
		incoming = _new_row()
		if risers:
			risers.incoming = _new_row()
	_refresh_hint()
	if shuffle and state == State.PLAYING and _best_group.is_empty():
		shuffle.make_match(cells, settings.grid_x)
		if shuffle.no_moves:
			# Only possible on a custom narrow grid with too few of each color.
			state = State.LOST
		_refresh_hint()


func toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
	elif state == State.PAUSED:
		state = State.PLAYING
