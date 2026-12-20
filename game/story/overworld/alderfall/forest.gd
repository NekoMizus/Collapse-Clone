extends "res://game/story/overworld/encounter_field.gd"

signal reached_mountain
signal reached_beach
signal inspected(text: String)
signal returned_to_town
signal reached_rockfall
signal found_gelatin

const RABBITS := [Vector2i(19, 31), Vector2i(12, 22), Vector2i(18, 13)]
const EXTRA_SLIMES := [Vector2i(10, 10), Vector2i(21, 14), Vector2i(16, 19), Vector2i(14, 26)]
const FIRST_BOULDER := Rect2i(18, 34, 2, 1)

var last_gelatin_day := 0
var gelatin_found: bool:
	get:
		return not party.hidden_item_ready(last_gelatin_day, party.replenish.forest_boulder)
var revisit := false
var _initial_slimes: int


func _ready() -> void:
	map = $Alderfall
	camera = $Alderfall/Yui/Camera
	ground = $Alderfall/Grass
	player = $Alderfall/Yui
	cat = $Alderfall/Kuro
	if revisit:
		boss = $Alderfall/RedSlime
		boss_spawn = Vector2i(15, 35)
		alternate_spawn = Vector2i(13, 33)
		_open_pass()
		_open_beach_path()
		for x in [12, 14]:
			$Alderfall/Boulders.erase_cell(Vector2i(x, 4))
		for i in EXTRA_SLIMES.size():
			var source := $Alderfall/GreenSlime if i % 2 == 0 else $Alderfall/BlueSlime
			var slime := source.duplicate() as OverworldMonster
			slime.name = "Patrol%d" % i
			slime.position = _feet(EXTRA_SLIMES[i])
			map.add_child(slime)
	spawn_rabbits(RABBITS)
	for layer: TileMapLayer in [map.get_node("Canopy"), map.get_node("Woods"), map.get_node("Boulders")]:
		for anchor in layer.get_used_cells():
			var source := layer.tile_set.get_source(layer.get_cell_source_id(anchor)) as TileSetAtlasSource
			var width := source.get_tile_size_in_atlas(layer.get_cell_atlas_coords(anchor)).x
			for x in width:
				blocked[anchor + Vector2i(x, 0)] = true
	setup_encounters()
	_initial_slimes = target_count()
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
	elif revisit and at.x == 30 and at.y in [9, 10, 11]:
		reached_mountain.emit()
	elif revisit and at.y == 40 and at.x in [13, 14, 15]:
		reached_beach.emit()


func _open_beach_path() -> void:
	for x in [13, 15]:
		$Alderfall/Thickets.erase_cell(Vector2i(x, 39))
	for x in [13, 14, 15]:
		$Alderfall/Canopy.erase_cell(Vector2i(x, 39))
	for y in [37, 38, 39]:
		$Alderfall/Trails.set_cell(Vector2i(14, y), 1, Vector2i(5, 0))
	_add_sign(Vector2i(16, 39), preload("res://assets/overworld/beach/south.png"))


func _open_pass() -> void:
	# Extend the east fork through the trees once the opening is over.
	$Alderfall/Woods.erase_cell(Vector2i(21, 10))
	$Alderfall/Woods.erase_cell(Vector2i(24, 9))
	for x in range(21, 30):
		for y in [9, 10, 11]:
			var at := Vector2i(x, y)
			$Alderfall/Thickets.erase_cell(at)
			$Alderfall/Canopy.erase_cell(at)
			$Alderfall/Meadow.erase_cell(at)
		$Alderfall/Trails.set_cell(Vector2i(x, 10), 1, Vector2i(2, 1))
	$Alderfall/Trails.erase_cell(Vector2i(21, 9))
	_add_sign(Vector2i(23, 9), preload("res://assets/overworld/whitewolf/sign.png"))


func _add_sign(at: Vector2i, texture: Texture2D) -> void:
	var sign := Sprite2D.new()
	sign.texture = texture
	sign.position = ground.map_to_local(at)
	map.add_child(sign)
	blocked[at] = true


func _inspect(next: Vector2i) -> void:
	if revisit and (next.y < 0 or next.x == 30 or next.y == 40):
		_on_blocked(next)
	elif revisit and next == Vector2i(16, 39):
		inspected.emit("Shell|bell Beach • South")
	elif revisit and next == Vector2i(23, 9):
		inspected.emit("White Wolf Moun|tain • East")
	elif not revisit and next.y == 4 and next.x >= 12 and next.x <= 15:
		reached_rockfall.emit()
	elif (FIRST_BOULDER.has_point(next) or FIRST_BOULDER.has_point(cell)) and not gelatin_found:
		if party.add_item(&"gelatin"):
			last_gelatin_day = party.day
			found_gelatin.emit()


func snapshot() -> Dictionary:
	var saved := super()
	saved.last_gelatin_day = last_gelatin_day
	if not revisit:
		saved.total_slimes = _initial_slimes
		saved.cleared_slimes = _initial_slimes - target_count()
	return saved


func restore(saved: Dictionary) -> void:
	last_gelatin_day = party.pickup_day(saved, "last_gelatin_day", "gelatin_found")
	super(saved)
