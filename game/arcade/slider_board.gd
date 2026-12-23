extends "res://game/board/board.gd"

const HALF_STEP := 0.14
const FALL_TIME := 0.12

var shifting := false


func start_shift() -> void:
	shifting = true
	rising = false
	slide_time = _duration(round_data.slider.first_falls) + _duration(round_data.slider.second_falls)
	refresh_hover()
	queue_redraw()


func start_slide(is_bump: bool) -> void:
	shifting = false
	super(is_bump)


func _duration(falls: Dictionary[int, int]) -> float:
	return HALF_STEP if falls.is_empty() else HALF_STEP + FALL_TIME


func _draw() -> void:
	if not shifting or slide_time <= 0:
		super()
		return
	var slider := round_data.slider
	var second_duration := _duration(slider.second_falls)
	var first := slide_time > second_duration
	var blocks := slider.halfway if first else round_data.cells
	var falls := slider.first_falls if first else slider.second_falls
	var remaining := slide_time - second_duration if first else slide_time
	var elapsed := _duration(falls) - remaining
	var half_tile := TILE * 0.5
	var shift_left := half_tile * maxf(0, 1.0 - elapsed / HALF_STEP)
	var fall_left := 1.0 - (maxf(0, elapsed - HALF_STEP) / FALL_TIME) ** 2
	for index in blocks.size():
		if not blocks[index]:
			continue
		var pos := _position_for(index)
		var distance: int = falls.get(index, 0)
		var direction := ClassicRound.SlidingRows.direction_for(int(pos.y / TILE) - distance)
		pos.x -= roundf(direction * shift_left) + (half_tile if first else 0.0)
		pos.y -= roundf(distance * TILE * fall_left)
		var rect := Rect2(pos, Vector2.ONE * TILE)
		var sprite := block_texture(blocks[index])
		draw_texture_rect(sprite, rect, false)
		# BoardClip cuts the two copies at opposite edges of the playfield.
		if pos.x < 0 or rect.end.x > size.x:
			rect.position.x += size.x if pos.x < 0 else -size.x
			draw_texture_rect(sprite, rect, false)
