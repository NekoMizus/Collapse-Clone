extends Node2D

const WAND := Vector2(44, 17)
const TARGET := Vector2(82, 38)
const BLUE := Color("5048f8")
const ICE := Color("77eaff")
const LIGHT := Color("ffffe8")
const GOLD := Color("ffcc55")
enum Phase { IDLE, CHARGE, LAUNCH, BLAST }

var phase := Phase.IDLE
var progress := 0.0


func charge(t: float) -> void:
	phase = Phase.CHARGE
	progress = t
	queue_redraw()


func launch(t: float) -> void:
	phase = Phase.LAUNCH
	progress = t
	queue_redraw()


func explode(t: float) -> void:
	phase = Phase.BLAST
	progress = t
	# Kick the whole stage, then let the sparks settle.
	get_parent().position = Vector2(sin(t * 95), cos(t * 70)).round() * maxf(0, 2 - t * 7)
	queue_redraw()


func _star(at: Vector2, radius: float, color: Color) -> void:
	var center := at.round()
	draw_line(center - Vector2.RIGHT * radius, center + Vector2.RIGHT * radius, color)
	draw_line(center - Vector2.DOWN * radius, center + Vector2.DOWN * radius, color)


func _draw() -> void:
	var t := progress
	match phase:
		Phase.CHARGE:
			var center := Vector2(47, 27).lerp(WAND, smoothstep(0.20, 0.55, t)).round()
			for i in 6:
				var ray := Vector2.RIGHT.rotated(i * TAU / 6 + t * 2)
				_star(center + ray * (15 - t * 11), 1.0, ICE)
			draw_circle(center, 1 + t * 4, BLUE)
			draw_circle(center, t * 4, ICE)
			_star(center, 1 + t * 7, LIGHT)
			if t > 0.5:
				draw_arc(center, 8, 0, TAU, 16, LIGHT)
		Phase.LAUNCH:
			var start := Vector2(47, 26)
			for i in range(6, -1, -1):
				var distance := maxf(0.0, t * t - 0.07 * i)
				var point := start.lerp(TARGET, distance)
				point.y -= sin(distance * PI) * 7
				draw_circle(point, 5.0 - i * 0.6, BLUE)
				draw_circle(point, 4.0 - i * 0.6, ICE)
				if i == 0:
					_star(point, 6, LIGHT)
		Phase.BLAST:
			_burst(t)


func _burst(t: float) -> void:
	if t >= 1.0:
		return
	var radius := 3.0 + 22.0 * (1.0 - pow(1.0 - t, 5))
	if t < 0.45:
		draw_arc(TARGET, radius * 1.25, 0, TAU, 32, LIGHT)
		var width := 14.0 * (1.0 - t / 0.45)
		draw_line(Vector2(TARGET.x, 0), TARGET, ICE, width)
		draw_line(Vector2(TARGET.x, 0), TARGET, LIGHT, width * 0.6)
	for i in 12:
		var ray := Vector2.RIGHT.rotated(i * TAU / 12)
		var edge := TARGET + ray * radius
		var puff := maxf(0, 10 - 15 * t)
		if puff > 0:
			var at := TARGET + ray * radius * 0.55 - Vector2.UP * sin(i * 4.0) * 2.0
			draw_circle(at, puff, BLUE)
			draw_circle(at + Vector2.UP, puff * 0.8, ICE)
		var spark := edge + ray * (i % 3) * 4 + Vector2.DOWN * t * t * 12
		_star(spark, 3 * (1 - t), GOLD if i % 2 else LIGHT)
	if t < 0.5:
		draw_circle(TARGET, 13 - t * 26, LIGHT)
		_star(TARGET, radius, LIGHT)
