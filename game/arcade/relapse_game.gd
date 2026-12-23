extends "res://game/arcade/arcade_game.gd"

const TRAY_GAP := 5
const WARNING_COLOR := Color("#d33555")

var top_tray: Panel
var top_reveal: Control
var top_button: Button
var top_faces: Array[TextureRect] = []


func _ready() -> void:
	# Copy the empty tray before Classic adds tiles and connects its button.
	top_tray = $IncomingFrame.duplicate(0)
	top_tray.name = "TopIncomingFrame"
	add_child(top_tray)
	top_reveal = top_tray.get_node("Reveal")
	top_button = top_tray.get_node("TrayButton")
	top_button.pressed.connect(_raise_row)
	board.draw.connect(_draw_gaps)
	super._ready()


func _setup_style() -> void:
	super._setup_style()
	$NextLabel.hide()
	$Ribbon.hide()
	$Ticket/BumpsTitle.text = "Row pairs"
	%Raise.text = "Push both"
	%Raise.icon = null
	for button: Button in [%Raise, %TrayButton, top_button]:
		button.tooltip_text = "Push both rows now (Space)"
		button.accessibility_name = "Push both rows now"
	guide.get_node("Cover/Rows/Heading").text = "Relapse"
	guide.get_node("Cover/Rows/LimitHint").text = "Keep a gap in each column. If the stacks touch, you lose."
	if not tutorial:
		$Lesson.show()
		$Lesson/Step.text = "NARROWEST GAP"
		$Lesson/Tip.text = "Blocks settle toward their own edge. Color bombs reach both stacks."


func _layout_board() -> void:
	super._layout_board()
	# Center the playfield between the header and footer, with one tray at each edge.
	$BoardFrame.position.y += 26
	$IncomingFrame.position.y = $BoardFrame.get_rect().end.y + TRAY_GAP
	%Raise.position.y = $IncomingFrame.position.y + 3
	%Hint.position.y = %Raise.position.y
	top_tray.size = $IncomingFrame.size
	top_tray.position = Vector2($IncomingFrame.position.x, $BoardFrame.position.y - TRAY_GAP - top_tray.size.y)
	top_button.size = top_tray.size
	top_tray.get_node("Slots").size = $IncomingFrame/Slots.size
	top_tray.get_node("Slots").scale = $IncomingFrame/Slots.scale
	top_reveal.scale = reveal.scale
	_resize_preview(round_data.settings.grid_x, top_reveal, top_faces)
	var goal := round_data.settings.rows
	guide.get_node("%Goal").text = "Survive %d row %s." % [goal, "pair" if goal == 1 else "pairs"]


func _sync_incoming() -> void:
	super._sync_incoming()
	for x in top_faces.size():
		top_faces[x].texture = board.block_texture(round_data.risers.incoming[x])


func _sync_reveal() -> void:
	super._sync_reveal()
	top_reveal.size.x = reveal.size.x


func _sync_hud() -> void:
	super._sync_hud()
	if tutorial:
		return
	var gap := round_data.risers.smallest_gap
	$Lesson/Title.text = "1 space left" if gap == 1 else "%d spaces left" % gap
	if gap <= 2:
		$Lesson/Action.text = "The stacks will collide on the next push! Clear blocks above or below each red gap."
	else:
		$Lesson/Action.text = "Each push closes the gap by two spaces. Keep the stacks from touching in any column."


func _draw_gaps() -> void:
	var risers := round_data.risers
	if board.slide_time > 0 or risers.smallest_gap > 2:
		return
	for x in risers.gaps.size():
		var gap := risers.gaps[x]
		if gap > 0 and gap <= 2:
			var area := Rect2(x * TILE, risers.top_heights[x] * TILE, TILE, gap * TILE)
			board.draw_rect(area.grow(-2), WARNING_COLOR, false, 2)


func _on_clear(points: int, cell: Vector2i) -> void:
	super._on_clear(points, cell)
	if round_data.state == ClassicRound.State.LOST:
		board.reset_view(round_data)
		_sync_controls()


func _sync_controls() -> void:
	super._sync_controls()
	top_button.disabled = %TrayButton.disabled
	if round_data.state == ClassicRound.State.LOST:
		%ModalTitle.text = "Collision!"
		%ModalBody.text = "The two stacks met.\nFinal score  %s" % _points(round_data.score)
	elif round_data.state == ClassicRound.State.WON:
		var pairs := "1 row pair" if round_data.bumps == 1 else "%d row pairs" % round_data.bumps
		%ModalBody.text = "Survived %s.\nFinal score  %s" % [pairs, _points(round_data.score)]


func _set_guide_open(open: bool) -> void:
	super._set_guide_open(open)
	if open:
		guide.get_node("%RaiseHint").text = "Both rows push every %s s. Tap either tray or press Space to push early." % String.num(round_data.row_seconds, 2)


func _draw_lesson_context() -> void:
	super._draw_lesson_context()
	if tutorial.step == Step.RAISE:
		$FocusShade.draw_rect(top_tray.get_rect(), Color.BLACK)


func _sync_lesson() -> void:
	super._sync_lesson()
	match tutorial.step:
		Step.MATCH:
			$Lesson/Tip.text = "Match 3+ by color along edges. Blocks settle back toward their own end."
		Step.COLOR:
			$Lesson/Tip.text = "Watch the top stack too. Color bombs reach both halves."
		Step.AREA:
			$Lesson/Tip.text = "Keep the stacks apart. If they touch in any column, you lose."
		Step.RAISE:
			$Lesson/Title.text = "Push both rows"
			$Lesson/Action.text = "Watch both trays fill. Wait for the push, tap either tray or press Space."
			$Lesson/Tip.text = "Each push adds one row at each end. Survive the target number of pairs to win."
