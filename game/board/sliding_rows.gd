extends RefCounted

const CELLS_PER_SECOND := 0.5
const FALL_SECONDS := 0.14

# Distance in tiles. The logical columns follow the nearest vertical neighbors.
var distance := 0.0
var revision := 0
var falls: Dictionary[int, int] = {}
var fall_remaining := 0.0


static func direction_for(row: int) -> int:
	return 1 if row % 2 == 0 else -1


func offset(row: int) -> float:
	var fraction := fmod(distance, 1.0)
	if direction_for(row) > 0:
		return fraction if fraction < 0.25 else fraction - 1.0
	return -fraction if fraction < 0.75 else 1.0 - fraction


func advance(seconds: float, cells: PackedByteArray, width: int) -> void:
	var previous := floori(distance * 4)
	distance += seconds * CELLS_PER_SECOND
	var current := floori(distance * 4 + 1e-9)
	distance = maxf(distance, current * 0.25)
	# Adjacent rows move at twice the relative speed. Their closest neighbors
	# change at the quarter marks and their centers line up at each half tile.
	for quarter in range(previous + 1, current + 1):
		falls.clear()
		if quarter % 2 == 1:
			_rotate(cells, width, 1 if quarter % 4 == 1 else -1)
			revision += 1
		else:
			_drop(cells, width)
			if not falls.is_empty():
				revision += 1
	if not falls.is_empty():
		var age := (distance - current * 0.25) / CELLS_PER_SECOND
		fall_remaining = maxf(0.0, 1.0 - (age / FALL_SECONDS) ** 2)
		if fall_remaining <= 0.0:
			falls.clear()


func _rotate(cells: PackedByteArray, width: int, direction: int) -> void:
	# Transfer one lane parity to its new indices. The opposite change in
	# offset() keeps every block in exactly the same place on screen.
	var first := 0 if direction > 0 else width
	for start in range(first, cells.size(), width * 2):
		var edge := start + width - 1 if direction > 0 else start
		var saved := cells[edge]
		for i in range(1, width):
			cells[edge] = cells[edge - direction]
			edge -= direction
		cells[edge] = saved


func _drop(cells: PackedByteArray, width: int) -> void:
	for x in width:
		var target := cells.size() - width + x
		for source in range(target, -1, -width):
			if not cells[source]:
				continue
			if source != target:
				cells[target] = cells[source]
				cells[source] = 0
				@warning_ignore("integer_division")
				falls[target] = (target - source) / width
			target -= width
