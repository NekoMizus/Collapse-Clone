extends "res://game/arcade/arcade_game.gd"

const TRAY_GAP := 5


func _setup_style() -> void:
	super()
	$Ribbon.hide()
	$NextLabel.hide()
	$Lesson.show()
	$Ticket/BumpsTitle.text = "Turns"
	%Raise.icon = null
	# The tray travels behind the board on the same clock as the blocks.
	move_child($IncomingFrame, $BoardFrame.get_index())
	board.draw.connect(_place_tray)
	guide.get_node("Cover/Rows/Heading").text = "Gravity"
	guide.get_node("Cover/Rows/LimitHint").text = "Every %d turns, the blocks follow the tray to the other end." % ClassicRound.TURNS_PER_FLIP


func _layout_board() -> void:
	super()
	$BoardFrame.position.y += 26
	guide.get_node("%Goal").text = "Survive %d turns to win." % round_data.settings.rows


func _place_tray() -> void:
	var frame: Rect2 = $BoardFrame.get_rect()
	var top: float = frame.position.y - $IncomingFrame.size.y - TRAY_GAP
	var bottom := frame.end.y + TRAY_GAP
	var progress := board.flip_remaining if round_data.pushing_down else 1.0 - board.flip_remaining
	$IncomingFrame.position.y = roundf(lerpf(top, bottom, progress))


func _sync_hud() -> void:
	super()
	_place_tray()
	var down := round_data.pushing_down
	%LimitLine.position.y = board.size.y - %LimitLine.size.y if down else 0.0
	%Raise.text = "↓  Push row" if down else "↑  Push row"
	var edge := "top" if down else "bottom"
	for button: Button in [%Raise, %TrayButton]:
		button.tooltip_text = "Push a row from the %s (Space)" % edge
		button.accessibility_name = button.tooltip_text
	if tutorial and not tutorial.practicing:
		return
	_sync_countdown(edge, "bottom" if down else "top")


func _sync_countdown(edge: String, limit: String) -> void:
	var turns := ClassicRound.TURNS_PER_FLIP - round_data.bumps % ClassicRound.TURNS_PER_FLIP
	var left := round_data.settings.rows - round_data.bumps
	$Lesson/Step.text = "ROWS FROM THE " + edge.to_upper()
	if left < turns:
		$Lesson/Title.text = "Last turn!" if left == 1 else "%d turns left" % left
		$Lesson/Action.text = "Each clear adds one row from the %s. Keep blocks from crossing the %s to finish the level." % [edge, limit]
		if tutorial:
			$Lesson/Action.text = "Gravity flipped! Clear a group or tap the top tray to push your first row down."
	else:
		$Lesson/Title.text = "Flip next turn!" if turns == 1 else "Flip in %d turns" % turns
		$Lesson/Action.text = "Each clear adds a row from the %s. When gravity flips, the tray and blocks slide to the %s." % [edge, limit]
	$Lesson/Tip.text = "Tap the tray or press Space to push without clearing. This counts as a turn."
	if %LimitLine.visible:
		$Lesson/Tip.text = "Shorten every column touching the red line this turn or you’ll lose."


func _sync_controls() -> void:
	super()
	if round_data.state == ClassicRound.State.LOST:
		var edge := "bottom" if round_data.pushing_down else "top"
		%ModalBody.text = "A row pushed past the %s.\nFinal score  %s" % [edge, _points(round_data.score)]
	elif round_data.state == ClassicRound.State.WON:
		%ModalBody.text = "Survived %d turns.\nFinal score  %s" % [round_data.bumps, _points(round_data.score)]


func _set_guide_open(open: bool) -> void:
	super(open)
	if open:
		guide.get_node("%RaiseHint").text = "Clear blocks or tap the tray to add a row. Don’t push blocks past the opposite edge."


func _sync_lesson() -> void:
	if tutorial.practicing:
		$FocusShade.hide()
		$Lesson.z_index = 0
		return
	super()
	if tutorial.step == Step.AREA:
		$Lesson/Tip.text = "Leave room across from the tray. If a push sends a block off the board, you lose."
	elif tutorial.step == Step.RAISE:
		$Lesson/Title.text = "Push a row"
		$Lesson/Tip.text = "Then play until turn %d to see the tray and blocks slide to the top." % ClassicRound.TURNS_PER_FLIP
