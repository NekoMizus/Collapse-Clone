class_name ClassicRound
extends RefCounted

const COLUMNS := 12
@warning_ignore("integer_division")
const MID_COLUMN := COLUMNS / 2
const ROWS := 16
const OPENING_ROWS := 3
const TARGET := 20
const ROW_SECONDS := 8.0
const MIN_GROUP := 3
const BLOCK_POINTS := 100
const SWEEP_BONUS := 1000
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

enum State { PLAYING, PAUSED, WON, LOST }

# Zero marks an empty cell. Index zero is the top-left cell.
var cells := PackedByteArray()
var incoming := PackedByteArray()
var score := 0
var bumps := 0
var elapsed := 0.0
var state := State.PLAYING
var last_sweep := false
var last_cleared_kind := 0
var last_clear_size := 0
# Destination -> previous cell for the most recent successful clear.
var moved_from: Dictionary[int, int] = {}
var _rng := RandomNumberGenerator.new()


func _init(random_seed: int = -1) -> void:
	if random_seed >= 0:
		_rng.seed = random_seed
	cells.resize(COLUMNS * ROWS)
	for y in range(ROWS - OPENING_ROWS, ROWS):
		var row := _new_row()
		if y == ROWS - 1:
			# Give every opening a legal move.
			var x := _rng.randi_range(0, COLUMNS - MIN_GROUP)
			row[x + 1] = row[x]
			row[x + 2] = row[x]
		for x in COLUMNS:
			cells[y * COLUMNS + x] = row[x]
	incoming = _new_row()


func _new_row() -> PackedByteArray:
	var row := PackedByteArray()
	for x in COLUMNS:
		row.append(_rng.randi_range(1, 4))
	return row


func kind_at(cell: Vector2i) -> int:
	if not Rect2i(0, 0, COLUMNS, ROWS).has_point(cell):
		return 0
	return cells[cell.y * COLUMNS + cell.x]


func group_at(cell: Vector2i) -> PackedInt32Array:
	var group := PackedInt32Array()
	var kind := kind_at(cell)
	if state != State.PLAYING or kind == 0:
		return group
	var start := cell.y * COLUMNS + cell.x
	var seen := PackedByteArray()
	seen.resize(cells.size())
	seen[start] = 1
	group.append(start)
	var head := 0
	while head < group.size():
		var index := group[head]
		head += 1
		@warning_ignore("integer_division")
		var pos := Vector2i(index % COLUMNS, index / COLUMNS)
		for direction in DIRECTIONS:
			var next := pos + direction
			if not Rect2i(0, 0, COLUMNS, ROWS).has_point(next):
				continue
			var neighbor := next.y * COLUMNS + next.x
			if seen[neighbor] == 0 and cells[neighbor] == kind:
				seen[neighbor] = 1
				group.append(neighbor)
	if group.size() < MIN_GROUP:
		group.clear()
	return group


func clear_at(cell: Vector2i) -> int:
	var group := group_at(cell)
	if group.is_empty():
		return 0
	last_cleared_kind = cells[group[0]]
	last_clear_size = group.size()
	for index in group:
		cells[index] = 0
	_settle()
	last_sweep = cells.count(0) == cells.size()
	var points := last_clear_size * BLOCK_POINTS
	if last_sweep:
		points += SWEEP_BONUS
	score += points
	return points


func _settle() -> void:
	moved_from.clear()
	var settled := PackedByteArray()
	settled.resize(cells.size())
	# Pack each half toward the center. Within a column, keep the vertical order.
	for direction in [-1, 1]:
		var center := MID_COLUMN - 1 if direction < 0 else MID_COLUMN
		var edge: int = -1 if direction < 0 else COLUMNS
		var column := center
		for x in range(center, edge, direction):
			var bottom := ROWS - 1
			for y in range(ROWS - 1, -1, -1):
				var source := y * COLUMNS + x
				if cells[source] == 0:
					continue
				var dest := bottom * COLUMNS + column
				settled[dest] = cells[source]
				if dest != source:
					moved_from[dest] = source
				bottom -= 1
			if bottom < ROWS - 1:
				column += direction
	cells = settled


func advance(seconds: float) -> void:
	if state != State.PLAYING:
		return
	elapsed += seconds
	while elapsed >= ROW_SECONDS and state == State.PLAYING:
		var remainder := elapsed - ROW_SECONDS
		bump()
		if state == State.PLAYING:
			elapsed = remainder


func top_row_occupied() -> bool:
	for x in COLUMNS:
		if cells[x] != 0:
			return true
	return false


func bump() -> void:
	if state != State.PLAYING:
		return
	elapsed = 0.0
	if top_row_occupied():
		state = State.LOST
		return
	cells = cells.slice(COLUMNS)
	cells.append_array(incoming)
	bumps += 1
	moved_from.clear()
	if bumps == TARGET:
		state = State.WON
	else:
		incoming = _new_row()


func toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
	elif state == State.PAUSED:
		state = State.PLAYING
