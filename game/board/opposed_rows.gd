extends RefCounted

# Each column has its own gap. Keep the top stack's extent through a clear
# so a hole left by the player never reverses the gravity of blocks below it.
var top_heights := PackedInt32Array()
var gaps := PackedInt32Array()
var smallest_gap := 0
var incoming := PackedByteArray()


func _init(width: int) -> void:
	top_heights.resize(width)
	gaps.resize(width)


func measure(cells: PackedByteArray) -> void:
	var width := top_heights.size()
	@warning_ignore("integer_division")
	var height := cells.size() / width
	smallest_gap = height
	for x in width:
		var top := 0
		while top < height and cells[top * width + x]:
			top += 1
		var bottom := height
		while bottom > top and cells[(bottom - 1) * width + x]:
			bottom -= 1
		top_heights[x] = top
		gaps[x] = bottom - top
		smallest_gap = mini(smallest_gap, gaps[x])


func from_top(index: int) -> bool:
	var width := top_heights.size()
	return index < top_heights[index % width] * width


func push(cells: PackedByteArray, lower_row: PackedByteArray) -> PackedByteArray:
	var width := top_heights.size()
	var pushed := PackedByteArray()
	pushed.resize(cells.size())
	for index in cells.size():
		if cells[index]:
			pushed[index + width if from_top(index) else index - width] = cells[index]
	for x in width:
		pushed[x] = incoming[x]
		pushed[x - width] = lower_row[x]
	measure(pushed)
	return pushed
