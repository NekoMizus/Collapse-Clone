extends Node2D

const STEP_TIME := 0.17 # Seconds per tile at Speed level 1.
const FACING := OverworldMonster.DIRECTIONS

var player: AnimatedSprite2D
var cat: AnimatedSprite2D
var ground: TileMapLayer
var party: StoryParty
var cell: Vector2i
var cat_cell: Vector2i
var previous_cat_cell := cat_cell
var facing := Vector2i.DOWN
var cat_facing := Vector2i.UP
var moving := false
var exploring := false
var held: Array[Vector2i] = []
var blocked: Dictionary[Vector2i, bool] = {}
var _step_elapsed := 0.0
var _step_duration := STEP_TIME


func _feet(at: Vector2i) -> Vector2:
	return ground.map_to_local(at) + Vector2(0, 8)


func place_party(yui_at: Vector2i, cat_at: Vector2i) -> void:
	moving = false
	cell = yui_at
	cat_cell = cat_at
	previous_cat_cell = yui_at
	player.position = _feet(cell)
	cat.position = _feet(cat_cell)
	_pose(false)


func _pose(walking: bool) -> void:
	var action := "walk_" if walking else "idle_"
	player.play(action + FACING[facing])
	cat.play(action + FACING[cat_facing])


func can_enter(at: Vector2i) -> bool:
	return ground.get_cell_source_id(at) >= 0 and not blocked.has(at)


func press(direction: Vector2i) -> void:
	if not exploring or not FACING.has(direction):
		return
	held.erase(direction)
	held.append(direction)
	if not moving:
		walk(direction)


func walk(direction: Vector2i) -> bool:
	if moving or not FACING.has(direction):
		return false
	facing = direction
	var next := cell + direction
	if not can_enter(next):
		_pose(false)
		if exploring:
			_on_blocked(next)
		return false
	previous_cat_cell = cat_cell
	cat_facing = cell - cat_cell
	cat_cell = cell
	cell = next
	if exploring and party:
		party.record_walk_step()
	moving = true
	_step_elapsed = 0.0
	var speed_level := party.lowest_speed() if party else 1
	_step_duration = STEP_TIME / StorySkills.overworld_speed_multiplier(speed_level)
	_pose(true)
	return true


func _physics_process(delta: float) -> void:
	if not exploring and not moving:
		return
	var player_before := player.position
	if moving:
		_step_elapsed = minf(_step_elapsed + delta, _step_duration)
		var progress := _step_elapsed / _step_duration
		player.position = _feet(cat_cell).lerp(_feet(cell), progress)
		cat.position = _feet(previous_cat_cell).lerp(_feet(cat_cell), progress)
	if exploring:
		_advance_world(delta, player_before)
	if moving and _step_elapsed >= _step_duration:
		moving = false
		if exploring and not held.is_empty():
			walk(held.back())
		else:
			_pose(false)


func _advance_world(_delta: float, _player_before: Vector2) -> void:
	pass


func interact() -> void:
	if exploring and not moving:
		_inspect(cell + facing)


func _inspect(_at: Vector2i) -> void:
	pass


func _on_blocked(_at: Vector2i) -> void:
	pass
