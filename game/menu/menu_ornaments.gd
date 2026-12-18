extends Control

const BOW := preload("res://assets/ui/bow.png")
const STAR := preload("res://assets/ui/parade_star.png")
const FACES: Array[Texture2D] = [
	preload("res://assets/blocks/patricia.png"), preload("res://assets/blocks/riku.png"),
	preload("res://assets/blocks/stoica.png"), preload("res://assets/blocks/yui.png"),
]
const STITCH := Color("#d7afb2")
var home := true:
	set(value):
		home = value
		queue_redraw()


func _draw() -> void:
	# The ribbon sits on the printed seam in the original stationery.
	draw_dashed_line(Vector2(282, 81), Vector2(398, 81), STITCH, 2, 4)
	draw_dashed_line(Vector2(498, 81), Vector2(614, 81), STITCH, 2, 4)
	draw_texture_rect(BOW, Rect2(414, 59, 68, 42), false)
	for side in [-1, 1]:
		var x: int = 448 + side * 187
		_sparkle(Vector2(x, 81), 4, STITCH)
		if home:
			draw_texture_rect(STAR, Rect2(437 + side * 172, 215, 28, 28), false)
			_sparkle(Vector2(448 + side * 198, 249), 4, Color("#d4acb1"))
			_sparkle(Vector2(448 + side * 147, 263), 3, Color("#c4cbb8"))
	if home:
		for i in FACES.size():
			var outside := i == 0 or i == 3
			var at := Vector2(355 + 62 * i, 245 if outside else 234)
			var tilt := [-0.13, -0.055, 0.055, 0.13]
			draw_set_transform(at, tilt[i])
			draw_texture_rect(FACES[i], Rect2(-28, -28, 56, 56), false)
		draw_set_transform(Vector2.ZERO)


func _sparkle(at: Vector2, radius: int, tint: Color) -> void:
	draw_rect(Rect2(at - Vector2(1, radius), Vector2(2, radius * 2)), tint)
	draw_rect(Rect2(at - Vector2(radius, 1), Vector2(radius * 2, 2)), tint)
