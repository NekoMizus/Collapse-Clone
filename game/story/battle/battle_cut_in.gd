@abstract
extends Control

const BAND_HEIGHTS := [1.0, 0.97, 0.94, 0.87, 0.74, 0.58, 0.36]
var progress := 0.0
var sound := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 10
	texture_filter = TEXTURE_FILTER_NEAREST
	sound.bus = &"SFX"
	add_child(sound)


@abstract func play() -> Tween


func _sound(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	sound.volume_db = volume_db
	sound.pitch_scale = pitch
	sound.stream = stream
	sound.play()


func _advance(value: float) -> void:
	progress = value
	queue_redraw()


func _dim_battle(reveal: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.06, 0.23, 0.46 * reveal))


func _draw_sheet_frame(sheet: Texture2D, grid: Vector2i, frame: int) -> void:
	@warning_ignore("integer_division")
	var cell := Vector2(frame % grid.x, frame / grid.x)
	var frame_size := sheet.get_size() / Vector2(grid)
	var extent := (frame_size * (size.x / frame_size.x)).round()
	var target := Rect2(((size - extent) * 0.5).round(), extent)
	draw_texture_rect_region(sheet, target, Rect2(cell * frame_size, frame_size))


func _draw_backdrop(bands: Array, travel: float, streak: Color) -> bool:
	var t := progress
	var center_y := roundf(size.y * 0.5)
	var reveal := smoothstep(0.0, 0.12, minf(t, 1.0 - t))
	var height := roundf(124 * reveal)
	if height < 1:
		return false
	_dim_battle(reveal)
	for i in bands.size():
		var h := roundf(height * BAND_HEIGHTS[i])
		draw_rect(Rect2(0, center_y - h, size.x, h * 2), bands[i])
	for i in 30:
		var x := wrapf(i * 137 - travel * (950 + i % 5 * 320), -160, size.x)
		var y := center_y + roundf(height * ((i * 47 % 171) - 85) / 100.0)
		var point := Vector2(roundf(x), y)
		draw_rect(Rect2(point, Vector2(36 + i * 31 % 112, 4)), streak)
		if i % 3 == 0:
			_star(point, roundf((9 + 4 * sin(t * 24 + i)) * reveal))
	return true


func _star(point: Vector2, radius: float) -> void:
	for scale_factor in [0.22, 0.48, 1.0]:
		var half := Vector2(roundf(radius * scale_factor), roundf(radius * 0.22 / scale_factor))
		draw_rect(Rect2(point - half, half * 2), Color.WHITE)
