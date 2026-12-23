extends GutTest

const FOREST := preload("res://assets/overworld/alderfall/forest.tres")
const ACCENTS := ["38b818", "c09038", "287000", "686868", "f39bae", "785018", "406898"]


func test_acorn_brook_water_and_well_use_their_own_animation_frames() -> void:
	var tiles := preload("res://assets/overworld/alderfall/acorn_brook.tres")
	var atlas := tiles.get_source(0) as TileSetAtlasSource
	for at in [Vector2i(0, 13), Vector2i(8, 13), Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 5), Vector2i(1, 5)]:
		var water: bool = at.y == 13
		assert_eq(atlas.get_tile_animation_frames_count(at), 8)
		assert_almost_eq(atlas.get_tile_animation_total_duration(at), 1.12 if water else 2.24, 0.001)
		for frame in 8:
			var offset := Vector2i.RIGHT * frame * (1 if water else 2)
			assert_eq(atlas.get_tile_texture_region(at, frame).position, (at + offset) * 16)


func test_each_bank_is_a_two_bit_indexed_sheet_in_the_overworld_palette() -> void:
	assert_eq(FOREST.tile_size, Vector2i(16, 16))
	assert_eq(FOREST.get_source_count(), ACCENTS.size())
	for id in ACCENTS.size():
		var source := FOREST.get_source(id) as TileSetAtlasSource
		var bytes := FileAccess.get_file_as_bytes(source.texture.resource_path)
		assert_eq(bytes[24], 2, source.resource_name)
		assert_eq(bytes[25], 3, source.resource_name)
		var image := Image.new()
		assert_eq(image.load_png_from_buffer(bytes), OK)
		var colors := {}
		for y in image.get_height():
			for x in image.get_width():
				colors[image.get_pixel(x, y).to_html()] = true
		var allowed := ["00000000", "000001ff", "f89850ff", ACCENTS[id] + "ff"]
		for color: String in colors:
			assert_has(allowed, color)
		assert_has(colors, ACCENTS[id] + "ff")


func test_trail_brush_handles_an_inside_corner_and_updates_an_existing_end() -> void:
	var layer := TileMapLayer.new()
	add_child_autofree(layer)
	layer.tile_set = FOREST
	var patch: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN]
	layer.set_cells_terrain_connect(patch, 0, 0, false)
	var elbow := layer.get_cell_tile_data(Vector2i.ZERO)
	assert_eq(elbow.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE), 0)
	assert_eq(elbow.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE), 0)
	assert_eq(elbow.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER), -1)
	layer.set_cells_terrain_connect([Vector2i.ONE], 0, 0, false)
	var filled := layer.get_cell_tile_data(Vector2i.ZERO)
	assert_eq(filled.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER), 0)
	assert_eq(layer.get_cell_tile_data(Vector2i.RIGHT).get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE), 0)


func test_house_kits_share_the_same_roof_and_wall_module_layout() -> void:
	var cabin := FOREST.get_source(5) as TileSetAtlasSource
	var cottage := FOREST.get_source(6) as TileSetAtlasSource
	assert_eq(cabin.get_tiles_count(), cottage.get_tiles_count())
	for i in cabin.get_tiles_count():
		var coords := cabin.get_tile_id(i)
		assert_true(cottage.has_tile(coords))
		assert_eq(cabin.get_tile_size_in_atlas(coords), Vector2i.ONE)
		assert_eq(cottage.get_tile_size_in_atlas(coords), Vector2i.ONE)
		assert_eq(cabin.get_tile_data(coords, 0).get_custom_data("piece"),
				cottage.get_tile_data(coords, 0).get_custom_data("piece"))
	for x in 3:
		var edge: String = ["left", "middle", "right"][x]
		assert_eq(cabin.get_tile_data(Vector2i(x, 2), 0).get_custom_data("piece"), "eave / " + edge)
	for column in range(1, 4):
		var kind: String = ["blank", "window", "door"][column - 1]
		assert_eq(cabin.get_tile_data(Vector2i(column, 3), 0).get_custom_data("piece"), "Wall / " + kind)
