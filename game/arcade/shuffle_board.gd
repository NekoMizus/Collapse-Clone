extends "res://game/board/board.gd"

const TURN_TIME := 0.24
const RIPPLE_TIME := 0.12


func _rise_duration() -> float:
	return SLIDE_TIME + TURN_TIME + RIPPLE_TIME


func _draw_tile(index: int, block: int, pos: Vector2) -> void:
	if not rising or slide_time <= 0:
		super(index, block, pos)
		return
	# Show the arriving row in tray order, then turn the tiles over in place
	# from left to right so the stack's outline stays visible throughout.
	var delay := RIPPLE_TIME * pos.x / (size.x - TILE)
	var progress := clampf((TURN_TIME + RIPPLE_TIME - slide_time - delay) / TURN_TIME, 0.0, 1.0)
	if progress < 0.5:
		block = round_data.shuffle.before[index]
	var inset := roundf((TILE / 2.0 - 1) * (1.0 - absf(cos(PI * progress))))
	var tile := Rect2(pos + Vector2(inset, 0), Vector2(TILE - inset * 2, TILE))
	draw_texture_rect(block_texture(block), tile, false)
