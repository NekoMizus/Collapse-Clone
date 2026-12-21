extends Node2D

const STEP_TIME := 0.17 # Seconds per tile at Speed level 1.
const FACING := OverworldMonster.DIRECTIONS

# Kuro is Riku’s overworld form and always walks immediately behind Yui.
const COMPANIONS := {
	StoryParty.Character.STOICA: preload("res://assets/overworld/party/stoica.tres"),
	StoryParty.Character.PATRICIA: preload("res://assets/overworld/party/patricia.tres"),
}


class Follower extends AnimatedSprite2D:
	var cell: Vector2i
	var previous: Vector2i
	var facing: Vector2i


var followers: Array[Follower] = []
var player: AnimatedSprite2D
var cat: AnimatedSprite2D
var ground: TileMapLayer
var party: StoryParty:
	set(value):
		if party:
			party.roster_changed.disconnect(_sync_followers)
		party = value
		if party:
			party.roster_changed.connect(_sync_followers)
		if ground:
			_sync_followers()
var cell: Vector2i
var cat_cell: Vector2i
var previous_cat_cell := cat_cell
var _previous_cell: Vector2i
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


func follower_cells() -> Array[Vector2i]:
	var trail: Array[Vector2i] = []
	for actor in followers:
		trail.append(actor.cell)
	return trail


func party_occupies(at: Vector2i) -> bool:
	if at == cell or at == cat_cell or (moving and (at == previous_cat_cell or at == _previous_cell)):
		return true
	for actor in followers:
		if at == actor.cell or (moving and at == actor.previous):
			return true
	return false


func _sync_followers(trail: Array = []) -> void:
	if not ground or not party:
		return
	var lead := cat_cell
	var direction := cell - cat_cell
	var count := 0
	for character: int in COMPANIONS:
		if not party.is_active(character):
			continue
		if count == followers.size():
			var sprite := Follower.new()
			sprite.offset = cat.offset
			cat.add_sibling(sprite)
			cat.get_parent().move_child(sprite, cat.get_index())
			followers.append(sprite)
		var actor := followers[count]
		actor.name = StoryParty.NAMES[character]
		actor.sprite_frames = COMPANIONS[character]
		# Continue the line where possible, bending around walls at doors and stairs.
		var preferred := lead - direction
		if count < trail.size() and trail[count] is Vector2i and FACING.has(lead - trail[count]):
			preferred = trail[count]
		var at := _follower_tile(lead, preferred, count)
		actor.cell = at
		actor.previous = at
		actor.position = _feet(at)
		if at != lead:
			direction = lead - at
		actor.facing = direction
		actor.play("idle_" + FACING[direction])
		lead = at
		count += 1
	while followers.size() > count:
		followers.pop_back().free()


func _follower_tile(lead: Vector2i, preferred: Vector2i, count: int) -> Vector2i:
	var occupied: Array[Vector2i] = [cell, cat_cell]
	for i in count:
		occupied.append(followers[i].cell)
	if not occupied.has(preferred) and can_enter(preferred):
		return preferred
	for direction: Vector2i in FACING:
		var candidate := lead + direction
		if not occupied.has(candidate) and can_enter(candidate):
			return candidate
	# Unfold from the preceding actor when leaving a dead end.
	return lead


func place_party(yui_at: Vector2i, cat_at: Vector2i, trail: Array = []) -> void:
	moving = false
	cell = yui_at
	cat_cell = cat_at
	previous_cat_cell = yui_at
	player.position = _feet(cell)
	cat.position = _feet(cat_cell)
	_sync_followers(trail)
	_pose(false)


func _pose(walking: bool) -> void:
	var action := "walk_" if walking else "idle_"
	player.play(action + FACING[facing])
	cat.play(action + FACING[cat_facing])
	for actor in followers:
		actor.play(action + FACING[actor.facing])


# Only the bottom row of a tree blocks walking. Its canopy can overlap a path.
func _block_tiles(layer: TileMapLayer, full_width := false) -> void:
	for at in layer.get_used_cells():
		blocked[at] = true
		if full_width:
			var source := layer.tile_set.get_source(layer.get_cell_source_id(at)) as TileSetAtlasSource
			var width := source.get_tile_size_in_atlas(layer.get_cell_atlas_coords(at)).x
			for x in range(1, width):
				blocked[at + Vector2i(x, 0)] = true


func can_enter(at: Vector2i) -> bool:
	return ground.get_cell_source_id(at) >= 0 and not blocked.has(at)


func press(direction: Vector2i) -> void:
	if not exploring or not FACING.has(direction):
		return
	held.erase(direction)
	held.append(direction)
	if not moving:
		walk(direction)


# When Yui turns straight back into the line, step aside together if there's room.
func _sidestep(direction: Vector2i) -> Vector2i:
	var side := Vector2i(-direction.y, direction.x)
	for offset: Vector2i in [side, -side]:
		if not can_enter(cat_cell + offset):
			continue
		var clear := true
		for actor in followers:
			if actor.cell + offset == cat_cell or not can_enter(actor.cell + offset):
				clear = false
				break
		if clear:
			return offset
	return Vector2i.ZERO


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
	var offset := Vector2i.ZERO
	if next == cat_cell and not followers.is_empty():
		offset = _sidestep(direction)
	var target := cat_cell
	for actor in followers:
		actor.previous = actor.cell
		if offset != Vector2i.ZERO:
			target = actor.cell + offset
		if target != actor.cell:
			actor.facing = target - actor.cell
		actor.cell = target
		target = actor.previous
	_previous_cell = cell
	previous_cat_cell = cat_cell
	cat_cell = cell if offset == Vector2i.ZERO else cat_cell + offset
	cat_facing = cat_cell - previous_cat_cell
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
		_step_elapsed += delta
		_position_party()
	if exploring:
		_advance_world(delta, player_before)
	if moving and _step_elapsed >= _step_duration:
		moving = false
		if exploring and not held.is_empty():
			# Keep fractional physics ticks so small Speed gains affect sustained walking.
			var remainder := _step_elapsed - _step_duration
			if walk(held.back()) and remainder > 0.0:
				_step_elapsed = remainder
				_position_party()
		else:
			_pose(false)
	elif exploring and not moving and not held.is_empty():
		# Resume after arrival or an NPC step without retriggering blocked exits.
		var direction: Vector2i = held.back()
		if can_enter(cell + direction):
			walk(direction)


func _position_party() -> void:
	var progress := minf(_step_elapsed / _step_duration, 1.0)
	player.position = _feet(_previous_cell).lerp(_feet(cell), progress)
	cat.position = _feet(previous_cat_cell).lerp(_feet(cat_cell), progress)
	for actor in followers:
		actor.position = _feet(actor.previous).lerp(_feet(actor.cell), progress)


func _advance_world(_delta: float, _player_before: Vector2) -> void:
	pass


func interact() -> void:
	if exploring and not moving:
		_inspect(cell + facing)


func _inspect(_at: Vector2i) -> void:
	pass


func _on_blocked(_at: Vector2i) -> void:
	pass
