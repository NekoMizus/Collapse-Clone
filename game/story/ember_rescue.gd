extends ColorRect

signal finished

@onready var stage: Node2D = $Screen/View/Stage
@onready var stoica: AnimatedSprite2D = stage.get_node("Stoica")
@onready var pose: Sprite2D = stage.get_node("Pose")
@onready var kuro: AnimatedSprite2D = stage.get_node("Kuro")
@onready var heart: Sprite2D = stage.get_node("Heart")
var timeline: Tween


func _ready() -> void:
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
	timeline.parallel().tween_callback(pose.set_frame.bind(6)).set_delay(0.39)
	timeline.parallel().tween_callback(kuro.play.bind(&"idle_right")).set_delay(0.31)
	timeline.tween_interval(0.30)

	# Follow Stoica back to Yui. Keep the two faces aligned on the pixel grid.
	timeline.tween_callback(pose.hide)
	timeline.tween_callback(stoica.play.bind(&"walk_down"))
	timeline.tween_callback(stoica.show)
	timeline.tween_property(stoica, "position", Vector2(34, 43), 0.76)
	timeline.parallel().tween_property(stage, "position:x", 16, 0.76).set_trans(Tween.TRANS_SINE)
	timeline.tween_callback(stoica.hide)
	timeline.tween_callback(pose.show)
	timeline.tween_callback(pose.set_position.bind(Vector2(34, 43)))
	_poses(pose, 10, [0.25, 0.18, 0.16])
	timeline.parallel().tween_property(pose, "position:x", 36, 0.16)
	timeline.tween_callback(pose.set_frame.bind(13))
	timeline.tween_interval(0.12)
	timeline.tween_callback(heart.show)
	timeline.tween_property(heart, "position:y", 22, 0.62).set_trans(Tween.TRANS_SINE)
	timeline.tween_property($Screen, "modulate:a", 0.0, 1.05)
	timeline.parallel().tween_property($Closing, "modulate:a", 1.0, 0.65).set_delay(0.74)
	timeline.tween_callback($Screen.hide)


func _poses(actor: Sprite2D, first: int, durations: Array) -> void:
	for i in durations.size():
		timeline.tween_callback(actor.set_frame.bind(first + i))
		timeline.tween_interval(durations[i])


func _input(event: InputEvent) -> void:
	if $Screen.visible:
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if click or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z):
		get_viewport().set_input_as_handled()
		finished.emit()
