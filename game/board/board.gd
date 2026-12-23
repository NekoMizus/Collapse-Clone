extends Control

signal cleared(points: int, cell: Vector2i)
signal clear_rejected
signal hint_bounds_drawn(bounds: Rect2)
const TILE := 32
const NORMAL: Array[Texture2D] = [
	preload("res://assets/blocks/patricia.png"), preload("res://assets/blocks/riku.png"),
	preload("res://assets/blocks/stoica.png"), preload("res://assets/blocks/yui.png")]
const HOVER: Array[Texture2D] = [
	preload("res://assets/blocks/patricia_hover.png"), preload("res://assets/blocks/riku_hover.png"),
	preload("res://assets/blocks/stoica_hover.png"), preload("res://assets/blocks/yui_hover.png")]
const SLIDE_TIME := 0.16
const FLIP_TIME := 0.4
const DROP_TIME := 0.32
# Same character order as the block textures.
const HORDE_FILL := [Color("#ffd2df"), Color("#e3d5fa"), Color("#cef2fb"), Color("#cef4df")]
const HORDE_BORDER := [Color("#a13d61"), Color("#624682"), Color("#346c91"), Color("#327565")]
const HINT_BORDER := Color("#52394f")
const HINT_INNER := Color("#fff1a3")

const EMPTY_SHEET := preload("res://assets/blocks/empty_tiles.png")
const SLIMED_SHEET := preload("res://assets/blocks/slimed_faces.png")
const BLACK_SHEET := preload("res://assets/blocks/black_bomb.png")
const BOMB_SHEET := preload("res://assets/blocks/bombs.png")
const SUIT_SHEET := preload("res://assets/blocks/suit_blocks.png")

# Each atlas row describes the same four suits in the same four colors.
enum Appearance { BLANK, BLANK_HOVER, FACE, FACE_HOVER, SLIMED }

static var _black_tiles := [_tile(BLACK_SHEET, 0, 0, 16), _tile(BLACK_SHEET, 1, 0, 16)]
static var _tiles: Array[Array] = _build_tiles()
var round_data: ClassicRound
var hovered := PackedInt32Array()
# Tutorial previews track the same animated positions as the sprites.
var preview_tiles: Dictionary[int, Rect2] = {}
var pointer_position := Vector2(-1, -1)
var pointer_cell := Vector2i(-1, -1)
var slide_time := 0.0
var rising := false
var flip_remaining: float:
	get:
		if slide_time > 0 and rising and round_data.just_flipped:
			return smoothstep(0.0, FLIP_TIME, slide_time)
		return 0.0


func _ready() -> void:
	mouse_exited.connect(func(): _point_at(Vector2(-1, -1)))


static func _build_tiles() -> Array[Array]:
	var tiles: Array[Array] = [[], [], [], [], []]
	for column in NORMAL.size():
		tiles[Appearance.BLANK].append(_tile(EMPTY_SHEET, column, 0))
		tiles[Appearance.BLANK_HOVER].append(_tile(EMPTY_SHEET, column, 1))
		tiles[Appearance.FACE].append(NORMAL[column])
		tiles[Appearance.FACE_HOVER].append(HOVER[column])
		tiles[Appearance.SLIMED].append(_tile(SLIMED_SHEET, column, 0))
	for row in tiles.size():
		@warning_ignore("integer_division")
		for column in SUIT_SHEET.get_width() / TILE:
			tiles[row].append(_tile(SUIT_SHEET, column, row))
	for row in tiles.size():
		var bomb_row := 2 if row == Appearance.SLIMED else row % 2
		for column in NORMAL.size():
			tiles[row].append(_tile(BOMB_SHEET, column, bomb_row, 16))
	return tiles


func _cell_at(point: Vector2) -> Vector2i:
	return Vector2i((point / TILE).floor())


func _point_at(point: Vector2, force_refresh := false) -> void:
	pointer_position = point
	var cell := _cell_at(point)
	if pointer_cell == cell and not force_refresh:
		return
	pointer_cell = cell
	refresh_hover()


func refresh_hover() -> void:
	if not round_data:
		return
	if round_data.state == ClassicRound.State.PAUSED:
		mouse_default_cursor_shape = CURSOR_ARROW
		return
	var next := PackedInt32Array()
	if slide_time <= 0:
		next = round_data.group_at(pointer_cell)
	if next != hovered:
		hovered = next
		queue_redraw()
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if not hovered.is_empty() else CURSOR_ARROW


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_point_at(event.position)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if slide_time <= 0 and round_data and round_data.state == ClassicRound.State.PLAYING:
			var points := round_data.clear_at(pointer_cell)
			if points > 0:
				start_slide(false)
				cleared.emit(points, pointer_cell)
			elif round_data.kind_at(pointer_cell) != 0:
				clear_rejected.emit()
		accept_event()


func _rise_duration() -> float:
	return SLIDE_TIME + FLIP_TIME if round_data.just_flipped else SLIDE_TIME


func start_slide(is_bump: bool) -> void:
	rising = is_bump
	if rising:
		slide_time = _rise_duration()
	elif round_data.drop_index >= 0:
		slide_time = DROP_TIME
	else:
		slide_time = 0.0 if round_data.moved_from.is_empty() else SLIDE_TIME
	refresh_hover()
	queue_redraw()


func reset_view(data: ClassicRound) -> void:
	round_data = data
	slide_time = 0.0
	_point_at(get_local_mouse_position(), true)
	queue_redraw()


func _process(delta: float) -> void:
	if slide_time <= 0 or round_data.state != ClassicRound.State.PLAYING:
		return
	slide_time = maxf(0, slide_time - delta)
	if slide_time <= 0:
		refresh_hover()
	queue_redraw()


@warning_ignore("integer_division")
func _position_for(index: int) -> Vector2:
	return Vector2(index % round_data.settings.grid_x, index / round_data.settings.grid_x) * TILE


func clear_origin(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE / 2.0, 0)


static func _tile(sheet: Texture2D, column: int, row: int, pixels := TILE) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = Rect2(column * pixels, row * pixels, pixels, pixels)
	return tile


func _appearance_for(block: int, highlighted: bool) -> Appearance:
	if ClassicRound.is_blank(block):
		return Appearance.BLANK_HOVER if highlighted else Appearance.BLANK
	return Appearance.FACE_HOVER if highlighted else Appearance.FACE


func block_texture(block: int, highlighted := false) -> Texture2D:
	if block == ClassicRound.BLACK_BOMB:
		return _black_tiles[int(highlighted)]
	var shape := ClassicRound.Shape.size() if ClassicRound.is_bomb(block) else ClassicRound.shape_of(block)
	var column := shape * NORMAL.size() + ClassicRound.block_kind(block) - 1
	return _tiles[_appearance_for(block, highlighted)][column]


func _draw() -> void:
	if not round_data:
		return
	var hint_bounds := Rect2()
	var duration := DROP_TIME if round_data.drop_index >= 0 else SLIDE_TIME
	if rising:
		duration = _rise_duration()
	var flip := flip_remaining
	var pushed_down := round_data.pushing_down
	if flip > 0:
		# Finish the push from the old edge before the columns change ends.
		pushed_down = not pushed_down
	var elapsed := duration - slide_time
	var remaining := maxf(0.0, 1.0 - elapsed / SLIDE_TIME) ** 2
	for index in round_data.cells.size():
		var block := int(round_data.cells[index])
		if block == 0:
			continue
		var pos := _position_for(index)
		if slide_time > 0:
			if rising:
				if flip > 0 and round_data.moved_from.has(index):
					pos = pos.lerp(_position_for(round_data.moved_from[index]), flip).round()
				var direction := -1 if pushed_down or (round_data.risers and round_data.risers.from_top(index)) else 1
				pos.y += direction * roundi(TILE * remaining)
			elif index == round_data.drop_index:
				pos.y = roundf(lerpf(-float(TILE), pos.y, (elapsed / DROP_TIME) ** 2))
			elif round_data.moved_from.has(index):
				pos = pos.lerp(_position_for(round_data.moved_from[index]), remaining).round()
		_draw_tile(index, block, pos)
		if preview_tiles.has(index):
			preview_tiles[index] = Rect2(pos, Vector2.ONE * TILE)
		if round_data.hinted_cells.has(index):
			var tile := Rect2(pos, Vector2(TILE, TILE))
			hint_bounds = hint_bounds.merge(tile) if hint_bounds.has_area() else tile

	if slide_time <= 0:
		_draw_hordes()
	if hint_bounds.has_area():
		hint_bounds_drawn.emit(hint_bounds)


func _draw_tile(index: int, block: int, pos: Vector2) -> void:
	var sprite := block_texture(block, hovered.has(index))
	var horde := round_data.horde_colors[index] if slide_time <= 0 else 0
	var tile := Rect2(pos, Vector2.ONE * TILE)
	if horde != 0:
		draw_rect(tile, HORDE_FILL[horde - 1])
	if ClassicRound.is_bomb(block):
		draw_texture_rect(sprite, tile, false)
	elif horde != 0 and ClassicRound.shape_of(block) == ClassicRound.Shape.SQUARE:
		# Leave off the square tile's bevel where squares share a background.
		var face := Rect2(Vector2.ZERO, Vector2.ONE * TILE).grow(-2)
		draw_texture_rect_region(sprite, Rect2(pos + face.position, face.size), face)
	else:
		draw_texture(sprite, pos)
	if round_data.hinted_cells.has(index):
		draw_rect(tile.grow(-2), HINT_BORDER, false, 3.0)
		draw_rect(tile.grow(-3), HINT_INNER, false, 2.0)


@warning_ignore("integer_division")
func _draw_hordes() -> void:
	var outlines: Array[PackedVector2Array] = []
	for color in HORDE_BORDER:
		outlines.append(PackedVector2Array())
	var width := round_data.settings.grid_x
	for index in round_data.horde_colors.size():
		var kind := round_data.horde_colors[index]
		if kind == 0:
			continue
		var cell := Vector2i(index % width, index / width)
		var center := _position_for(index) + Vector2.ONE * TILE / 2
		var lines := outlines[kind - 1]
		for normal in ClassicRound.DIRECTIONS:
			if round_data.kind_at(cell + normal) == kind:
				continue
			var along := Vector2i(-normal.y, normal.x)
			var edge := center + Vector2(normal) * (TILE / 2 - 1)
			var start := edge - Vector2(along) * _edge_length(cell, normal, -along, kind)
			var end := edge + Vector2(along) * _edge_length(cell, normal, along, kind)
			lines.append(start)
			lines.append(end)
	for i in outlines.size():
		if not outlines[i].is_empty():
			draw_multiline(outlines[i], HORDE_BORDER[i], 2)


# Extend around inside turns so the two inset edges meet.
func _edge_length(cell: Vector2i, normal: Vector2i, along: Vector2i, kind: int) -> float:
	if round_data.kind_at(cell + along) == kind and round_data.kind_at(cell + along + normal) == kind:
		return TILE * 0.5 + 2
	return TILE * 0.5
