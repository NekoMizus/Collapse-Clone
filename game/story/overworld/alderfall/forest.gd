extends "res://game/story/overworld/encounter_field.gd"

signal reached_mountain
signal reached_beach
signal inspected(text: String)
signal returned_to_town
signal reached_rockfall
signal found_gelatin

const Fox := preload("res://game/story/overworld/fox.tscn")
const RABBITS := [Vector2i(22, 79), Vector2i(49, 45), Vector2i(32, 12)]
const EXTRA_GLADES := [^"Fern glade 1", ^"Dew glade 1", ^"Fern glade 2", ^"Dew glade 3"]
const FIRST_BOULDER := Rect2i(24, 87, 2, 2)
const MAP_ID := "high_hollow"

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
	_block_tiles($Alderfall/Collision)
	$Alderfall/Rockfall.visible = not revisit
	$Alderfall/OpenRoutes.visible = revisit
	$Alderfall/GreenSlime.position = _feet(_waypoint("Fern glade 3"))
	$Alderfall/BlueSlime.position = _feet(_waypoint("Dew glade 2"))
	boss_spawn = _waypoint("Southern clearing")
	alternate_spawn = boss_spawn + Vector2i(-2, -2)
	$Alderfall/RedSlime.position = _feet(boss_spawn)
	if revisit:
		boss = $Alderfall/RedSlime
		for sign: Sprite2D in $Alderfall/OpenRoutes.get_children():
			blocked[ground.local_to_map(sign.position)] = true
		for i in EXTRA_GLADES.size():
			var source := $Alderfall/GreenSlime if i % 2 == 0 else $Alderfall/BlueSlime
			var slime := source.duplicate() as OverworldMonster
			slime.name = "Patrol%d" % i
			slime.position = _feet(_waypoint(EXTRA_GLADES[i]))
			map.add_child(slime)
	else:
		_block_tiles($Alderfall/Rockfall)
	spawn_rabbits(RABBITS)
	if revisit:
		var fox := Fox.instantiate() as OverworldMonster
		fox.position = _feet(Vector2i(85, 35))
		map.add_child(fox)
	setup_encounters()
	_initial_slimes = target_count()
	if revisit:
		arrive_from_town()
	else:
		place_party(Vector2i(25, 81), Vector2i(25, 82))


func _waypoint(marker: NodePath) -> Vector2i:
	return ground.local_to_map(map.get_node(marker).position)


func arrive_from_town() -> void:
	_arrive(_waypoint("Arrival"), Vector2i.DOWN)


func arrive_from_mountain() -> void:
	_arrive(_waypoint("East") + 3 * Vector2i.LEFT, Vector2i.LEFT)


func arrive_from_beach() -> void:
	_arrive(_waypoint("South") + 3 * Vector2i.UP, Vector2i.UP)


func _arrive(at: Vector2i, direction: Vector2i) -> void:
	facing = direction
	cat_facing = direction
	place_party(at, at - direction)


func _on_blocked(at: Vector2i) -> void:
	# Only the five openings in Collision let the party step off the map.
	var bounds := ground.get_used_rect()
	if bounds.has_point(at):
		return
	if at.x < 0:
		inspected.emit("The trail goes west. Let’s stay in Al|der|fall for now.")
	elif revisit and at.y < 0:
		returned_to_town.emit()
	elif revisit and at.x == bounds.end.x:
		reached_mountain.emit()
	elif revisit and at.y == bounds.end.y:
		reached_beach.emit()


func _inspect(next: Vector2i) -> void:
	if not ground.get_used_rect().has_point(next):
		_on_blocked(next)
	elif revisit and next == _waypoint("OpenRoutes/BeachSign"):
		inspected.emit("Shell|bell Beach • South")
	elif revisit and next == _waypoint("OpenRoutes/MountainSign"):
		inspected.emit("White Wolf Moun|tain • East")
	elif not revisit and $Alderfall/Rockfall.get_cell_source_id(next) >= 0:
		reached_rockfall.emit()
	elif FIRST_BOULDER.has_point(next) and not gelatin_found:
		if party.add_item(&"gelatin"):
			last_gelatin_day = party.day
			found_gelatin.emit()


func snapshot() -> Dictionary:
	var saved := super()
	saved.map_id = MAP_ID
	saved.last_gelatin_day = last_gelatin_day
	if not revisit:
		saved.total_slimes = _initial_slimes
		saved.cleared_slimes = _initial_slimes - target_count()
	return saved


func restore(saved: Dictionary) -> void:
	last_gelatin_day = party.pickup_day(saved, "last_gelatin_day", "gelatin_found")
	# The former 30 × 40 forest used different cells even on walkable ground.
	if saved.get("map_id") != MAP_ID:
		super({"defeated": saved.get("defeated", PackedStringArray())})
	else:
		super(saved)
