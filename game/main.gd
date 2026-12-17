extends Control

const BoardView := preload("res://game/board.gd")
const TILE := BoardView.TILE
const PAUSE_ICON := preload("res://assets/ui/pause.png")
const PLAY_ICON := preload("res://assets/ui/play.png")
const BLOCKS_PER_OCTAVE := 6.0
const MAX_CLEAR_OCTAVES := 2.0
const MISS_SOUND := preload("res://assets/audio/miss.wav")
const CLEAR_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/patricia.wav"),
	preload("res://assets/audio/riku.wav"),
	preload("res://assets/audio/stoica.wav"),
	preload("res://assets/audio/yui.wav"),
]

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
	for x in ClassicRound.COLUMNS:
		var face := TextureRect.new()
		face.position.x = x * TILE
		face.size = Vector2(TILE, TILE)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reveal.add_child(face)
		next_faces.append(face)
	%Pause.pressed.connect(_toggle_pause)
	%Help.pressed.connect(_set_guide_open.bind(true))
	close_book.pressed.connect(_set_guide_open.bind(false))
	%Raise.pressed.connect(_raise_row)
	%TrayButton.pressed.connect(_raise_row)
	%Restart.pressed.connect(_new_game)
	%Escape.pressed.connect(get_tree().quit)
	%PlayAgain.pressed.connect(_new_game)
	board.cleared.connect(_on_clear)
	board.clear_rejected.connect(_play_block_sound.bind(MISS_SOUND, 1.0))
	_new_game()


func _new_game() -> void:
	block_sound.stop()
	if pop_motion:
		pop_motion.kill()
	pop.hide()
	round_data = ClassicRound.new()
	board.reset_view(round_data)
	_sync_hud()
	_sync_incoming()
	_sync_controls()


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
		next_faces[x].texture = BoardView.NORMAL[round_data.incoming[x] - 1]
	_sync_reveal()


func _sync_reveal() -> void:
	reveal.size.x = floorf(round_data.elapsed * ClassicRound.COLUMNS * TILE / ClassicRound.ROW_SECONDS)


func _sync_hud() -> void:
	%Score.text = _points(round_data.score)
	%Bumps.text = "%d / %d" % [round_data.bumps, ClassicRound.TARGET]
	%Pips.completed = round_data.bumps
	%LimitLine.visible = round_data.top_row_occupied()


func _points(value: int) -> String:
	if value < 1000:
		return str(value)
	@warning_ignore("integer_division")
	return "%d,%03d" % [value / 1000, value % 1000]


func _play_block_sound(sound: AudioStream, pitch: float) -> void:
	block_sound.stream = sound
	block_sound.pitch_scale = pitch
	block_sound.play()


func _on_clear(points: int, cell: Vector2i) -> void:
	var extra_blocks := round_data.last_clear_size - ClassicRound.MIN_GROUP
	var octaves := minf(extra_blocks / BLOCKS_PER_OCTAVE, MAX_CLEAR_OCTAVES)
	_play_block_sound(CLEAR_SOUNDS[round_data.last_cleared_kind - 1], 2.0 ** octaves)
	_sync_hud()
	if pop_motion:
		pop_motion.kill()
	pop.text = ("Sweep!  +" if round_data.last_sweep else "+") + _points(points)
	var center := board.global_position + Vector2(cell * TILE) + Vector2(16, 0)
	pop.position = Vector2(clampf(center.x - pop.size.x / 2, 30, 456 - pop.size.x), maxf(87, center.y - 28))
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
	overlay.visible = state == ClassicRound.State.WON or state == ClassicRound.State.LOST
	%Help.disabled = guide.visible
	%Restart.disabled = guide.visible
	%Escape.disabled = guide.visible
	%Pause.disabled = overlay.visible or guide.visible
	%Pause.icon = PLAY_ICON if paused else PAUSE_ICON
	%Pause.accessibility_name = "Resume game" if paused else "Pause game"
	%Pause.tooltip_text = "Resume (P / Esc)" if paused else "Pause (P / Esc)"
	%Raise.disabled = state != ClassicRound.State.PLAYING
	%TrayButton.disabled = state != ClassicRound.State.PLAYING
	%PlayAgain.disabled = guide.visible
	if not overlay.visible:
		return
	match state:
		ClassicRound.State.WON:
			%ModalTitle.text = "Level clear!"
			%ModalBody.text = "All 20 rows raised.\nFinal score  %s" % _points(round_data.score)
		ClassicRound.State.LOST:
			%ModalTitle.text = "Stack overflow!"
			%ModalBody.text = "A block crossed the top on a bump.\nFinal score  %s" % _points(round_data.score)
	if not guide.visible:
		%PlayAgain.grab_focus()
