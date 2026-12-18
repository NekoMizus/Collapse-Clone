extends ColorRect

signal finished

@onready var stage: Node2D = $Screen/View/Stage
@onready var stoica: AnimatedSprite2D = stage.get_node("Stoica")
@onready var pose: Sprite2D = stage.get_node("Pose")
@onready var kuro: AnimatedSprite2D = stage.get_node("Kuro")
@onready var heart: Sprite2D = stage.get_node("Heart")
var timeline: Tween


func _ready() -> void:
	$Dialogue/Next.pressed.connect(_advance)
	$Dialogue/Speaker.text = "KURO"
	$Dialogue/Voice.volume_db = -10.0
	$Dialogue/Portrait.texture = kuro.sprite_frames.get_frame_texture(&"idle_down", 0)
	timeline = create_tween()
	# Yui falters, buckles, then settles after hitting the trail.
	$Screen.modulate.a = 0.0
	timeline.tween_property($Screen, "modulate:a", 1.0, 0.25)
	_poses(stage.get_node("Yui"), 0, [0.36, 0.30, 0.14, 0.11, 0.09, 0.60])
	timeline.parallel().tween_property(kuro, "position:x", 24, 0.22)
	timeline.tween_callback(kuro.play.bind(&"idle_up"))
	timeline.tween_property(stoica, "position:x", 36, 0.74)
	timeline.tween_callback(stoica.hide)
	timeline.tween_callback(pose.show)
	timeline.tween_callback($Cast.play)
	var spell := stage.get_node("Spell")
	timeline.tween_method(spell.charge, 0.0, 1.0, 0.86)
	timeline.parallel().tween_callback(pose.set_frame.bind(7)).set_delay(0.20)
	timeline.parallel().tween_callback(pose.set_frame.bind(8)).set_delay(0.44)
	timeline.tween_callback(pose.set_frame.bind(9))
	timeline.tween_method(spell.launch, 0.0, 1.0, 0.24)
	timeline.tween_callback($Blast.play)
	timeline.tween_callback(stage.get_node("Slime").hide)
	timeline.tween_method(spell.explode, 0.0, 1.0, 1.15)
	timeline.parallel().tween_callback(kuro.play.bind(&"idle_right")).set_delay(0.31)
	# The spell uses up Stoica's mana. Her wand drops and she doubles over.
	timeline.parallel().tween_callback(pose.set_frame.bind(15)).set_delay(0.39)
	timeline.parallel().tween_callback(pose.set_frame.bind(16)).set_delay(0.61)
	timeline.parallel().tween_callback(pose.set_frame.bind(17)).set_delay(0.85)
	timeline.tween_interval(0.16)
	_poses(pose, 16, [0.24, 0.42])

	# Go around to Yui's skates before turning back to face her.
	timeline.tween_property(pose, "position", Vector2(59, 35), 1.32)
	timeline.parallel().tween_property(stage, "position:x", 9, 1.32).set_trans(Tween.TRANS_SINE)
	for step in 6:
		timeline.parallel().tween_callback(pose.set_frame.bind(18 + step % 2)).set_delay(step * 0.22)
	timeline.tween_property(pose, "position:y", 45, 0.64)
	timeline.parallel().tween_callback(pose.set_frame.bind(20))
	timeline.parallel().tween_callback(pose.set_frame.bind(21)).set_delay(0.21)
	timeline.parallel().tween_callback(pose.set_frame.bind(22)).set_delay(0.43)
	timeline.tween_property(pose, "position", Vector2(55, 46), 0.62)
	timeline.parallel().tween_callback(pose.set_frame.bind(10))
	timeline.parallel().tween_callback(pose.set_frame.bind(11)).set_delay(0.22)
	timeline.parallel().tween_callback(pose.set_frame.bind(12)).set_delay(0.42)
	timeline.tween_callback(pose.set_frame.bind(13))
	timeline.tween_interval(0.12)
	timeline.tween_callback(heart.show)
	timeline.tween_property(heart, "position:y", 20, 0.62).set_trans(Tween.TRANS_SINE)
	timeline.tween_property($Screen, "modulate:a", 0.0, 1.05)
	timeline.parallel().tween_callback($Dialogue.show_line.bind("(A|bout time you showed up.)", $Dialogue.MEOW)).set_delay(0.85)
	timeline.tween_callback($Screen.hide)


func _poses(actor: Sprite2D, first: int, durations: Array) -> void:
	for i in durations.size():
		timeline.tween_callback(actor.set_frame.bind(first + i))
		timeline.tween_interval(durations[i])


func _input(event: InputEvent) -> void:
	if not $Dialogue.visible:
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z):
		get_viewport().set_input_as_handled()
		_advance()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_advance()


func _advance() -> void:
	if $Dialogue.visible and not $Dialogue.finish_line():
		finished.emit()
