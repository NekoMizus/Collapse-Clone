extends "res://game/board/classic.gd"

signal return_requested
signal level_cleared

const Tutorial := preload("res://game/arcade/tutorial_round.gd")
const Step := Tutorial.Step
const TITLES := ["Match colors", "Color bomb", "Black bomb", "Raise a row"]

var tutorial: Tutorial
var style: ArcadeStyle
var level := 1


func _ready() -> void:
	encounter = style.rules_for(level)
	$Mode.text = "%s   /   LEVEL %02d" % [style.title.to_upper(), level]
	%Escape.tooltip_text = "Return to level select"
	%Escape.accessibility_name = %Escape.tooltip_text
	super._ready()
	_setup_style()


func _setup_style() -> void:
	$Lesson.visible = level == 1
	if level == 1:
		$Mode.text += "   /   TUTORIAL"
		%Hint.hide()
		board.hint_bounds_drawn.connect(_focus_blocks)
		$FocusShade.draw.connect(_draw_lesson_context)
	set_process(not style.rise_on_clear)
	_show_suit_examples(true)


func _create_round() -> ClassicRound:
	if level == 1:
		tutorial = Tutorial.new(style, encounter)
		return tutorial
	var game := ClassicRound.new(-1, encounter, ClassicRound.BlockSet.SUITS_WITH_BLANKS, style.two_sided)
	game.rise_on_clear = style.rise_on_clear
	game.flip_gravity = style.flip_gravity
	game.drop_on_clear = style.drop_on_clear
	return game


func _raise_row() -> void:
	if tutorial and tutorial.step != Step.RAISE:
		return
	super._raise_row()


func _on_clear(points: int, cell: Vector2i) -> void:
	super._on_clear(points, cell)
	if tutorial and not style.rise_on_clear:
		_sync_controls()


func _after_bump() -> void:
	super._after_bump()
	if round_data.state == ClassicRound.State.WON:
		level_cleared.emit()


func _sync_controls() -> void:
	super._sync_controls()
	if tutorial:
		_sync_lesson()
	if round_data.state == ClassicRound.State.WON:
		%PlayAgain.text = "Return to levels"
		if tutorial:
			%ModalTitle.text = "Tutorial clear!"
	elif round_data.state == ClassicRound.State.LOST:
		%PlayAgain.text = "Retry level"


func _play_again() -> void:
	if round_data.state == ClassicRound.State.WON:
		_leave_game()
	else:
		_new_game()


func _leave_game() -> void:
	return_requested.emit()


func _focus_blocks(bounds: Rect2) -> void:
	# Use the drawn tiles so the frame follows a rising row or a falling bomb.
	var board_to_game := get_global_transform().affine_inverse() * board.get_global_transform()
	$FocusShade.material.set_shader_parameter("target", board_to_game * bounds)
	$FocusShade.queue_redraw()


func _draw_lesson_context() -> void:
	# Black draw commands tell the shade shader to restore the original pixels.
	var shade: ColorRect = $FocusShade
	if tutorial.step == Step.RAISE:
		var progress: Rect2 = $Ticket/BumpsTitle.get_rect().merge(%Pips.get_rect())
		shade.draw_rect($Ticket.get_transform() * progress.grow(4), Color.BLACK)
	elif style.rise_on_clear and tutorial.step == Step.MATCH:
		shade.draw_rect($IncomingFrame.get_rect(), Color.BLACK)
	var board_to_game := get_global_transform().affine_inverse() * board.get_global_transform()
	var target: Rect2 = shade.material.get_shader_parameter("target")
	var arrow_y := target.position.y
	for tile in board.preview_tiles.values():
		var rect: Rect2 = board_to_game * tile.intersection(Rect2(Vector2.ZERO, board.size))
		if rect.has_area():
			shade.draw_rect(rect, Color.BLACK)
			if rect.position.x <= target.get_center().x and rect.end.x > target.get_center().x:
				arrow_y = minf(arrow_y, rect.position.y)
	shade.material.set_shader_parameter("arrow_y", arrow_y)


func _sync_lesson() -> void:
	var step := tutorial.step
	board.preview_tiles.clear()
	for index in tutorial.blast_preview:
		board.preview_tiles[index] = Rect2()
	board.queue_redraw()
	$FocusShade.queue_redraw()
	$FocusShade.visible = tutorial.state == ClassicRound.State.PLAYING
	$Lesson.z_index = 5 if $FocusShade.visible else 0
	if step == Step.RAISE:
		var tray: Rect2 = $IncomingFrame.get_rect().merge(%Raise.get_rect())
		$FocusShade.material.set_shader_parameter("target", tray)
	else:
		%Raise.disabled = true
		%TrayButton.disabled = true
	$Lesson/Step.text = "TUTORIAL    /    %d OF 4" % (step + 1)
	$Lesson/Title.text = TITLES[step]
	var action := ""
	var tip := ""
	match step:
		Step.MATCH:
			action = "Tap a green block under the gold arrow. Different shapes and blank faces still match."
			tip = "Match 3 or more of one color. They must touch along the edges."
			if style.rise_on_clear:
				tip = "Take your time. Each clear raises the row you see in the tray."
			elif style.drop_on_clear:
				tip = "Watch the top of the board. Every clear drops one new block."
		Step.COLOR:
			action = "Tap the blue bomb in the gold frame. It clears all blue blocks on the board, even distant ones."
			tip = "You can tap a bomb on its own. It doesn’t need a group."
			if style.rise_on_clear:
				tip = "The bomb came up with the row. Clearing it will raise another row."
			elif style.drop_on_clear:
				tip = "A bomb just fell! In regular Panic levels, a random block drops after each clear."
		Step.AREA:
			var span := 2 * tutorial.black_bomb_radius + 1
			action = "Tap the black bomb in the gold frame. The colored blocks show its %d×%d blast area." % [span, span]
			tip = "Keep the stack low. If a row pushes a block past the top, you lose."
		Step.RAISE:
			action = "Watch the highlighted tray fill. Wait for the row to rise or tap the tray to raise it now."
			tip = "In regular levels, the timer runs from the start. Reach the row goal to win."
			if style.rise_on_clear:
				action = "Tap the highlighted tray or press Space to raise it without clearing a group."
				tip = "Use this when you run out of matches. Reach the row goal to win."
	$Lesson/Action.text = action
	$Lesson/Tip.text = tip
