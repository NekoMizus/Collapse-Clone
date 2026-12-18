extends Node2D

signal reached_enemy(enemy: OverworldMonster, opening: StoryBattleRound.Opening)
signal reached_rockfall
signal found_gelatin

const STEP_TIME := 0.17 # Seconds per tile at Speed level 1.
const FACING := OverworldMonster.DIRECTIONS
const SIGHT_MARGIN_TILES := 3
const CONTACT_RADIUS := 7.0
const FIRST_BOULDER := Rect2i(18, 34, 2, 1)

@onready var map: Node2D = $Alderfall
@onready var ground: TileMapLayer = $Alderfall/Grass
@onready var player: AnimatedSprite2D = $Alderfall/Yui
@onready var camera: Camera2D = $Alderfall/Yui/Camera
@onready var cat: AnimatedSprite2D = $Alderfall/Kuro
var party: StoryParty
var cell := Vector2i(14, 34)
var cat_cell := Vector2i(14, 35)
var previous_cat_cell := cat_cell
var facing := Vector2i.DOWN
var cat_facing := Vector2i.UP
var moving := false
var exploring := false
var held: Array[Vector2i] = []
var blocked: Dictionary[Vector2i, bool] = {}
var enemies: Array[OverworldMonster] = []
var defeated := PackedStringArray()
var gelatin_found := false
var paths := AStarGrid2D.new()
var _step_elapsed := 0.0
var _step_duration := STEP_TIME


func _ready() -> void:
	for layer: TileMapLayer in [map.get_node("Canopy"), map.get_node("Woods"), map.get_node("Boulders")]:
		for anchor in layer.get_used_cells():
			var source := layer.tile_set.get_source(layer.get_cell_source_id(anchor)) as TileSetAtlasSource
			var width := source.get_tile_size_in_atlas(layer.get_cell_atlas_coords(anchor)).x
			for x in width:
				blocked[anchor + Vector2i(x, 0)] = true
	paths.region = ground.get_used_rect()
	paths.cell_size = ground.tile_set.tile_size
	paths.offset = _feet(Vector2i.ZERO)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	paths.update()
	paths.fill_solid_region(paths.region)
	for at in ground.get_used_cells():
		if can_enter(at):
			paths.set_point_solid(at, false)
	for child in map.get_children():
		if child is OverworldMonster:
			child.spawn(ground.local_to_map(child.position - Vector2(0, 8)), paths)
			enemies.append(child)
	place_party(cell, cat_cell)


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
		if exploring and next.y == 4 and next.x >= 12 and next.x <= 15:
			reached_rockfall.emit()
		elif exploring and not gelatin_found and FIRST_BOULDER.has_point(next):
			if party.add_item(&"gelatin"):
				gelatin_found = true
				found_gelatin.emit()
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


func _chase_area() -> Rect2:
	# Follow Yui even between camera updates, respecting the map edges.
	var half_view := get_viewport_rect().size / camera.zoom * 0.5
	var center := player.position.clamp(
		Vector2(camera.limit_left, camera.limit_top) + half_view,
		Vector2(camera.limit_right, camera.limit_bottom) - half_view
	)
	return Rect2(center - half_view, half_view * 2).grow(-SIGHT_MARGIN_TILES * paths.cell_size.x)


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
		var chase_area := _chase_area()
		for enemy in enemies:
			var before := enemy.position - player_before
			# Include both edges when the monster stands exactly on the margin.
			var inside := enemy.position == enemy.position.clamp(chase_area.position, chase_area.end)
			enemy.advance(delta, cell, paths, inside)
			var offset := enemy.position - player.position
			if offset.length_squared() <= CONTACT_RADIUS * CONTACT_RADIUS:
				moving = false
				_pose(false)
				reached_enemy.emit(enemy, _opening_from(before if offset.is_zero_approx() else offset))
				return
	if moving and _step_elapsed >= _step_duration:
		moving = false
		if exploring and not held.is_empty():
			walk(held.back())
		else:
			_pose(false)


func _opening_from(offset: Vector2) -> StoryBattleRound.Opening:
	var forward := Vector2(facing).dot(offset)
	var sideways := absf(Vector2(facing).cross(offset))
	if forward > sideways:
		return StoryBattleRound.Opening.PLAYER_FIRST
	if -forward > sideways:
		return StoryBattleRound.Opening.AMBUSH
	return StoryBattleRound.Opening.NEUTRAL


func remove_enemy(enemy: OverworldMonster) -> void:
	paths.set_point_solid(enemy.cell, false)
	paths.set_point_solid(enemy.destination, false)
	enemies.erase(enemy)
	defeated.append(enemy.name)
	enemy.queue_free()


func retreat_from(enemy: OverworldMonster) -> void:
	enemy.break_off_chase(paths)
	# Prefer Yui's last tile. A pursuing monster may now occupy it.
	var candidates: Array[Vector2i] = [cat_cell, cell]
	var follower_tile: Dictionary[Vector2i, Vector2i] = {cat_cell: previous_cat_cell, cell: cat_cell}
	var i := 0
	while i < candidates.size():
		var at := candidates[i]
		if not paths.is_point_solid(at):
			place_party(at, follower_tile[at])
			return
		for direction: Vector2i in FACING:
			var next := at + direction
			if can_enter(next) and not follower_tile.has(next):
				follower_tile[next] = at
				candidates.append(next)
		i += 1


func snapshot() -> Dictionary:
	var positions := {}
	for enemy in enemies:
		positions[enemy.name] = {
			"cell": enemy.cell, "facing": enemy.facing, "patrol_index": enemy.patrol_index,
		}
	return {
		"cell": cell, "cat": cat_cell, "previous_cat": previous_cat_cell,
		"facing": facing, "cat_facing": cat_facing,
		"enemies": positions, "defeated": defeated.duplicate(),
		"gelatin_found": gelatin_found,
	}


func restore(saved: Dictionary) -> void:
	gelatin_found = saved.get("gelatin_found", false)
	var cleared: PackedStringArray = saved.get("defeated", PackedStringArray())
	for enemy: OverworldMonster in enemies.duplicate():
		if enemy.name in cleared:
			remove_enemy(enemy)
		else:
			paths.set_point_solid(enemy.cell, false)
			paths.set_point_solid(enemy.destination, false)
	for enemy in enemies:
		# Older saves contain just the tile.
		var state: Variant = saved.get("enemies", {}).get(enemy.name, enemy.home)
		if state is Vector2i:
			state = {"cell": state}
		var at: Vector2i = state.get("cell", enemy.home)
		var direction: Vector2i = state.get("facing", enemy.facing)
		if direction in FACING:
			enemy.facing = direction
		enemy.patrol_index = maxi(0, state.get("patrol_index", 0))
		enemy.cell = at if can_enter(at) else enemy.home
		enemy.destination = enemy.cell
		enemy.break_off_chase(paths)
		paths.set_point_solid(enemy.cell)
	var at: Vector2i = saved.get("cell", cell)
	var follower: Vector2i = saved.get("cat", cat_cell)
	if can_enter(at) and can_enter(follower) and FACING.has(at - follower):
		facing = saved.get("facing", facing)
		cat_facing = saved.get("cat_facing", cat_facing)
		place_party(at, follower)
		previous_cat_cell = saved.get("previous_cat", follower)
