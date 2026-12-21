extends "res://game/story/battle/battle_cut_in.gd"

const POSES := preload("res://assets/overworld/alderfall/ember_rescue.png")
const YUI := preload("res://assets/overworld/party/yui.tres")
const CAST := preload("res://assets/audio/battle/stoica_cast.wav")
const CHIME := preload("res://assets/audio/menu/menu_sparkle.wav")
const ICE := [Color("#492e68"), Color("#ffe4af"), Color("#6651ac"),
		Color("#8174cc"), Color("#9dacf2"), Color("#a0d5fc"), Color("#c2f3ff")]
const DUSK := [Color("#492e68"), Color("#efe1f4"), Color("#685693"),
		Color("#8570a9"), Color("#a291c6"), Color("#b7aad8"), Color("#d3cbe8")]
const ROSE := [Color("#542e61"), Color("#ffeda7"), Color("#b83f77"),
		Color("#e56896"), Color("#fa90ab"), Color("#ffb7bf"), Color("#ffe2cb")]
const PIXEL := 12
const WAND_TIP := Vector2(8.5, -17) * PIXEL
const DURATION := 2.85
const DRAIN := 0.26
const KISS := 0.61
const PART := 0.78
const RESTORED := 0.88

# The rescue sheet uses 24 × 20 cells, anchored at the feet.
enum Pose { YUI_EYES_CLOSED = 1, READY = 6, RAISE, CASTING, RELEASE,
		LOWER = 15, TIRED, SPENT, STEP, STUMBLE }

var bands := ICE.duplicate()


func play() -> Tween:
	var motion := create_tween()
	motion.tween_callback(_sound.bind(CAST, -14.0, 1.3))
	motion.tween_method(_advance, 0.0, KISS, DURATION * KISS)
	motion.tween_callback(_sound.bind(CHIME, -9.0))
	motion.tween_method(_advance, KISS, 1.0, DURATION * (1.0 - KISS))
	return motion


func _draw() -> void:
	var t := progress
	# The streaks slow and lose their color as the spell leaves the wand.
	var drain := smoothstep(DRAIN, 0.38, t)
	var warmth := smoothstep(KISS - 0.02, KISS + 0.05, t)
	for i in bands.size():
		bands[i] = ICE[i].lerp(DUSK[i], drain).lerp(ROSE[i], warmth)
	var travel := t - 0.8 * clampf(t - DRAIN, 0.0, KISS - DRAIN)
	if not _draw_backdrop(bands, travel, Color("#fffaff88")):
		return

	var center := (size * 0.5).round()
	var feet := center + Vector2(0, 96)
	var approach := smoothstep(0.48, KISS, t)
	var part := smoothstep(PART, 0.87, t)
	var lean := approach - part
	var exit := smoothstep(0.89, 0.98, t) * (center.x + 112)
	var entry := (1.0 - smoothstep(0.04, 0.15, t)) * (center.x + 112)
	var stoica := feet + Vector2(-132 - entry + 54 * approach - 78 * part - exit,
			-12 * lean - 30 * sin(PI * part)).round()
	var glide := smoothstep(0.36, 0.56, t)
	var yui := feet + Vector2(108 + (center.x + 112) * (1.0 - glide)
			- 30 * approach + 78 * part + exit, 12 * lean).round()

	if t >= KISS - 0.03 and t < PART + 0.03:
		_pose(Pose.YUI_EYES_CLOSED, yui, true)
	elif t >= 0.36:
		var step := int(t * 26) % 4 if glide < 1.0 or part > 0.0 else 0
		var sprite := YUI.get_frame_texture(&"walk_left", step)
		draw_texture_rect(sprite, Rect2(yui - Vector2(8, 16) * PIXEL, Vector2(16, 16) * PIXEL), false)
	_pose(_stoica_pose(t), stoica)
	if t >= 0.14 and t < 0.32:
		_cast(stoica, t)
	if t >= KISS and t <= PART:
		# One rose pixel where the two profile outlines meet.
		draw_rect(Rect2(center + Vector2(-6, 24), Vector2.ONE * PIXEL), Color("#e64b70"))
	if t >= KISS and t < RESTORED:
		_recharge(center, t)
	if t >= RESTORED:
		_star(stoica + WAND_TIP, roundf(48 * smoothstep(RESTORED, 0.92, t)))


func _stoica_pose(t: float) -> Pose:
	if t < 0.10: return Pose.READY
	if t < 0.14: return Pose.RAISE
	if t < 0.21: return Pose.CASTING
	if t < DRAIN: return Pose.RELEASE
	if t < 0.31: return Pose.LOWER
	if t < 0.36: return Pose.TIRED
	if t < 0.46: return Pose.SPENT
	if t < 0.50: return Pose.TIRED
	if t < 0.54: return Pose.STEP
	if t < KISS - 0.03: return Pose.STUMBLE
	if t < PART + 0.03: return Pose.STEP
	if t < 0.85: return Pose.READY
	if t < RESTORED: return Pose.RAISE
	return Pose.CASTING


func _pose(frame: Pose, feet: Vector2, flip := false) -> void:
	@warning_ignore("integer_division")
	var source := Rect2(frame % 5 * 24, frame / 5 * 20, 24, 20)
	var extent := Vector2(-24 if flip else 24, 20) * PIXEL
	draw_texture_rect_region(POSES, Rect2(feet - Vector2(12, 20) * PIXEL, extent), source)


func _cast(feet: Vector2, t: float) -> void:
	var charge := smoothstep(0.14, 0.21, t)
	var launch := smoothstep(0.21, 0.32, t)
	var tip := feet + WAND_TIP
	if launch > 0.0:
		tip = feet + Vector2(11, -9) * PIXEL
		var tail := roundf(smoothstep(DRAIN, 0.32, t) * size.x)
		tip.x += tail
		var length := roundf(launch * size.x) - tail
		var width := roundf(20 * sin(launch * PI))
		draw_rect(Rect2(tip.x, tip.y - 2 * width, length, 4 * width), Color("#72eaff"))
		draw_rect(Rect2(tip.x, tip.y - width, length, 2 * width), Color("#fffacb"))
		for i in 6:
			var offset := Vector2(length * i / 6, (3 if i % 2 else -3) * width)
			_star(tip + offset.round(), width * 0.75)
		tip.x += length
	_star(tip, roundf(48 * charge))


func _recharge(center: Vector2, t: float) -> void:
	var rise := smoothstep(KISS, RESTORED, t)
	var heart := center + Vector2(0, -40 - roundf(50 * smoothstep(KISS, KISS + 0.08, t)))
	var pulse := sin(PI * sqrt(rise))
	var scale_px := roundf(8 * pulse)
	if scale_px > 0:
		draw_texture_rect_region(POSES, Rect2(heart - Vector2(4.5, 4) * scale_px,
				Vector2(9, 8) * scale_px), Rect2(104, 46, 9, 8))
	for i in 10:
		var ray := Vector2.from_angle(i * TAU / 10 + 0.3 * rise)
		var offset := (ray * Vector2(170 + 175 * rise, 95 + 18 * rise)).round()
		_star(center + offset, roundf(20 * pulse))
