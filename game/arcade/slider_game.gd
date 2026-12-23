extends "res://game/arcade/arcade_game.gd"

const SlidingRows := ClassicRound.SlidingRows


func _create_round() -> ClassicRound:
	var game := super()
	game.slider = SlidingRows.new()
	return game


func _setup_style() -> void:
	super()
	$BoardFrame.draw.connect(_draw_directions)
	$BoardFrame.queue_redraw()
	$Lesson/SlideTrack.visible = not tutorial
	if not tutorial:
		$Lesson.show()
		$Lesson/Step.text = "NEXT SLIDE"
		$Lesson/Title.hide()
		$Lesson/Action.text = "Rows slide one space every two seconds. Follow the arrows to see which way each row moves."
		$Lesson/Tip.text = "Blocks wrap around the edges and fall into gaps they pass. Watch for new matches after each slide."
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
	var before := slider.shifts
	super(delta)
	if round_data.is_finished():
		return
	# A long frame can include both events. Animate whichever happened last.
	if slider.shifts != before and slider.bumps_at_shift == round_data.bumps:
		%Board.start_shift()
		_sync_hud()
		_sync_hint_button()
	if not tutorial:
		$Lesson/SlideTrack/Fill.anchor_right = 1.0 - slider.time_left / SlidingRows.SHIFT_SECONDS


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
			$Lesson/Tip.text = "Match 3 or more of one color along edges. The rows will wait while you practice."
		Step.COLOR:
			$Lesson/Tip.text = "Rows slide in opposite directions. Blocks drop into gaps as they pass."
		Step.RAISE:
			$Lesson/Action.text = "Watch the rows slide and wrap around the edges. Wait for the next row to rise or tap the tray."
			$Lesson/Tip.text = "Rows slide every two seconds. In regular levels, both timers start right away."


func _draw_lesson_context() -> void:
	super()
	if tutorial.step == Step.RAISE:
		$FocusShade.draw_rect($BoardFrame.get_rect().grow(20), Color.BLACK)
