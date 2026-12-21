extends "res://game/story/battle/battle_cut_in.gd"

const SHEET := preload("res://assets/effects/yui_special.png")
const CHARGE := preload("res://assets/audio/battle/stoica_cast.wav")
const BEAM := preload("res://assets/audio/menu/menu_magic_beam.wav")
const CHIME := preload("res://assets/audio/menu/menu_sparkle.wav")
const GRID := Vector2i(8, 6)
const FRAME_COUNT := GRID.x * GRID.y
const FRAME_SECONDS := 0.08
const DURATION := FRAME_COUNT * FRAME_SECONDS


func play() -> Tween:
	var motion := create_tween().set_parallel()
	motion.tween_method(_advance, 0.0, 1.0, DURATION)
	# Start each sound on the first frame of the Heart, Recoil and Peace tags.
	motion.tween_callback(_sound.bind(CHARGE, -14.0, 1.85)).set_delay(10 * FRAME_SECONDS)
	motion.tween_callback(_sound.bind(BEAM, -9.0)).set_delay(20 * FRAME_SECONDS)
	motion.tween_callback(_sound.bind(CHIME, -9.0)).set_delay(41 * FRAME_SECONDS)
	return motion


func _draw() -> void:
	var frame := floori(progress * FRAME_COUNT)
	if frame >= FRAME_COUNT:
		return
	_dim_battle(1.0)
	_draw_sheet_frame(SHEET, GRID, frame)
