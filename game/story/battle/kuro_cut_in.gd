extends Control

const CAT := preload("res://assets/overworld/party/cat.tres")
const RIKU := preload("res://assets/overworld/party/riku.tres")
const MEOW := preload("res://assets/audio/dialogue/kuro_meow.ogg")
const MAGIC := preload("res://assets/audio/menu/menu_magic_beam.wav")
const TURN := [&"idle_down", &"idle_left", &"idle_up", &"idle_right"]
const BANDS := [Color("#522e61"), Color("#ffdf9d"), Color("#bc4274"),
		Color("#e66074"), Color("#fb836a"), Color("#ffac60"), Color("#ffcb73")]
var returning := false
var progress := 0.0
var sound := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 10
	texture_filter = TEXTURE_FILTER_NEAREST
	sound.bus = &"SFX"
	add_child(sound)


func play(reverse: bool) -> Tween:
	returning = reverse
	var motion := create_tween()
	if not reverse:
		motion.tween_interval(0.35)
	motion.tween_callback(_sound.bind(MAGIC if reverse else MEOW))
	motion.tween_method(_advance, 0.0, 0.5, 0.45 if reverse else 0.95)
	motion.tween_callback(_sound.bind(MEOW if reverse else MAGIC))
	motion.tween_method(_advance, 0.5, 1.0, 0.65 if reverse else 1.05)
	motion.tween_callback(queue_free)
	return motion


func _sound(stream: AudioStream) -> void:
	sound.stream = stream
	sound.play()


func _advance(value: float) -> void:
	progress = value
	queue_redraw()


func _draw() -> void:
	var t := progress
	var center := (size * 0.5).round()
	var reveal := smoothstep(0.0, 0.12, minf(t, 1.0 - t))
	var height := roundf(124 * reveal)
	if height < 1:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.06, 0.23, 0.46 * reveal))
	for i in BANDS.size():
		var h := roundf(height * [1.0, 0.97, 0.94, 0.87, 0.74, 0.58, 0.36][i])
		draw_rect(Rect2(0, center.y - h, size.x, h * 2), BANDS[i])
	# Streaks travel in the opposite direction on the way back.
	var direction := -1 if returning else 1
	for i in 30:
		var x := wrapf(i * 137 - direction * t * (950 + i % 5 * 320), -160, size.x)
		var y := center.y + roundf(height * ((i * 47 % 171) - 85) / 100.0)
		var point := Vector2(roundf(x), y)
		draw_rect(Rect2(point, Vector2(36 + i * 31 % 112, 4)), Color("#fff0ac88"))
		if i % 3 == 0:
			_star(point, roundf((9 + 4 * sin(t * 24 + i)) * reveal))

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


func _star(point: Vector2, radius: float) -> void:
	for scale_factor in [0.22, 0.48, 1.0]:
		var half := Vector2(roundf(radius * scale_factor), roundf(radius * 0.22 / scale_factor))
		draw_rect(Rect2(point - half, half * 2), Color.WHITE)
