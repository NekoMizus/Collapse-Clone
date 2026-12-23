class_name OverworldMonster
extends AnimatedSprite2D

enum Movement { ROAM, STAND_STILL, TURN_IN_PLACE, PATROL }

const MAX_DETECTION_TILES := 6
const DIRECTIONS := {Vector2i.UP: "up", Vector2i.RIGHT: "right", Vector2i.DOWN: "down", Vector2i.LEFT: "left"}

const Catalog := preload("res://game/story/battle/enemy_catalog.gd")

var title: String
var battler: SpriteFrames
var health := 48
var encounter: ClassicSettings = preload("res://game/story/battle/encounters/slime_encounter.tres")

## Exact opponent name in the enemy catalog. Story and practice share these defaults.
@export var species: String:
	set(value):
		species = value
		if value.is_empty():
			return
		var foe: Dictionary = Catalog.FOES[value]
		title = value
		battler = foe.frames
		if value != Catalog.FEMME:
			health = foe.hp
			encounter = foe.rules
@export var assignment_target := true
## An AnimationPlayer scene with a cover animation ending at full opacity and a reveal animation.
@export var transition: PackedScene = preload("res://game/story/battle/slime_transition.tscn")

@export_group("Overworld movement")
## Pursuit overrides idle movement while the party is in sight.
@export var pursues := true
@export var movement := Movement.ROAM
## Patrol visits these tile offsets from spawn in order, then repeats.
@export var patrol_offsets: Array[Vector2i] = []
@export_range(1, 20) var roam_radius := 3
## Seconds to chase one tile at Speed level 1.
@export_range(0.1, 2.0, 0.01) var chase_step_seconds := 0.30

@export_group("Vision (% of Attack range)")
@export_range(0, 100) var vision_front := 100
@export_range(0, 100) var vision_right := 100
@export_range(0, 100) var vision_back := 50
@export_range(0, 100) var vision_left := 100

var facing := Vector2i.DOWN
var patrol_index := 0
var home: Vector2i
var cell: Vector2i
var destination: Vector2i
var _rest := 0.0
var _speed := 0.0


func spawn(at: Vector2i, paths: AStarGrid2D) -> void:
	home = at
	patrol_index = 0
	var direction = DIRECTIONS.find_key(String(animation).get_slice("_", 1))
	if direction != null:
		facing = direction
	cell = at
	destination = at
	position = paths.get_point_position(at)
	paths.set_point_solid(at)
	_rest = randf_range(0.5, 0.9)


func advance(delta: float, target: Vector2i, paths: AStarGrid2D, can_see_party: bool) -> void:
	if destination == cell:
		_rest -= delta
		if _rest > 0.0:
			return
		paths.set_point_solid(cell, false)
		_choose_step(target, paths, can_see_party)
		paths.set_point_solid(cell)
		if destination == cell:
			return
		# Keep both ends occupied until arrival so monsters cannot cross through one another.
		paths.set_point_solid(destination)
		facing = destination - cell
		var direction: String = DIRECTIONS[facing]
		var animation_name := "walk_" + direction
		play(animation_name if sprite_frames.has_animation(animation_name) else "idle_" + direction)

	var feet := paths.get_point_position(destination)
	position = position.move_toward(feet, _speed * delta)
	if position == feet:
		paths.set_point_solid(cell, false)
		cell = destination
		play("idle_" + DIRECTIONS[facing])


func detection_range() -> int:
	var attack := encounter.enemy_level(StorySkills.ATTACK) if encounter else 1
	return mini(2 + floori(attack / 10.0), MAX_DETECTION_TILES)


func sight_toward(offset: Vector2i) -> int:
	var forward := offset.x * facing.x + offset.y * facing.y
	var right := offset.y * facing.x - offset.x * facing.y
	# Diagonal ties belong to the front or rear sector.
	var percent := vision_front if forward >= 0 else vision_back
	if absi(right) > absi(forward):
		percent = vision_right if right > 0 else vision_left
	return floori(detection_range() * percent / 100.0)


func _choose_step(target: Vector2i, paths: AStarGrid2D, can_see_party: bool) -> void:
	if cell == target:
		_rest = 0.1
		return
	var offset := (target - cell).abs()
	var detection_tiles := sight_toward(target - cell) if pursues and can_see_party else 0
	if offset.x + offset.y <= detection_tiles and not paths.is_point_solid(target):
		var chase := paths.get_id_path(cell, target)
		if chase.size() >= 2 and chase.size() - 1 <= detection_tiles:
			destination = chase[1]
			var level := encounter.enemy_level(&"speed") if encounter else 1
			_speed = paths.cell_size.x / chase_step_seconds * StorySkills.overworld_speed_multiplier(level)
			_rest = 0.0
			return

	_rest = randf_range(0.45, 0.95)
	_speed = paths.cell_size.x / (chase_step_seconds * 1.5)
	match movement:
		Movement.ROAM:
			_roam(paths)
		Movement.TURN_IN_PLACE:
			facing = Vector2i(-facing.y, facing.x)
			play("idle_" + DIRECTIONS[facing])
		Movement.PATROL:
			_patrol(paths)
		Movement.STAND_STILL:
			pass


func _patrol(paths: AStarGrid2D) -> void:
	if patrol_offsets.is_empty():
		return
	patrol_index %= patrol_offsets.size()
	var goal := home + patrol_offsets[patrol_index]
	if goal == cell:
		patrol_index = (patrol_index + 1) % patrol_offsets.size()
		goal = home + patrol_offsets[patrol_index]
	# Wait if another monster occupies the waypoint.
	if not paths.is_in_boundsv(goal) or paths.is_point_solid(goal) or goal == cell:
		return
	var route := paths.get_id_path(cell, goal)
	if route.size() >= 2:
		destination = route[1]


func _roam(paths: AStarGrid2D) -> void:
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
	play("idle_" + DIRECTIONS[facing])
	_rest = 1.0
