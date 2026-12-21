extends "res://game/story/battle/battle_cut_in.gd"

const SHEET := preload("res://assets/effects/stoica_special.png")
const CAST := preload("res://assets/audio/battle/stoica_cast.wav")
const CHIME := preload("res://assets/audio/menu/menu_sparkle.wav")
const GRID := Vector2i(8, 10)
const FRAME_COUNT := GRID.x * GRID.y
const DURATION := FRAME_COUNT / 20.0
# The first close-up is frame 46 in Aseprite's one-based timeline.
const KISS := 45.0 / FRAME_COUNT


func play() -> Tween:
	var motion := create_tween()
	motion.tween_callback(_sound.bind(CAST, -14.0, 1.3))
	motion.tween_method(_advance, 0.0, KISS, DURATION * KISS)
	motion.tween_callback(_sound.bind(CHIME, -9.0))
	motion.tween_method(_advance, KISS, 1.0, DURATION * (1.0 - KISS))
	return motion


func _draw() -> void:
	var time := progress * FRAME_COUNT
	if time < 1.0 or time >= FRAME_COUNT:
		return
	# Follow the four-frame opening and six-frame closing of the star border.
	_dim_battle(smoothstep(0.0, 1.0, minf(time / 4.0, (FRAME_COUNT - time) / 6.0)))
	var frame := floori(time)
	@warning_ignore("integer_division")
	var cell := Vector2(frame % GRID.x, frame / GRID.x)
	var frame_size := SHEET.get_size() / Vector2(GRID)
	var extent := (frame_size * (size.x / frame_size.x)).round()
	var target := Rect2(((size - extent) * 0.5).round(), extent)
	draw_texture_rect_region(SHEET, target, Rect2(cell * frame_size, frame_size))
