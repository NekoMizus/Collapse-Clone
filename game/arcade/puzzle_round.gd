extends ClassicRound

const Puzzles := preload("res://game/arcade/puzzle_levels.gd")

var picture: Dictionary
var clicks_left: int


func _init(level: int, rules: ClassicSettings) -> void:
	picture = Puzzles.LEVELS[level - 1]
	clicks_left = picture.clicks
	super(0, rules)


func _deal_opening() -> void:
	for row: String in picture.rows:
		for letter in row:
			var kind := Puzzles.COLORS.find(letter) + 1
			cells.append(shaped_block(kind, Shape.SQUARE, true))


func advance(_seconds: float) -> void:
	pass


func bump() -> void:
	pass


func _finish_clear() -> void:
	clicks_left -= 1
	if last_sweep:
		state = State.WON
	elif clicks_left == 0:
		state = State.LOST
	_refresh_hint()
	# The hint scan already visited every group after gravity and compaction.
	if state == State.PLAYING and _best_group.is_empty():
		state = State.LOST
