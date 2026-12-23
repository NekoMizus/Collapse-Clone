extends "res://game/board/board.gd"

var _rise_shift := 0.0


func start_slide(is_bump: bool) -> void:
	# A rising block changes lanes. Ease across the difference in their offsets.
	if is_bump:
		_rise_shift = _offset(1) - _offset(0)
	super(is_bump)


func clear_origin(_cell: Vector2i) -> Vector2:
	# A single block can be visible at either edge. Score the side tapped.
	return Vector2(pointer_position.x, floorf(pointer_position.y / TILE) * TILE)


func _offset(row: int) -> float:
	return roundf(round_data.slider.offset(row) * TILE)


@warning_ignore("integer_division")
func _position_for(index: int) -> Vector2:
	var pos := super(index)
	var row := index / round_data.settings.grid_x
	pos.x += _offset(row)
	if rising and slide_time > 0:
		pos.x += roundf(_rise_shift * ClassicRound.SlidingRows.direction_for(row) * (slide_time / SLIDE_TIME) ** 2)
	var slider := round_data.slider
	if slider.falls.has(index):
		pos.y -= roundf(slider.falls[index] * TILE * slider.fall_remaining)
	return pos


@warning_ignore("integer_division")
func _cell_at(point: Vector2) -> Vector2i:
	if not round_data or not Rect2(Vector2.ZERO, size).has_point(point):
		return Vector2i(-1, -1)
	var width := round_data.settings.grid_x
	var falls := round_data.slider.falls
	# A falling sprite can still be under the pointer in its previous row.
	for index in falls:
		var delta := point - _position_for(index)
		if delta.y >= 0 and delta.y < TILE and fposmod(delta.x, size.x) < TILE:
			return Vector2i(index % width, index / width)
	var row := floori(point.y / TILE)
	var column := posmod(floori((point.x - _offset(row)) / TILE), width)
	if falls.has(row * width + column):
		return Vector2i(-1, -1)
	return Vector2i(column, row)


func sync_motion(changed: bool) -> void:
	# A stationary pointer can acquire a new tile or new neighbors.
	_point_at(pointer_position, changed)
	queue_redraw()


func _draw_tile(index: int, block: int, pos: Vector2) -> void:
	super(index, block, pos)
	# BoardClip shows one piece of the same tile on each side of the seam.
	if pos.x < 0 or pos.x + TILE > size.x:
		pos.x += size.x if pos.x < 0 else -size.x
		super(index, block, pos)


@warning_ignore("integer_division")
func _draw_hordes() -> void:
	var width := round_data.settings.grid_x
	for index in round_data.horde_colors.size():
		var kind := round_data.horde_colors[index]
		if kind == 0:
			continue
		var cell := Vector2i(index % width, index / width)
		var pos := _position_for(index)
		_outline(cell, kind, pos)
		if pos.x < 0 or pos.x + TILE > size.x:
			pos.x += size.x if pos.x < 0 else -size.x
			_outline(cell, kind, pos)


func _outline(cell: Vector2i, kind: int, pos: Vector2) -> void:
	var ink: Color = HORDE_BORDER[kind - 1]
	if round_data.kind_at(cell + Vector2i.LEFT) != kind:
		draw_rect(Rect2(pos, Vector2(2, TILE)), ink)
	if round_data.kind_at(cell + Vector2i.RIGHT) != kind:
		draw_rect(Rect2(pos + Vector2(TILE - 2, 0), Vector2(2, TILE)), ink)
	# Matching neighbors on the next lane share only part of their edge.
	var shift := _offset(cell.y + 1) - _offset(cell.y)
	for side in [Vector2i.UP, Vector2i.DOWN]:
		var edge := Rect2(pos, Vector2(TILE, 2))
		if side == Vector2i.DOWN:
			edge.position.y += TILE - 2
		if round_data.kind_at(cell + side) == kind:
			if shift == 0 or round_data.kind_at(cell + side - Vector2i(signi(int(shift)), 0)) == kind:
				continue
			edge.size.x = absf(shift)
			if shift < 0:
				edge.position.x += TILE + shift
		draw_rect(edge, ink)
