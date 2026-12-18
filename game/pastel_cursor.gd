extends CanvasLayer

@export var arrow: Texture2D
@export var hand: Texture2D
@onready var stars: CPUParticles2D = $Stars
@onready var idle: Timer = $Idle
var pointer_position := Vector2.INF


func _ready() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_CUSTOM_CURSOR_SHAPE):
		Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, Vector2(1, 1))
		Input.set_custom_mouse_cursor(hand, Input.CURSOR_POINTING_HAND, Vector2(8, 1))
	var window := get_window()
	window.mouse_entered.connect(_sync_pointer)
	window.focus_entered.connect(_sync_pointer)
	window.size_changed.connect(_sync_pointer)
	window.mouse_exited.connect(_clear_pointer)
	window.focus_exited.connect(_clear_pointer)
	idle.timeout.connect(func() -> void: stars.emitting = true)
	_sync_pointer()


func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_clear_pointer()
	elif event is InputEventMouse and get_window().has_focus():
		_track_pointer(event.position)


func _sync_pointer() -> void:
	if get_window().has_focus() and not DisplayServer.is_touchscreen_available():
		_track_pointer(get_viewport().get_mouse_position())


func _track_pointer(at: Vector2) -> void:
	if not get_viewport().get_visible_rect().has_point(at):
		_clear_pointer()
	elif at != pointer_position:
		pointer_position = at
		stars.position = at + Vector2(4, 8)
		stars.emitting = false
		idle.start()


func _clear_pointer() -> void:
	pointer_position = Vector2.INF
	stars.emitting = false
	idle.stop()
