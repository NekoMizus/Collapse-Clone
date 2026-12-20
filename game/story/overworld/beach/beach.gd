extends "res://game/story/overworld/encounter_field.gd"

signal returned_to_wood

const ENTRY := Vector2i(17, 0)
const PARASOL := Vector2i(21, 4)
const SURF := [
	10, 10, 11, 11, 12, 12, 12, 12, 11, 11, 10, 10, 9, 9, 8, 8, 8, 8,
	8, 8, 8, 9, 9, 10, 10, 11, 11, 11, 12, 12, 12, 12, 11, 11, 10, 10,
]
# Rocks and sea grass hem in the dunes. Stars and shells sit flush with the sand.
const DUNES := [
	"################...#################",
	"##P..v..##.v..P.....P..v#...P..v####",
	"#v....P..v..s......s....P.....#..Pv#",
	"#..~.....*....v.......~...#..v.....#",
	"#....s....#.............*.........~#",
	"##.v.....vP....~...*......v..~.....#",
	"#P....~......s........s...#....P..v#",
	"#.......*......*........~.....v...##",
	"#..s......vP............#..s.....~P#",
	"#.....v.................v.....*...v#",
	"....*...s...................v....s..",
	".....s........................s.....",
]
const DETAILS := {"#": 8, "v": 9, "*": 10, "s": 11, "~": 2}


func _ready() -> void:
	map = $Shore
	player = $Shore/Yui
	cat = $Shore/Kuro
	camera = $Shore/Yui/Camera
	ground = $Shore/Sand
	# The beach always has a local boss, independent of the current Guild job.
	on_assignment = true
	boss = $Shore/GiantCrab
	boss_spawn = Vector2i(17, 6)
	alternate_spawn = Vector2i(21, 5)
	for x in SURF.size():
		_build_column(x)
	$Shore/Parasol.position = _feet(PARASOL)
	$Shore/Towel.position = ground.map_to_local(PARASOL + Vector2i.DOWN)
	blocked[PARASOL] = true
	for crab in [$Shore/SandCrab, $Shore/HermitCrab]:
		crab.health = StoryBattleRound.CRAB_HP
		var second := crab.duplicate() as OverworldMonster
		second.name = crab.name + "2"
		second.position = _feet(Vector2i(29, 8) if crab == $Shore/SandCrab else Vector2i(5, 9))
		map.add_child(second)
	var gull := $Shore/Seagull.duplicate() as OverworldMonster
	gull.name = "Seagull2"
	gull.position = _feet(Vector2i(27, 3))
	gull.patrol_offsets = [Vector2i(5, 4), Vector2i.ZERO]
	map.add_child(gull)
	setup_encounters()
	arrive()


func _build_column(x: int) -> void:
	var edge: int = SURF[x]
	var slope := 0
	if x > 0 and SURF[x - 1] < edge:
		slope = 1
	elif x + 1 < SURF.size() and SURF[x + 1] < edge:
		slope = -1
	var flip := TileSetAtlasSource.TRANSFORM_FLIP_H if slope < 0 else 0
	for y in 16:
		var at := Vector2i(x, y)
		if y >= edge:
			var water := 12
			if y == edge:
				water = 7 if slope else 5
			elif y == 13:
				water = 13
			elif y > 13:
				water = 14 if hash(at) % 3 == 0 else 15
			elif hash(at) % 5 == 0:
				water = 4
			elif hash(at) % 3 == 0:
				water = 3
			ground.set_cell(at, 0, Vector2i(water, 0), flip)
			blocked[at] = true
			continue
		ground.set_cell(at, 0, Vector2i(1 if hash(at) % 3 == 0 else 0, 0))
		var detail: String = DUNES[y][x]
		if slope and y == edge - 1:
			$Shore/Details.set_cell(at, 0, Vector2i(6, 0), flip)
			blocked[at] = true
		elif detail == "P":
			var palm := Sprite2D.new()
			palm.texture = preload("res://assets/overworld/beach/palm.png")
			palm.material = preload("res://game/story/overworld/beach/beach_ink.tres")
			palm.position = _feet(at)
			palm.offset.y = -16
			palm.flip_h = x % 2 == 0
			map.add_child(palm)
			blocked[at] = true
		elif detail in DETAILS:
			$Shore/Details.set_cell(at, 0, Vector2i(DETAILS[detail], 0))
			if detail in ["#", "v"]:
				blocked[at] = true


func arrive() -> void:
	facing = Vector2i.DOWN
	cat_facing = facing
	place_party(ENTRY + facing * 2, ENTRY + facing)


func _on_blocked(at: Vector2i) -> void:
	if at.y < 0 and absi(at.x - ENTRY.x) <= 1:
		returned_to_wood.emit()


func _inspect(at: Vector2i) -> void:
	_on_blocked(at)
