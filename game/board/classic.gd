extends Control

const BoardView := preload("res://game/board/board.gd")
const Shape := ClassicRound.Shape
const TILE := BoardView.TILE
const BOARD_AREA := Rect2(66, 113, 384, 512)
const PAUSE_ICON := preload("res://assets/ui/icons/pause.png")
const PLAY_ICON := preload("res://assets/ui/icons/play.png")
const BLOCKS_PER_OCTAVE := 6.0
const MAX_CLEAR_OCTAVES := 2.0
const BLAST_SOUND := preload("res://assets/audio/battle/ember_blast.wav")
const MISS_SOUND := preload("res://assets/audio/board/miss.wav")
const CLEAR_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/board/patricia.wav"),
	preload("res://assets/audio/board/riku.wav"),
	preload("res://assets/audio/board/stoica.wav"),
	preload("res://assets/audio/board/yui.wav"),
]

@export var encounter: ClassicSettings

@onready var board: BoardView = %Board
@onready var block_sound: AudioStreamPlayer = $BlockSound
@onready var reveal: Control = %Reveal
@onready var overlay: ColorRect = %Overlay
@onready var guide: ColorRect = %Guide
@onready var close_book: Button = guide.get_node("%CloseBook")
@onready var pop: Label = %Pop

var round_data: ClassicRound
var next_faces: Array[TextureRect] = []
var pop_motion: Tween
var resume_after_guide := false


func _ready() -> void:
	%Pause.pressed.connect(_toggle_pause)
	%Help.pressed.connect(_set_guide_open.bind(true))
	close_book.pressed.connect(_set_guide_open.bind(false))
	%Raise.pressed.connect(_raise_row)
	%Hint.pressed.connect(_buy_hint)
	%TrayButton.pressed.connect(_raise_row)
	%Restart.pressed.connect(_new_game)
	%Escape.pressed.connect(_leave_game)
	%PlayAgain.pressed.connect(_play_again)
	board.cleared.connect(_on_clear)
	board.clear_rejected.connect(_play_block_sound.bind(MISS_SOUND, 1.0))
	_new_game()


func _create_round() -> ClassicRound:
	return ClassicRound.new(-1, encounter)


func _show_suit_examples(blank_heart := false) -> void:
	var matches := guide.get_node("Cover/Matches")
	var yui := ClassicSettings.Favor.YUI
	var diameter := 2 * round_data.black_bomb_radius + 1
	matches.get_node("MatchHint").text = "Match 3+ along edges by color. Tap bombs to clear their color. Black bombs clear a %d×%d area." % [diameter, diameter]
	matches.get_node("Block").text = "Each block"
	matches.get_node("Face1").texture = board.block_texture(ClassicRound.shaped_block(yui, Shape.SPADE))
	matches.get_node("Face2").texture = board.block_texture(ClassicSettings.Favor.STOICA | ClassicRound.BOMB_FLAG)
	matches.get_node("Face3").texture = board.block_texture(ClassicRound.shaped_block(yui, Shape.HEART, blank_heart))
	matches.get_node("Face4").texture = board.block_texture(ClassicRound.BLACK_BOMB)


func _leave_game() -> void:
	get_tree().quit()


func _play_again() -> void:
	_new_game()


func _new_game() -> void:
	block_sound.stop()
	if pop_motion:
		pop_motion.kill()
	pop.hide()
	round_data = _create_round()
	_layout_board()
	board.reset_view(round_data)
	_sync_hud()
	_sync_incoming()
	_sync_controls()


func _layout_board() -> void:
	var rules := round_data.settings
	var grid := Vector2(rules.grid_x, rules.grid_y)
	var tile_pixels := floorf(minf(TILE, minf(BOARD_AREA.size.x / grid.x, BOARD_AREA.size.y / grid.y)))
	var zoom := Vector2.ONE * tile_pixels / TILE
	var display_size := grid * tile_pixels
	var origin := (BOARD_AREA.get_center() - display_size / 2).floor()
	$BoardFrame.position = origin - Vector2(10, 10)
	$BoardFrame.size = display_size + Vector2(20, 20)
	for layer: Control in [$BoardFrame/Cells, $BoardFrame/Sky, $BoardFrame/BoardClip]:
		layer.size = grid * TILE
		layer.scale = zoom
	board.size = grid * TILE
	%LimitLine.size.x = board.size.x
	$Ribbon.position = Vector2(BOARD_AREA.get_center().x - $Ribbon.size.x / 2, origin.y - 24)

	if round_data.incoming.is_empty():
		return
	var tray_y := origin.y + display_size.y + 37
	$IncomingFrame.position = Vector2(origin.x - 6, tray_y)
	$IncomingFrame.size = Vector2(display_size.x + 12, tile_pixels + 12)
	%TrayButton.size = $IncomingFrame.size
	$IncomingFrame/Slots.size = Vector2(grid.x * TILE, TILE)
	$IncomingFrame/Slots.scale = zoom
	reveal.scale = zoom
	$NextLabel.position = Vector2(origin.x - 5, tray_y - 23)
	%Raise.position.y = tray_y + 3
	%Hint.position.y = tray_y + 3
	_resize_preview(rules.grid_x, reveal, next_faces)
	%Pips.target = rules.rows
	guide.get_node("%Goal").text = "Raise %d %s to win." % [rules.rows, "row" if rules.rows == 1 else "rows"]


func _resize_preview(columns: int, tray: Control, faces: Array[TextureRect]) -> void:
	while faces.size() > columns:
		var excess: TextureRect = faces.pop_back()
		excess.free()
	while faces.size() < columns:
		var face := TextureRect.new()
		face.position.x = faces.size() * TILE
		face.size = Vector2(TILE, TILE)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray.add_child(face)
		faces.append(face)


func _process(delta: float) -> void:
	if not round_data or round_data.state != ClassicRound.State.PLAYING:
		return
	var before := round_data.bumps
	round_data.advance(delta)
	if round_data.bumps != before or round_data.state != ClassicRound.State.PLAYING:
		_after_bump()
	else:
		_sync_reveal()


func _raise_row() -> void:
	if round_data.state != ClassicRound.State.PLAYING:
		return
	round_data.bump()
	_after_bump()


func _buy_hint() -> void:
	if round_data.buy_hint():
		board.queue_redraw()
		_sync_hud()
		_sync_hint_button()


func _sync_hint_button() -> void:
	var button: Button = %Hint
	button.text = _points(round_data.hint_price)
	button.accessibility_name = "Hint, %s points" % button.text
	button.disabled = not round_data.can_buy_hint()


func _after_bump() -> void:
	if round_data.state == ClassicRound.State.PLAYING:
		board.start_slide(true)
	else:
		board.reset_view(round_data)
	_sync_hud()
	_sync_incoming()
	_sync_controls()


func _sync_incoming() -> void:
	for x in next_faces.size():
		next_faces[x].texture = board.block_texture(round_data.incoming[x])
	_sync_reveal()


func _sync_reveal() -> void:
	var fraction := 1.0 if round_data.rise_on_clear else round_data.elapsed / round_data.row_seconds
	reveal.size.x = floorf(fraction * board.size.x)


func _sync_hud() -> void:
	%Score.text = _points(round_data.score)
	%Bumps.text = "%d / %d" % [round_data.bumps, round_data.settings.rows]
	%Pips.completed = round_data.bumps
	%LimitLine.visible = not round_data.risers and round_data.top_row_occupied()


func _points(value: int) -> String:
	if value < 1000:
		return str(value)
	@warning_ignore("integer_division")
	return "%d,%03d" % [value / 1000, value % 1000]


func _play_block_sound(sound: AudioStream, pitch: float) -> void:
	block_sound.stream = sound
	block_sound.pitch_scale = pitch
	block_sound.play()


func _clear_caption(points: int) -> String:
	return ("Sweep!  +" if round_data.last_sweep else "+") + _points(points)


func _on_clear(points: int, cell: Vector2i) -> void:
	var extra_blocks := round_data.last_clear_size - ClassicRound.MIN_GROUP
	var octaves := minf(extra_blocks / BLOCKS_PER_OCTAVE, MAX_CLEAR_OCTAVES)
	if round_data.last_cleared_kind == ClassicRound.BLACK_KIND:
		_play_block_sound(BLAST_SOUND, 1.0)
	else:
		_play_block_sound(CLEAR_SOUNDS[round_data.last_cleared_kind - 1], 2.0 ** octaves)
	if round_data.rise_on_clear:
		_after_bump()
	else:
		_sync_hud()
		_sync_hint_button()
	if pop_motion:
		pop_motion.kill()
	pop.text = _clear_caption(points)
	pop.reset_size()
	var board_to_game := get_global_transform().affine_inverse() * board.get_global_transform()
	var center := board_to_game * (Vector2(cell * TILE) + Vector2(TILE / 2.0, 0))
	pop.position.x = clampf(center.x - pop.size.x / 2, 30, 456 - pop.size.x)
	pop.position.y = maxf(87, center.y - maxf(28, pop.size.y))
	pop.modulate.a = 1.0
	pop.show()
	pop_motion = create_tween().set_parallel()
	pop_motion.tween_property(pop, "position:y", pop.position.y - 24, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pop_motion.tween_property(pop, "modulate:a", 0.0, 0.35).set_delay(0.35)
	pop_motion.chain().tween_callback(pop.hide)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not round_data:
		return
	if guide.visible:
		if event.keycode == KEY_ESCAPE:
			_set_guide_open(false)
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_ESCAPE, KEY_P:
			_toggle_pause()
		KEY_SPACE:
			if overlay.visible:
				return
			_raise_row()
		_:
			return
	get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	round_data.toggle_pause()
	block_sound.stream_paused = round_data.state == ClassicRound.State.PAUSED
	if pop_motion and pop_motion.is_valid():
		if round_data.state == ClassicRound.State.PAUSED:
			pop_motion.pause()
		elif round_data.state == ClassicRound.State.PLAYING:
			pop_motion.play()
	board.refresh_hover()
	_sync_controls()


func _set_guide_open(open: bool) -> void:
	if open == guide.visible:
		return
	if open:
		resume_after_guide = round_data.state == ClassicRound.State.PLAYING
	guide.visible = open
	if open and round_data.rise_on_clear:
		guide.get_node("%RaiseHint").text = "Each clear raises one row. Click the tray or press Space to raise a row without clearing."
	elif open and round_data.drop_on_clear:
		guide.get_node("%RaiseHint").text = "Rows rise every %s s. Each clear drops one block from above. It may be a bomb!" % String.num(round_data.row_seconds, 2)
	elif open and not round_data.incoming.is_empty():
		guide.get_node("%RaiseHint").text = "A row rises every %s seconds. Click the next-row tray or press Space to raise it early." % String.num(round_data.row_seconds, 2)
	if resume_after_guide:
		_toggle_pause()
	else:
		_sync_controls()
	if open:
		close_book.grab_focus()
	else:
		%Help.grab_focus()


func _sync_controls() -> void:
	var state := round_data.state
	var paused := state == ClassicRound.State.PAUSED
	overlay.visible = round_data.is_finished()
	%Help.disabled = guide.visible
	%Restart.disabled = guide.visible
	%Escape.disabled = guide.visible
	%Pause.disabled = overlay.visible or guide.visible
	%Pause.icon = PLAY_ICON if paused else PAUSE_ICON
	%Pause.accessibility_name = "Resume game" if paused else "Pause game"
	%Pause.tooltip_text = "Resume (P / Esc)" if paused else "Pause (P / Esc)"
	%Raise.disabled = state != ClassicRound.State.PLAYING
	_sync_hint_button()
	%TrayButton.disabled = state != ClassicRound.State.PLAYING
	%PlayAgain.disabled = guide.visible
	if not overlay.visible:
		return
	match state:
		ClassicRound.State.WON:
			%ModalTitle.text = "Level clear!"
			%ModalBody.text = "%d / %d rows raised.\nFinal score  %s" % [round_data.bumps, round_data.settings.rows, _points(round_data.score)]
		ClassicRound.State.LOST:
			%ModalTitle.text = "Stack overflow!"
			%ModalBody.text = "A block crossed the top on a bump.\nFinal score  %s" % _points(round_data.score)
	if not guide.visible:
		%PlayAgain.grab_focus()
