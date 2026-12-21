extends "res://game/story/overworld/encounter_field.gd"

signal returned_to_wood
signal entered_den
signal inspected(text: String)

const MOUTH := Vector2i(15, 10)
const DEN_MOUTH := Vector2i(9, 24)
# Keep the room outside the pass camera limits so saves use ordinary field coordinates.
const CAVE := Vector2i(38, 1)
const EXIT := CAVE + Vector2i(5, 7)
const SKELETON := CAVE + Vector2i(6, 2)
const BAG := SKELETON + Vector2i.RIGHT


func _ready() -> void:
	map = $Pass
	player = $Pass/Yui
	cat = $Pass/Kuro
	camera = $Pass/Yui/Camera
	ground = $Pass/Snow
	_block_tiles($Pass/Rocks)
	_block_tiles($Pass/CaveWalls)
	# The arches and the summit den cover three columns and both rows of the cliff.
	for entrance in [MOUTH, DEN_MOUTH, Vector2i(13, 3)]:
		for dx in range(-1, 2):
			blocked[entrance + Vector2i(dx, 0)] = true
			blocked[entrance + Vector2i(dx, -1)] = true
	blocked[SKELETON] = true
	boss = $Pass/AlphaWolf
	boss_spawn = ground.local_to_map(boss.position - Vector2(0, 8))
	alternate_spawn = Vector2i(9, 7)
	setup_encounters()
	arrive_from_wood()
	$HowlTimer.timeout.connect(_howl)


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
