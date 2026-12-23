extends ClassicRound

enum Step { MATCH, COLOR, AREA, RAISE }
const BLUE_BOMB := ClassicSettings.Favor.STOICA | BOMB_FLAG
# Digits give the twelve colors across each row, from left to right.
const OPENING := ["123444231213", "231212312321", "312323123112"]
const ROWS_TO_RAISE := ["123231213212", "321212321231", "231312123123", "312312312312"]
const PRACTICE_ROWS := ["111222333444", "333444111222", "222111444333", "444333222111"]
var step := Step.MATCH
var blast_preview := PackedInt32Array()
var practicing: bool:
	get:
		if shuffle:
			return step == Step.RAISE
		return flip_gravity and bumps >= ROWS_TO_RAISE.size()


func _init(style: ArcadeStyle, rules: ClassicSettings) -> void:
	rise_on_clear = style.rise_on_clear
	flip_gravity = style.flip_gravity
	drop_on_clear = style.drop_on_clear
	if style.id == &"slider":
		slider = SlidingRows.new()
	super(0, rules, BlockSet.SUITS_WITH_BLANKS, style.two_sided)
	_mark_target()


func _deal_opening() -> void:
	if risers:
		for pattern in OPENING:
			cells.append_array(_row(pattern.reverse()))
		risers.incoming = _row(ROWS_TO_RAISE[1])
	cells.resize((settings.grid_y - OPENING.size()) * settings.grid_x)
	for pattern in OPENING:
		# Two green groups six cells apart keep one whole target on screen.
		cells.append_array(_row("123444123444" if slider and pattern == OPENING[0] else pattern))
	if not rise_on_clear and not drop_on_clear:
		cells[-settings.grid_x + 1] = BLUE_BOMB
		if risers:
			cells[settings.grid_x + 8] = BLACK_BOMB
		else:
			cells[-settings.grid_x + 8] = BLACK_BOMB
	incoming = _new_row()


func _row(pattern: String) -> PackedByteArray:
	var row := PackedByteArray()
	for x in pattern.length():
		var shape := (x % Shape.size()) as Shape
		row.append(shaped_block(int(pattern[x]), shape, x == 4))
	return row


func _new_row() -> PackedByteArray:
	if flip_gravity and practicing:
		return _row(PRACTICE_ROWS[bumps % PRACTICE_ROWS.size()])
	var row := _row(ROWS_TO_RAISE[bumps])
	if rise_on_clear:
		if bumps == 0:
			row[2] = BLUE_BOMB
		elif bumps == 1:
			row[8] = BLACK_BOMB
	return row


func _drop_block() -> void:
	match step:
		Step.COLOR: _land_block(2, BLUE_BOMB)
		Step.AREA: _land_block(8, BLACK_BOMB)
		Step.RAISE: _land_block(5, shaped_block(ClassicSettings.Favor.YUI, Shape.HEART))


func _mark_target() -> void:
	hinted_cells.clear()
	blast_preview.clear()
	match step:
		Step.MATCH:
			var target := Vector2i(3, settings.grid_y - 3)
			if slider:
				for x in range(1, 7):
					target.x = x
					if kind_at(target) == ClassicSettings.Favor.YUI and kind_at(target + Vector2i.LEFT) != ClassicSettings.Favor.YUI:
						break
			for index in super.group_at(target):
				hinted_cells[index] = true
		Step.COLOR, Step.AREA:
			var bomb := cells.find(BLUE_BOMB) if step == Step.COLOR else cells.rfind(BLACK_BOMB)
			if drop_on_clear:
				bomb = drop_index
			# Only the bomb accepts input. Show the entire move before the player taps.
			hinted_cells[bomb] = true
			@warning_ignore("integer_division")
			blast_preview = super.group_at(Vector2i(bomb % settings.grid_x, bomb / settings.grid_x))


func group_at(cell: Vector2i) -> PackedInt32Array:
	if not practicing and not hinted_cells.has(cell.y * settings.grid_x + cell.x):
		return PackedInt32Array()
	return super.group_at(cell)


func clear_at(cell: Vector2i) -> int:
	if practicing:
		return super(cell)
	var group := group_at(cell)
	if group.is_empty():
		return 0
	step = (step + 1) as Step
	var points := _clear_blocks(group)
	_mark_target()
	return points


func bump() -> void:
	# Strategy raises automatically inside a successful clear.
	if step == Step.RAISE or (rise_on_clear and bumps < step):
		super.bump()


func advance(seconds: float) -> void:
	if step == Step.RAISE:
		super.advance(seconds)
	elif slider and state == State.PLAYING and _advance_slider(seconds):
		_mark_target()


func can_buy_hint() -> bool:
	return false
