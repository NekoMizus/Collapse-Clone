extends "res://game/arcade/arcade_game.gd"

const PuzzleRound := preload("res://game/arcade/puzzle_round.gd")

var puzzle: PuzzleRound


func _create_round() -> ClassicRound:
	puzzle = PuzzleRound.new(level, encounter)
	return puzzle


func _setup_style() -> void:
	set_process(false)
	$IncomingFrame.hide()
	$NextLabel.hide()
	%Raise.hide()
	$Ticket/BumpsTitle.text = "Clicks left"
	%Pips.target = puzzle.picture.clicks
	$Picture.texture = PuzzleRound.Puzzles.thumbnail(level)
	$Lesson.show()
	$Lesson/Title.text = puzzle.picture.title
	$Lesson/Action.text = "Clear the picture. Tap groups of 3 or more of one color joined along edges. Only clears use clicks."
	$Lesson/Tip.text = "No new rows. You lose if you run out of clicks or matches with blocks left."
	%Hint.position = Vector2(490, 618)
	%Hint.size = Vector2(346, 44)
	%Hint.tooltip_text = "Highlight the highest-scoring group. Puzzle hints cost 10× the usual points."
	var matches := guide.get_node("Cover/Matches")
	for i in 4:
		var kind := 3 if i == 1 else 1
		matches.get_node("Face%d" % (i + 1)).texture = board.block_texture(kind | ClassicRound.BLANK_FLAG)
	matches.get_node("MatchHint").text = "Match 3+ along edges by color. Let blocks fall and slide together."
	matches.get_node("Block").text = "Each block"
	guide.get_node("Cover/Rows/Heading").text = "Puzzle"
	guide.get_node("%Goal").text = "Clear all blocks in %d clicks." % puzzle.clicks_left
	guide.get_node("%RaiseHint").text = "Only clears use clicks. Run out of clicks or matches with blocks left and you lose."
	guide.get_node("Cover/Rows/LimitHint").text = "Hints cost 10× the usual points and highlight the biggest group."


func _raise_row() -> void:
	pass


func _sync_hint_button() -> void:
	super._sync_hint_button()
	%Hint.text = "Hint   ·   %s points" % _points(puzzle.hint_price)


func _sync_hud() -> void:
	%Score.text = _points(puzzle.score)
	%Bumps.text = "%d / %d" % [puzzle.clicks_left, puzzle.picture.clicks]
	%Pips.completed = puzzle.clicks_left
	%LimitLine.hide()
	var left := puzzle.cells.size() - puzzle.cells.count(0)
	$Lesson/Step.text = "1 BLOCK LEFT" if left == 1 else "%d BLOCKS LEFT" % left


func _on_clear(points: int, cell: Vector2i) -> void:
	super._on_clear(points, cell)
	if puzzle.is_finished():
		board.reset_view(puzzle)
		_sync_controls()
		if puzzle.state == ClassicRound.State.WON:
			level_cleared.emit()


func _sync_controls() -> void:
	super._sync_controls()
	%Raise.disabled = true
	%TrayButton.disabled = true
	if puzzle.state == ClassicRound.State.WON:
		var used: int = puzzle.picture.clicks - puzzle.clicks_left
		%ModalBody.text = "Picture cleared in %d clicks!\nFinal score  %s" % [used, _points(puzzle.score)]
	elif puzzle.state == ClassicRound.State.LOST:
		%ModalTitle.text = "Out of clicks!" if puzzle.clicks_left == 0 else "No matches!"
		var left := puzzle.cells.size() - puzzle.cells.count(0)
		var blocks := "1 block left" if left == 1 else "%d blocks left" % left
		%ModalBody.text = "%s. Try a different order.\nFinal score  %s" % [blocks, _points(puzzle.score)]
