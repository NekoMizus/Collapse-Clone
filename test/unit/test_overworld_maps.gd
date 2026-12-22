extends GutTest

const Town := preload("res://game/story/overworld/southgate/town.tscn")
const Beach := preload("res://game/story/overworld/beach/beach.tscn")
const Mountain := preload("res://game/story/overworld/whitewolf/mountain.tscn")
const Den := preload("res://game/story/overworld/whitewolf/den.tscn")


func test_maps_are_painted_before_ready_and_unchanged_on_entry() -> void:
	for scene: PackedScene in [Town, Beach, Mountain, Den]:
		var field := scene.instantiate()
		var layers := field.find_children("*", "TileMapLayer")
		assert_false(layers.is_empty(), scene.resource_path)
		var saved := {}
		for layer: TileMapLayer in layers:
			assert_false(layer.get_used_cells().is_empty(), layer.name)
			saved[layer] = layer.tile_map_data
		add_child_autofree(field)
		for layer: TileMapLayer in layers:
			assert_eq(layer.tile_map_data, saved[layer], layer.name)


func test_every_walkable_southgate_cell_connects_to_the_guild() -> void:
	var town := Town.instantiate()
	add_child_autofree(town)
	var todo: Array[Vector2i] = [town.GUILD + Vector2i.DOWN]
	var visited := {}
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		if visited.has(at) or not town.can_enter(at):
			continue
		visited[at] = true
		for direction: Vector2i in town.FACING:
			todo.append(at + direction)
	# Old saves can resume on any patch of grass, including behind the shops.
	var isolated: Array[Vector2i] = []
	for at in town.ground.get_used_cells():
		if town.can_enter(at) and not visited.has(at):
			isolated.append(at)
	assert_true(isolated.is_empty(), str(isolated))
	for door: Vector2i in town.HOUSES:
		assert_false(town.can_enter(door))
		assert_has(visited, door + Vector2i.DOWN)
		assert_has(visited, door + Vector2i.ONE, "Kuro's return tile at " + str(door))
	for lane in [town.GATE, town.GATE + 1]:
		assert_has(visited, Vector2i(lane, town.SIZE.y - 1))
		assert_has(visited, Vector2i(lane, 3))
	for y in [town.SIDE_ROAD, town.SIDE_ROAD + 1]:
		assert_has(visited, Vector2i(0, y))
		assert_has(visited, Vector2i(town.SIZE.x - 1, y))
	assert_has(visited, Vector2i(60, 48), "farm entrance")
	assert_has(visited, Vector2i(12, 48), "training yard entrance")


func test_swanheart_bridges_and_walls_match_the_painted_map() -> void:
	var town := Town.instantiate()
	add_child_autofree(town)
	assert_eq(town.ground.get_used_rect(), Rect2i(Vector2i.ZERO, town.SIZE))
	assert_eq(Vector2i(town.camera.limit_right, town.camera.limit_bottom), town.SIZE * 16)
	var bridges: TileMapLayer = town.get_node("Crossings")
	var water: TileMapLayer = town.get_node("Water")
	assert_eq(bridges.get_used_cells().size(), 3 * 2 * 4)
	for at in bridges.get_used_cells():
		assert_true(town.can_enter(at), str(at))
		assert_ne(water.get_cell_source_id(at), -1)
	for at in water.get_used_cells():
		assert_eq(town.can_enter(at), bridges.get_cell_source_id(at) != -1, str(at))
	for x in town.SIZE.x:
		assert_false(town.can_enter(Vector2i(x, 2)))
		assert_eq(town.can_enter(Vector2i(x, town.SIZE.y - 1)), x in [town.GATE, town.GATE + 1])
