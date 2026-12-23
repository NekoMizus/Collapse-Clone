extends RefCounted

# Keep the deal independent of how many blocks the player leaves on the board.
var _rng := RandomNumberGenerator.new()
var before := PackedByteArray()
var no_moves := false


func _init(random_seed: int) -> void:
	_rng.seed = random_seed


func mix(cells: PackedByteArray) -> void:
	before = cells.duplicate()
	# Inside-out Fisher-Yates over occupied slots only. Move the whole block byte.
	var slots := PackedInt32Array()
	for index in cells.size():
		if cells[index] == 0:
			continue
		slots.append(index)
		var other := slots[_rng.randi_range(0, slots.size() - 1)]
		cells[index] = cells[other]
		cells[other] = before[index]


func make_match(cells: PackedByteArray, width: int) -> void:
	# A dead deal has no bombs. The row that just rose always has space for
	# three neighbors, and twelve blocks in four colors guarantee a triple.
	var counts := PackedInt32Array()
	counts.resize(ClassicRound.KIND_MASK + 1)
	var kind := 0
	for block in cells:
		if block == 0:
			continue
		kind = ClassicRound.block_kind(block)
		counts[kind] += 1
		if counts[kind] == ClassicRound.MIN_GROUP:
			break
	if counts[kind] < ClassicRound.MIN_GROUP:
		no_moves = true
		return
	var start := cells.size() - width + _rng.randi_range(0, width - ClassicRound.MIN_GROUP)
	var end := start + ClassicRound.MIN_GROUP
	var source := 0
	for dest in range(start, end):
		if ClassicRound.block_kind(cells[dest]) == kind:
			continue
		while (source >= start and source < end) or ClassicRound.block_kind(cells[source]) != kind:
			source += 1
		var other := cells[dest]
		cells[dest] = cells[source]
		cells[source] = other
