extends AnimatedSprite2D

const Field := preload("res://game/story/field.gd")
const STEP_SECONDS := 0.32
const PATROL := [
	Vector2i(10, 5), Vector2i(11, 5), Vector2i(11, 4), Vector2i(10, 4),
	Vector2i(9, 4), Vector2i(8, 4), Vector2i(7, 4), Vector2i(6, 4),
	Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 5),
]
const BY_DESK := [Vector2i(7, 4), Vector2i(6, 4), Vector2i(7, 3)]
const MASTER := preload("res://assets/overworld/guildmaster.tres")
const STOICA := preload("res://assets/overworld/stoica.tres")

var cell: Vector2i
var destination: Vector2i
var direction := 1
var rest := 0.0


func spawn(field: Field, guildmaster: bool) -> void:
	sprite_frames = MASTER if guildmaster else STOICA
	for at: Vector2i in (PATROL if guildmaster else BY_DESK):
		if at != field.cell and at != field.cat_cell and field.can_enter(at):
			cell = at
			destination = at
			position = field._feet(at)
			rest = 1.5
			direction = 1
			play(&"idle_down")
			show()
			return


func occupies(at: Vector2i) -> bool:
	return visible and (at == cell or at == destination)


func face_party(at: Vector2i, field: Field) -> void:
	cell = at
	destination = at
	position = field._feet(at)
	play("idle_" + field.FACING[-field.facing])
	rest = 1.5


func advance(delta: float, field: Field) -> void:
	if not visible or sprite_frames != MASTER:
		return
	if cell == destination:
		rest -= delta
		if rest > 0.0:
			return
		var next: Vector2i = PATROL[wrapi(PATROL.find(cell) + direction, 0, PATROL.size())]
		# Kuro still occupies his previous tile while he follows a step.
		var tail := field.moving and next == field.previous_cat_cell
		if next in [field.cell, field.cat_cell] or tail or not field.can_enter(next):
			direction *= -1
			rest = 0.6
			play(&"idle_down")
			return
		destination = next
		play("walk_" + field.FACING[next - cell])
	var goal: Vector2 = field._feet(destination)
	position = position.move_toward(goal, 16.0 * delta / STEP_SECONDS)
	if position == goal:
		cell = destination
		if cell in [Vector2i(6, 5), Vector2i(10, 5), Vector2i(8, 4)]:
			play(&"idle_up" if cell.y == 4 else &"idle_down")
			rest = 1.8
