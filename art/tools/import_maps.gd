extends SceneTree
## Run after editing a map in Tiled, e.g. godot --headless --script art/tools/import_maps.gd -- town
## Only the named layers and placements are imported. Godot owns materials, scripts and actors.

const MAPS := {
	"alderfall": ["alderfall", "."],
	"town": ["southgate", "."],
	"mountain": ["whitewolf", "Pass"],
	"den": ["whitewolf", "Den"],
	"beach": ["beach", "Shore"],
}
const SOURCE := "res://art/source/maps/"
const FLIP_H := 0x80000000
const FLIP_V := 0x40000000
const TILE_ID := 0x0fffffff


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not MAPS.has(args[0]):
		printerr("Choose a map after -- from ", MAPS.keys())
		quit(1)
		return
	var key := args[0]
	var path := "res://game/story/overworld/%s/%s.tscn" % [MAPS[key][0], key]
	var uid := ResourceLoader.get_resource_uid(path)
	var scene := load(path) as PackedScene
	if not scene:
		quit(1)
		return
	var field := scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	if not field:
		quit(1)
		return
	var map := field.get_node(MAPS[key][1])
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + key + ".tmj"))
	var ok := data is Dictionary and _apply(map, data)
	if ok:
		ok = scene.pack(field) == OK and ResourceSaver.save(scene, path) == OK
	# Command-line saves can drop the scene UID assigned by the editor.
	if ok and uid != ResourceUID.INVALID_ID:
		ok = ResourceSaver.set_uid(path, uid) == OK
	field.free()
	print("Saved " if ok else "Could not import ", path)
	quit(0 if ok else 1)


# Both regular sheets and Tiled image collections (trees, arches) refer to
# regions of the original PNGs. Match by texture, independent of tileset order.
func _regions(banks: Array) -> Dictionary:
	var regions := {}
	for bank: Dictionary in banks:
		if bank.has("source") or bank.get("margin", 0) or bank.get("spacing", 0):
			printerr("Use embedded tilesets without margins or spacing.")
			return {}
		var first := int(bank.firstgid)
		if bank.has("image"):
			var size := Vector2i(bank.tilewidth, bank.tileheight)
			var columns := int(bank.columns)
			for i in int(bank.tilecount):
				var at := Vector2i(i % columns, i / columns)
				regions[first + i] = [bank.image, Rect2i(at * size, size)]
		else:
			for piece: Dictionary in bank.tiles:
				regions[first + int(piece.id)] = [piece.image, Rect2i(piece.get("x", 0), piece.get("y", 0),
						piece.get("width", piece.imagewidth), piece.get("height", piece.imageheight))]
	return regions


func _apply(map: Node, data: Dictionary) -> bool:
	if data.get("infinite", true) or data.get("orientation") != "orthogonal":
		return false
	if data.tilewidth != 16 or data.tileheight != 16:
		return false
	var regions := _regions(data.tilesets)
	if regions.is_empty():
		return false
	var remaining := map.find_children("*", "TileMapLayer", false)
	for layer: Dictionary in data.layers:
		if layer.get("offsetx", 0) or layer.get("offsety", 0) or layer.x or layer.y:
			printerr("Unsupported layer offset on ", layer.name)
			return false
		if layer.type == "tilelayer":
			var target := map.get_node_or_null(layer.name) as TileMapLayer
			if target not in remaining or not _paint(target, layer, regions):
				printerr("Invalid tile layer ", layer.name)
				return false
			remaining.erase(target)
		elif layer.type == "objectgroup":
			for obj: Dictionary in layer.objects:
				if not _place(map, obj, regions):
					printerr("Invalid object ", obj.name)
					return false
		else:
			return false
	return remaining.is_empty()


func _paint(layer: TileMapLayer, data: Dictionary, regions: Dictionary) -> bool:
	if data.data is not Array or data.data.size() != data.width * data.height:
		return false
	var tiles := layer.tile_set
	var sources := {}
	for i in tiles.get_source_count():
		var id := tiles.get_source_id(i)
		var atlas := tiles.get_source(id) as TileSetAtlasSource
		sources[atlas.texture.resource_path] = id
	var width := int(data.width)
	layer.clear()
	for i in data.data.size():
		var gid := int(data.data[i])
		if gid == 0:
			continue
		if gid & 0x30000000 or not regions.has(gid & TILE_ID):
			return false
		var region: Array = regions[gid & TILE_ID]
		var image := SOURCE.path_join(region[0]).simplify_path()
		if not sources.has(image):
			return false
		var source: int = sources[image]
		var atlas := tiles.get_source(source) as TileSetAtlasSource
		var rect: Rect2i = region[1]
		var coords := rect.position / tiles.tile_size
		if not atlas.has_tile(coords) or atlas.get_tile_texture_region(coords) != rect:
			return false
		var flags := TileSetAtlasSource.TRANSFORM_FLIP_H if gid & FLIP_H else 0
		if gid & FLIP_V:
			flags |= TileSetAtlasSource.TRANSFORM_FLIP_V
		layer.set_cell(Vector2i(i % width, i / width), source, coords, flags)
	return true


func _place(map: Node, obj: Dictionary, regions: Dictionary) -> bool:
	var actor := map.get_node_or_null(obj.name) as Node2D
	if not actor or actor.get_parent() != map or obj.rotation != 0:
		return false
	actor.position = Vector2(obj.x, obj.y)
	if obj.get("point", false):
		return actor is AnimatedSprite2D or actor is Sprite2D or actor is Marker2D
	var sprite := actor as Sprite2D
	var gid := int(obj.get("gid", 0))
	if not sprite or not regions.has(gid & TILE_ID) or gid & 0x30000000:
		return false
	var region: Array = regions[gid & TILE_ID]
	var rect: Rect2i = region[1]
	if SOURCE.path_join(region[0]).simplify_path() != sprite.texture.resource_path:
		return false
	if rect.size != Vector2i(obj.width, obj.height):
		return false
	sprite.region_enabled = rect.size != Vector2i(sprite.texture.get_size())
	if sprite.region_enabled:
		sprite.region_rect = rect
	sprite.flip_h = gid & FLIP_H != 0
	sprite.flip_v = gid & FLIP_V != 0
	# Tiled anchors tile objects at bottom left, Godot centers them with a draw offset.
	sprite.position += Vector2(obj.width, -obj.height) / 2 - sprite.offset
	return true
