extends Control

var target := ClassicSettings.DEFAULT_ROWS
var completed := 0:
	set(value):
		completed = value
		queue_redraw()


func _draw() -> void:
	# Keep pips legible when an encounter spans hundreds of rows.
	var count := mini(target, maxi(1, floori(size.x / 8.0)))
	var step := floori(size.x / count)
	var width := step - 2
	for index in count:
		var x := index * step
		var filled := (index + 1) * target <= completed * count
		var base := Color("#c47d92") if filled else Color("#adc9b9")
		draw_rect(Rect2(x + 1, 0, width - 2, 8), base)
		draw_rect(Rect2(x, 1, width, 6), base)
		if filled:
			draw_rect(Rect2(x + 2, 1, width - 4, 1), Color("#ffdae0"))
		else:
			draw_rect(Rect2(x + 2, 2, width - 4, 4), Color("#deefe5"))
