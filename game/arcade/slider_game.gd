extends "res://game/arcade/arcade_game.gd"

const SlidingRows := ClassicRound.SlidingRows


func _create_round() -> ClassicRound:
	var game := super()
	if not tutorial:
		game.slider = SlidingRows.new()
	return game


func _setup_style() -> void:
	super()
	$BoardFrame.draw.connect(_draw_directions)
	$BoardFrame.queue_redraw()
	if not tutorial:
		$Lesson.show()
		$Lesson/Step.text = "SLIDER"
		$Lesson/Title.text = "Moving matches"
		$Lesson/Action.text = "Rows glide in opposite directions. Tap a group of 3 or more as the colors line up."
		$Lesson/Tip.text = "Blocks wrap around the edges and fall into gaps they pass. Follow the arrows to plan your next move."
	guide.get_node("Cover/Rows/Heading").text = "Slider"
	guide.get_node("Cover/Rows/LimitHint").text = "Rows wrap at the edges. Blocks fall into gaps as they pass."


func _set_guide_open(open: bool) -> void:
	super(open)
	if open:
		guide.get_node("%RaiseHint").text = "Rows rise every %s s or when you press Space. A push past the top ends the game." % String.num(round_data.row_seconds, 2)


func _process(delta: float) -> void:
	if round_data.state != ClassicRound.State.PLAYING:
		return
	var slider := round_data.slider
	var before := slider.revision
	var pixel := roundi(slider.distance * TILE)
	var falling := not slider.falls.is_empty()
	super(delta)
	if round_data.is_finished():
		return
	var changed := slider.revision != before
	if changed or falling or pixel != roundi(slider.distance * TILE):
		%Board.sync_motion(changed)
	if changed:
		_sync_hud()
		_sync_hint_button()
		if tutorial and tutorial.step != Step.RAISE:
			_sync_lesson()


func _draw_directions() -> void:
	var frame: Panel = $BoardFrame
	var clip: Control = $BoardFrame/BoardClip
	var height := TILE * clip.scale.y
	for y in round_data.settings.grid_y:
		var direction := SlidingRows.direction_for(y)
		var x := frame.size.x + 12.0 if direction > 0 else -12.0
		var center := Vector2(x, clip.position.y + (y + 0.5) * height)
		var tip := Vector2(4 * direction, 0)
		var side := Vector2(0, minf(6.0, height * 0.4))
		var arrow := PackedVector2Array([center - tip - side, center + tip, center - tip + side])
		frame.draw_polyline(arrow, Color("#a65c79"), 3.0, true)


func _sync_lesson() -> void:
	super()
	match tutorial.step:
		Step.MATCH:
			$Lesson/Tip.text = "Match 3 or more of one color along edges. The gold frame follows a moving group."
		Step.COLOR:
			$Lesson/Tip.text = "Rows slide in opposite directions. Blocks drop into gaps as they pass."
		Step.RAISE:
			$Lesson/Action.text = "Watch the rows slide and wrap around the edges. Wait for the next row to rise or tap the tray."
			$Lesson/Tip.text = "In regular levels, the stack starts rising right away. Reach the row goal to win."


func _focus_blocks(bounds: Rect2) -> void:
	# Point at the larger visible part of a bomb crossing the seam.
	if bounds.get_center().x < 0:
		bounds.position.x += board.size.x
	elif bounds.get_center().x >= board.size.x:
		bounds.position.x -= board.size.x
	super(bounds.intersection(Rect2(Vector2.ZERO, board.size)))


func _draw_lesson_context() -> void:
	super()
	if tutorial.step == Step.RAISE:
		$FocusShade.draw_rect($BoardFrame.get_rect().grow(20), Color.BLACK)
	# The shared tutorial colors the primary copy of each blast target.
	# Restore any part of the preview visible at the other edge too.
	var board_to_game := get_global_transform().affine_inverse() * board.get_global_transform()
	for tile: Rect2 in board.preview_tiles.values():
		if tile.position.x < 0 or tile.end.x > board.size.x:
			tile.position.x += board.size.x if tile.position.x < 0 else -board.size.x
			$FocusShade.draw_rect(board_to_game * tile.intersection(Rect2(Vector2.ZERO, board.size)), Color.BLACK)
