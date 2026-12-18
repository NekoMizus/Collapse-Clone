extends GutTest


func after_each() -> void:
	PastelCursor._clear_pointer()


func test_stars_start_at_rest_and_stop_when_the_pointer_moves() -> void:
	var at := Vector2(100, 85)
	PastelCursor._track_pointer(at)
	assert_false(PastelCursor.stars.emitting)
	await wait_for_signal(PastelCursor.idle.timeout, 1.0)
	assert_true(PastelCursor.stars.emitting)
	PastelCursor._track_pointer(at)
	assert_true(PastelCursor.stars.emitting)
	PastelCursor._track_pointer(at + Vector2.RIGHT)
	assert_false(PastelCursor.stars.emitting)
	assert_false(PastelCursor.idle.is_stopped())
	PastelCursor._track_pointer(Vector2(-10, -10))
	assert_true(PastelCursor.idle.is_stopped())


func test_touch_and_its_emulated_mouse_motion_leave_the_rain_off() -> void:
	PastelCursor._track_pointer(Vector2(90, 120))
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	PastelCursor._input(touch)
	var motion := InputEventMouseMotion.new()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	motion.position = Vector2(90, 120)
	PastelCursor._input(motion)
	assert_true(PastelCursor.idle.is_stopped())
	assert_false(PastelCursor.stars.emitting)
