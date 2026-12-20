extends "res://game/story/overworld/encounter_field.gd"

signal left_den

const ROOM := [
	"          ######         ",
	"       ###..**..###      ",
	"      <*....p.....>      ",
	"  ####.....B.....*.###   ",
	" <*.....*^^^^.p.......>  ",
	" <..s...>    <.....b..*> ",
	"<.......>    <*........> ",
	"<....*..#####....*.....> ",
	" <.........p....> <...>  ",
	"  <...> <....*..###..>   ",
	"   <..##....f........>   ",
	"   <......*...........>  ",
	"  <..*.......p..*^....>  ",
	" <.......^^^....> <..*>  ",
	" <...b..>   <...###..>   ",
	" <*.....#####.....s..>   ",
	"  <........p........>    ",
	"   <...*.........*.>     ",
	"     <.....p.....>       ",
	"       <.*....*.>        ",
	"          <.v.>          ",
]
const WALLS := {"#": Vector2i(10, 2), "<": Vector2i(10, 3), ">": Vector2i(11, 3), "v": Vector2i(11, 2)}
const EXIT := Vector2i(12, 20)


func _ready() -> void:
	map = $Den
	player = $Den/Yui
	cat = $Den/Kuro
	camera = $Den/Yui/Camera
	ground = $Den/Floor
	boss = $Den/Bear
	alternate_spawn = Vector2i(16, 3)
	var residents := {"b": [$Den/Bat2, $Den/Bat], "s": [$Den/Snake2, $Den/Snake], "f": [$Den/Frog]}
	for y in ROOM.size():
		for x in ROOM[y].length():
			var tile: String = ROOM[y][x]
			if tile == " ":
				continue
			var at := Vector2i(x, y)
			if tile == "^":
				ground.set_cell(at, 0, WALLS["#"], TileSetAtlasSource.TRANSFORM_FLIP_V)
				blocked[at] = true
				continue
			if tile in WALLS:
				ground.set_cell(at, 0, WALLS[tile])
				blocked[at] = true
				continue
			ground.set_cell(at, 0, Vector2i(6, 3 if hash(at) % 4 == 0 else 2))
			if tile in residents:
				residents[tile].pop_back().position = _feet(at)
			elif tile == "B":
				boss_spawn = at
			elif tile == "*":
				$Den/Details.set_cell(at, 0, Vector2i.ZERO)
				blocked[at] = true
			elif tile == "p":
				$Den/Details.set_cell(at, 0, Vector2i.RIGHT)
	setup_encounters()
	arrive()


func arrive() -> void:
	facing = Vector2i.UP
	cat_facing = facing
	place_party(EXIT + facing * 2, EXIT + facing)


func _on_blocked(at: Vector2i) -> void:
	if at == EXIT:
		left_den.emit()


func _inspect(at: Vector2i) -> void:
	_on_blocked(at)
