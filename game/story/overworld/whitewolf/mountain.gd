extends "res://game/story/overworld/encounter_field.gd"

signal returned_to_wood
signal entered_den
signal inspected(text: String)

# Each shelf has a pair of stairs. Paw prints lead back and forth up the pass.
const RIDGE := [
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"############---#############",
	"============D--=============",
	"TTT..r...........r..T..r.TTT",
	"TT......T...p.............TT",
	"T..r....T.......p.........rT",
	"TT........p........p....T..T",
	"TTT..T......r....T....p..TTT",
	"##############---####ss#####",
	"==============---====ss=====",
	"TT..T....r...T..T......r.TTT",
	"T.................p........T",
	"Tr..p....p....p.........T..T",
	"T......r....TT.....r.......T",
	"TT..p......TTT...T....r..TTT",
	"####ss######################",
	"====ss======================",
	"TT.....T....T.....r.....T..T",
	"T......p.......r......T...TT",
	"TT.r.......p.....p.......r.T",
	"T.......T.....T......p.....T",
	"TTT..T....r.....r........TTT",
	"########---#########ss######",
	"========---=========ss======",
	"TTTTT..T...r...TT........TTT",
	"TTT....r.........p......r.TT",
	"TT.........p..p......T.....T",
	"...p...p........r.........TT",
	".....T....r.T.........T..TTT",
	"TTT........TTT...TT..TTTTTTT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTT",
]
const PACK := [Vector2i(9, 28), Vector2i(19, 27), Vector2i(16, 20),
		Vector2i(5, 19), Vector2i(10, 13), Vector2i(21, 12), Vector2i(17, 6)]
const RABBITS := [Vector2i(6, 26), Vector2i(11, 19), Vector2i(16, 14)]
const MOUTH := Vector2i(15, 10)
const DEN_MOUTH := Vector2i(9, 24)
const ARCH_REGION := Rect2(48, 32, 48, 32)
const SKELETON_REGION := Rect2(128, 32, 16, 32)
# Keep the room outside the pass camera limits so saves use ordinary field coordinates.
const CAVE := Vector2i(38, 1)
const EXIT := CAVE + Vector2i(5, 7)
const SKELETON := CAVE + Vector2i(6, 2)
const BAG := SKELETON + Vector2i.RIGHT
const ROOM := [
	"   ###     ",
	" ##...#### ",
	" <.......> ",
	"<.........>",
	"<.........>",
	" <.......> ",
	"  <.....>  ",
	"    <v>    ",
]
const CAVE_TILES := {"#": Vector2i(10, 2), "<": Vector2i(10, 3), ">": Vector2i(11, 3), "v": Vector2i(11, 2)}
const TILES := {"#": 3, "=": 4, "s": 5, "r": 6, "T": 7, "p": 2, "D": 9}


func _ready() -> void:
	map = $Pass
	player = $Pass/Yui
	cat = $Pass/Kuro
	camera = $Pass/Yui/Camera
	ground = $Pass/Snow
	for y in RIDGE.size():
		for x in RIDGE[y].length():
			var at := Vector2i(x, y)
			var tile: String = RIDGE[y][x]
			ground.set_cell(at, 0, Vector2i(1 if hash(at) % 5 == 0 else 0, 0))
			if tile not in [".", "-"]:
				var atlas := Vector2i(TILES[tile], 0)
				if tile in ["#", "="]:
					# Keep both rows of a cliff face paired.
					var wall := at if tile == "#" else at + Vector2i.UP
					match absi(hash(wall)) % 5:
						0: atlas.y = 1
						1, 2: atlas += Vector2i(2, 1)
				$Pass/Rocks.set_cell(at, 0, atlas)
			if tile not in [".", "s", "p"]:
				blocked[at] = true
	_place_scenery(&"CaveEntrance", MOUTH, ARCH_REGION)
	_place_scenery(&"DenEntrance", DEN_MOUTH, ARCH_REGION)
	_build_cave()
	boss = $Pass/AlphaWolf
	boss_spawn = Vector2i(13, 5)
	alternate_spawn = Vector2i(9, 7)
	for i in PACK.size():
		var wolf: OverworldMonster = $Pass/Wolf if i == 0 else $Pass/Wolf.duplicate()
		if i > 0:
			wolf.name = "Wolf%d" % i
			map.add_child(wolf)
		wolf.position = _feet(PACK[i])
	spawn_rabbits(RABBITS)
	setup_encounters()
	arrive_from_wood()
	$HowlTimer.timeout.connect(_howl)


# Keep these multi-cell drawings intact even if the tileset is saved as single cells.
func _place_scenery(node_name: StringName, at: Vector2i, region: Rect2) -> void:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = preload("res://assets/overworld/whitewolf/terrain.png")
	sprite.material = $Pass/Rocks.material
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.position = _feet(at)
	sprite.offset.y = -region.size.y / 2
	map.add_child(sprite)


func _build_cave() -> void:
	var shadow := ColorRect.new()
	shadow.color = Color("182239")
	shadow.position = Vector2(CAVE - Vector2i(4, 1)) * 16
	shadow.size = Vector2(304, 192)
	shadow.z_index = -3
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(shadow)

	for y in ROOM.size():
		for x in ROOM[y].length():
			var tile: String = ROOM[y][x]
			var at := CAVE + Vector2i(x, y)
			if tile == ".":
				ground.set_cell(at, 0, Vector2i(6, 3 if hash(at) % 4 == 0 else 2))
			elif tile != " ":
				ground.set_cell(at, 0, CAVE_TILES[tile])
				blocked[at] = true
	_place_scenery(&"Skeleton", SKELETON, SKELETON_REGION)
	$Pass/Rocks.set_cell(BAG, 0, Vector2i(9, 2))
	blocked[SKELETON] = true
	blocked[BAG] = true


func _in_cave() -> bool:
	return cell.x >= CAVE.x


func place_party(yui_at: Vector2i, cat_at: Vector2i, trail: Array = []) -> void:
	super.place_party(yui_at, cat_at, trail)
	var inside := _in_cave()
	var center_x := int(ground.map_to_local(EXIT).x)
	var view := Vector2i(get_viewport_rect().size)
	camera.limit_left = center_x - view.x / 2 if inside else 0
	camera.limit_right = camera.limit_left + view.x if inside else 448
	camera.limit_bottom = view.y if inside else 512
	$Pass/Yui/Camera/Flurries.visible = not inside


func _advance_world(delta: float, player_before: Vector2) -> void:
	if not _in_cave():
		super._advance_world(delta, player_before)


func arrive_from_wood() -> void:
	facing = Vector2i.RIGHT
	cat_facing = facing
	place_party(Vector2i(3, 28), Vector2i(2, 28))


func _on_blocked(at: Vector2i) -> void:
	if at == MOUTH or at == EXIT:
		var entering := at == MOUTH
		facing = Vector2i.UP if entering else Vector2i.DOWN
		cat_facing = facing
		var arrival := EXIT + Vector2i.UP * 2 if entering else MOUTH + Vector2i.DOWN * 2
		place_party(arrival, arrival - facing)
		set_ambience(true)
	elif at == DEN_MOUTH:
		entered_den.emit()
	elif at.x < 0:
		returned_to_wood.emit()


func _inspect(at: Vector2i) -> void:
	if at == SKELETON or at == BAG:
		if not party.hidden_item_ready(party.last_bandage_day, party.replenish.mountain_skeleton):
			inspected.emit("The skel|e|ton’s bag is emp|ty.")
		elif party.add_item(&"bandage"):
			party.last_bandage_day = party.day
			inspected.emit("There’s a Ban|dage in the skel|e|ton’s bag. It’ll stop the bleed|ing.")
	elif at.y == 3 and at.x in [12, 13, 14]:
		inspected.emit("A wolf’s den. Look at the size of those paw prints!")
	else:
		_on_blocked(at)


func set_ambience(active: bool) -> void:
	if active and not _in_cave():
		$Wind.play()
		$HowlTimer.start(randf_range(5.0, 14.0))
	else:
		$Wind.stop()
		$Howl.stop()
		$HowlTimer.stop()


func _howl() -> void:
	$Howl.play()
	$HowlTimer.start(randf_range(16.0, 38.0))
