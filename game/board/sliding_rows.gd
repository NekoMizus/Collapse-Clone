extends RefCounted

const SHIFT_SECONDS := 2.0

var time_left := SHIFT_SECONDS
var shifts := 0
var bumps_at_shift := -1
# Keep the halfway alignment and fall distances so the view can replay both drops.
var halfway := PackedByteArray()
var first_falls: Dictionary[int, int] = {}
var second_falls: Dictionary[int, int] = {}


static func direction_for(row: int) -> int:
	return 1 if row % 2 == 0 else -1


func shift(cells: PackedByteArray, width: int, bumps: int) -> PackedByteArray:
	time_left = SHIFT_SECONDS
	shifts += 1
	bumps_at_shift = bumps
	# Opposing rows pass two alignments per tile. At halfway the whole grid
	# sits half a tile left, so only right-moving rows change column indices.
	halfway = _align(cells, width, 1, first_falls)
	return _align(halfway, width, -1, second_falls)


func _align(cells: PackedByteArray, width: int, direction: int, falls: Dictionary[int, int]) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(cells.size())
	falls.clear()
	@warning_ignore("integer_division")
	var height := cells.size() / width
	# Read each rotated column from the floor up. Leave empty columns in
	# place so gaps travel with the rows until a block falls into them.
	for x in width:
		var target := height - 1
		for y in range(height - 1, -1, -1):
			var source_x := posmod(x - direction, width) if direction_for(y) == direction else x
			var block := cells[y * width + source_x]
			if block == 0:
				continue
			var dest := target * width + x
			result[dest] = block
			if target != y:
				falls[dest] = target - y
			target -= 1
	return result
