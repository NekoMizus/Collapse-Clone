class_name OverworldMonster
extends AnimatedSprite2D

const DIRECTIONS := {Vector2i.UP: "up", Vector2i.RIGHT: "right", Vector2i.DOWN: "down", Vector2i.LEFT: "left"}
const CHASE_BONUS_PER_SPEED_LEVEL := 0.25

@export var title: String
@export var battler: SpriteFrames
@export_range(1, 999) var health := 48
@export var encounter: ClassicSettings = preload("res://game/story/slime_encounter.tres")
## An AnimationPlayer scene with a cover animation ending at full opacity and a reveal animation.
@export var transition: PackedScene = preload("res://game/story/slime_transition.tscn")

@export_group("Overworld movement")
## Maximum walkable distance at which the monster can sense the player.
@export_range(1, 20) var detection_tiles := 5
@export_range(1, 20) var roam_radius := 3
## Seconds to chase one tile at Speed level 1.
@export_range(0.1, 2.0, 0.01) var chase_step_seconds := 0.30

var home: Vector2i
var cell: Vector2i
var destination: Vector2i
var _rest := 0.0
var _speed := 0.0


func spawn(at: Vector2i, paths: AStarGrid2D) -> void:
	home = at
	cell = at
	destination = at
	position = paths.get_point_position(at)
	paths.set_point_solid(at)
	_rest = randf_range(0.5, 0.9)


func advance(delta: float, target: Vector2i, paths: AStarGrid2D) -> void:
	if destination == cell:
		_rest -= delta
		if _rest > 0.0:
			return
		paths.set_point_solid(cell, false)
		_choose_step(target, paths)
		paths.set_point_solid(cell)
		if destination == cell:
			return
		# Keep both ends occupied until arrival so monsters cannot cross through one another.
		paths.set_point_solid(destination)
		var direction: String = DIRECTIONS[destination - cell]
		var animation_name := "walk_" + direction
		play(animation_name if sprite_frames.has_animation(animation_name) else "idle_" + direction)

	var feet := paths.get_point_position(destination)
	position = position.move_toward(feet, _speed * delta)
	if position == feet:
		paths.set_point_solid(cell, false)
		cell = destination
		play("idle_" + String(animation).get_slice("_", 1))


func _choose_step(target: Vector2i, paths: AStarGrid2D) -> void:
	if cell == target:
		_rest = 0.1
		return
	var offset := (target - cell).abs()
	if offset.x + offset.y <= detection_tiles and not paths.is_point_solid(target):
		var chase := paths.get_id_path(cell, target)
		if chase.size() >= 2 and chase.size() - 1 <= detection_tiles:
			destination = chase[1]
			var level := encounter.enemy_level(&"speed") if encounter else 1
			var multiplier := 1.0 + (level - 1) * CHASE_BONUS_PER_SPEED_LEVEL
			_speed = paths.cell_size.x / chase_step_seconds * multiplier
			_rest = 0.0
			return

	_rest = randf_range(0.45, 0.95)
	_speed = paths.cell_size.x / (chase_step_seconds * 1.5)
	if cell.distance_squared_to(home) > roam_radius * roam_radius and not paths.is_point_solid(home):
		var back := paths.get_id_path(cell, home)
		if back.size() >= 2:
			destination = back[1]
			return
	var choices: Array[Vector2i] = []
	for direction: Vector2i in DIRECTIONS:
		var next := cell + direction
		if paths.is_in_boundsv(next) and not paths.is_point_solid(next) and next.distance_squared_to(home) <= roam_radius * roam_radius:
			choices.append(next)
	if not choices.is_empty():
		destination = choices.pick_random()


func break_off_chase(paths: AStarGrid2D) -> void:
	if destination != cell:
		paths.set_point_solid(destination, false)
		destination = cell
	position = paths.get_point_position(cell)
	play("idle_" + String(animation).get_slice("_", 1))
	_rest = 1.0
