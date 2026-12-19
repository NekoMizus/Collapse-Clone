extends "res://game/story/field.gd"

signal reached_enemy(enemy: OverworldMonster, opening: StoryBattleRound.Opening)
signal returned_to_town
signal reached_rockfall
signal found_gelatin

const SIGHT_MARGIN_TILES := 3
const CONTACT_RADIUS := 7.0
const EXTRA_SLIMES := [Vector2i(10, 10), Vector2i(21, 14), Vector2i(16, 19), Vector2i(14, 26)]
const FIRST_BOULDER := Rect2i(18, 34, 2, 1)

@onready var map: Node2D = $Alderfall
@onready var camera: Camera2D = $Alderfall/Yui/Camera
var enemies: Array[OverworldMonster] = []
var defeated := PackedStringArray()
var gelatin_found := false
var revisit := false
var on_assignment := false
var paths := AStarGrid2D.new()


func _ready() -> void:
	ground = $Alderfall/Grass
	player = $Alderfall/Yui
	cat = $Alderfall/Kuro
	if revisit:
		for x in [12, 14]:
			$Alderfall/Boulders.erase_cell(Vector2i(x, 4))
		for i in EXTRA_SLIMES.size():
			var source := $Alderfall/GreenSlime if i % 2 == 0 else $Alderfall/BlueSlime
			var slime := source.duplicate() as OverworldMonster
			slime.name = "Patrol%d" % i
			slime.position = _feet(EXTRA_SLIMES[i])
			map.add_child(slime)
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
			if revisit and child == $Alderfall/RedSlime:
				child.hide()
				continue
			child.spawn(ground.local_to_map(child.position - Vector2(0, 8)), paths)
			enemies.append(child)
	if revisit:
		arrive_from_town()
	else:
		place_party(Vector2i(14, 34), Vector2i(14, 35))


func arrive_from_town() -> void:
	facing = Vector2i.DOWN
	cat_facing = facing
	place_party(Vector2i(14, 2), Vector2i(14, 1))


func _on_blocked(at: Vector2i) -> void:
	if revisit and at.y < 0:
		returned_to_town.emit()


func reveal_boss() -> bool:
	if not on_assignment or not enemies.is_empty() or "RedSlime" in defeated:
		return false
	var boss: OverworldMonster = $Alderfall/RedSlime
	# The southern clearing is beyond the last bend in the trail.
	var at := Vector2i(15, 35)
	if party_occupies(at):
		at = Vector2i(13, 33)
	boss.spawn(at, paths)
	boss.show()
	enemies.append(boss)
	return true


func _chase_area() -> Rect2:
	# Follow Yui even between camera updates, respecting the map edges.
	var half_view := get_viewport_rect().size / camera.zoom * 0.5
	var center := player.position.clamp(
		Vector2(camera.limit_left, camera.limit_top) + half_view,
		Vector2(camera.limit_right, camera.limit_bottom) - half_view
	)
	return Rect2(center - half_view, half_view * 2).grow(-SIGHT_MARGIN_TILES * paths.cell_size.x)


func _inspect(next: Vector2i) -> void:
	if revisit and next.y < 0:
		returned_to_town.emit()
	elif not revisit and next.y == 4 and next.x >= 12 and next.x <= 15:
		reached_rockfall.emit()
	elif not gelatin_found and (FIRST_BOULDER.has_point(next) or FIRST_BOULDER.has_point(cell)):
		if party.add_item(&"gelatin"):
			gelatin_found = true
			found_gelatin.emit()


func _advance_world(delta: float, player_before: Vector2) -> void:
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
		"facing": facing, "cat_facing": cat_facing, "followers": follower_cells(),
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
	if revisit and "RedSlime" in cleared:
		defeated.append("RedSlime")
	elif reveal_boss():
		paths.set_point_solid(enemies[0].cell, false)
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
		place_party(at, follower, saved.get("followers", []))
		previous_cat_cell = saved.get("previous_cat", follower)
