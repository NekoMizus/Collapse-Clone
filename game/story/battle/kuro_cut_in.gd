extends "res://game/story/battle/battle_cut_in.gd"

const CAT := preload("res://assets/overworld/party/cat.tres")
const RIKU := preload("res://assets/overworld/party/riku.tres")
const MEOW := preload("res://assets/audio/dialogue/kuro_meow.ogg")
const MAGIC := preload("res://assets/audio/menu/menu_magic_beam.wav")
const TURN := [&"idle_down", &"idle_left", &"idle_up", &"idle_right"]
const BANDS := [Color("#522e61"), Color("#ffdf9d"), Color("#bc4274"),
		Color("#e66074"), Color("#fb836a"), Color("#ffac60"), Color("#ffcb73")]
var returning: bool


func _init(reverse: bool) -> void:
	returning = reverse


func play() -> Tween:
	var motion := create_tween()
	if not returning:
		motion.tween_interval(0.35)
	motion.tween_callback(_sound.bind(MAGIC if returning else MEOW))
	motion.tween_method(_advance, 0.0, 0.5, 0.45 if returning else 0.95)
	motion.tween_callback(_sound.bind(MEOW if returning else MAGIC))
	motion.tween_method(_advance, 0.5, 1.0, 0.65 if returning else 1.05)
	return motion


func _draw() -> void:
	# Streaks travel in the opposite direction on the way back.
	var direction := -1 if returning else 1
	if not _draw_backdrop(BANDS, direction * progress, Color("#fff0ac88")):
		return
	var t := progress
	var center := (size * 0.5).round()
	var spin := smoothstep(0.30, 0.70, t)
	var frame: StringName = TURN[int(spin * 8) % 4]
	var actor := CAT if (t < 0.5) != returning else RIKU
	var entry := 1.0 - smoothstep(0.05, 0.26, t)
	var exit := smoothstep(0.79, 0.97, t)
	var offset_x := direction * (exit - entry) * (center.x + 112)
	var pos := center + Vector2(offset_x, 18 - 42 * sin(spin * PI)).round()
	if entry > 0.0 or exit > 0.0:
		frame = &"walk_right" if direction > 0 else &"walk_left"
	var sprite := actor.get_frame_texture(frame, int(t * 24) % actor.get_frame_count(frame))
	draw_texture_rect(sprite, Rect2(pos - Vector2(96, 96), Vector2(192, 192)), false)
	var flash := 1.0 - smoothstep(0.015, 0.10, absf(t - 0.5))
	if flash > 0:
		draw_circle(pos, 136 * flash, Color("#fff7ce"))
		_star(pos, 184 * flash)
	if spin > 0 and spin < 1:
		for i in 10:
			var ray := Vector2.from_angle(i * TAU / 10 + spin)
			_star(pos + (ray * (70 + spin * 155)).round(), roundf(22 * sin(PI * spin)))
