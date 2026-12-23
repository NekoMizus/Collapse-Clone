extends "res://game/arcade/arcade_game.gd"


func _create_round() -> ClassicRound:
	var game := super()
	game.enable_shuffle()
	return game


func _setup_style() -> void:
	super()
	%Raise.hide()
	%TrayButton.hide()
	%Hint.position.x = %Raise.position.x
	guide.get_node("Cover/Rows/Heading").text = "Shuffle"
	if tutorial:
		board.draw.connect(_sync_focus)
	else:
		$Lesson.show()
		$Lesson/Step.text = "SHUFFLE"
		$Lesson/Title.text = "Clear to shuffle"
		$Lesson/Action.text = "Clear a group or tap a bomb. One row rises, then all blocks shuffle, including the new row."


func _raise_row() -> void:
	# The tray is a preview. Space cannot skip a turn.
	pass


func _sync_hud() -> void:
	super()
	if not tutorial:
		$Lesson/Tip.text = "The stack keeps its shape. Look for new matches after each shuffle."
		if %LimitLine.visible:
			$Lesson/Tip.text = "Make room in every column touching the red line before the next row rises!"


func _sync_controls() -> void:
	super()
	%Raise.disabled = true
	%TrayButton.disabled = true
	if round_data.shuffle.no_moves:
		%ModalTitle.text = "No moves left"
		%ModalBody.text = "Too few blocks of each color to match.\nFinal score  %s" % _points(round_data.score)


func _set_guide_open(open: bool) -> void:
	super(open)
	if open:
		guide.get_node("%RaiseHint").text = "Only a clear raises a row. Then all blocks shuffle, keeping the stack’s shape."


func _sync_focus() -> void:
	# Wait for the new faces before highlighting the next bomb.
	$FocusShade.visible = not tutorial.practicing and board.slide_time <= 0 and tutorial.state == ClassicRound.State.PLAYING


func _sync_lesson() -> void:
	super()
	_sync_focus()
	match tutorial.step:
		Step.MATCH:
			$Lesson/Tip.text = "Each clear raises one row, then shuffles all the blocks. Watch where the blue bomb lands."
		Step.COLOR:
			$Lesson/Tip.text = "The stack kept its shape. Even bombs and blank blocks changed places."
		Step.AREA:
			$Lesson/Tip.text = "Bombs also raise one row and shuffle the board. Look for a new group after the blast."
		Step.RAISE:
			$Lesson/Title.text = "One more clear"
			$Lesson/Action.text = "Find a group of 3 or more blocks of one color. Tap it to raise the last row."
			$Lesson/Tip.text = "Take your time. Only a successful clear moves the stack up."
