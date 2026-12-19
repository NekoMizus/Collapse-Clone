extends "res://game/story/field.gd"

signal room_changed(title: String)
signal inspected(text: String)
signal manga_offered
signal talked_to_stoica
signal talked_to_master
signal woke_up
signal changed
signal board_read
signal exited

const HALL := "Guild Hall"
const HALLWAY := "Upstairs Hall"
const YUI := "Yui’s Room"
const STOICA := "Stoica’s Room"
const ROOMS := {
	HALLWAY: preload("res://game/story/guild/hallway.tscn"),
	YUI: preload("res://game/story/guild/yui_room.tscn"),
	STOICA: preload("res://game/story/guild/stoica_room.tscn"),
	HALL: preload("res://game/story/guild/hall.tscn"),
}
# Leftmost cell in each two-cell doorway and the matching bedroom mat.
const DOORS := {YUI: Vector2i(4, 2), STOICA: Vector2i(10, 2)}
const BEDROOM_EXIT := Vector2i(6, 8)
const HIDDEN_STOOL := Vector2i(2, 8)
const OPEN := Vector2i(4, 0)
const CLOSED := Vector2i(8, 0)
const SHUTTER_OPEN := preload("res://assets/audio/shutter_open.wav")
const SHUTTER_CLOSE := preload("res://assets/audio/shutter_close.wav")
const LIGHTS := {
	"hearth_0": [Vector2i(2, 8), Vector2i(0, 8)],
	"lantern_lit": [Vector2i(8, 2), Vector2i(9, 2)],
	"cup_lit": [Vector2i(10, 2), Vector2i(11, 2)],
}
const WALL_OBJECTS := [
	"bow_door", "moon_door", "shutters_open", "shutters_closed", "wall_banner",
	"threshold_left", "threshold_right", "passage_left", "passage_right",
]
const DESCRIPTIONS := {
	"reception": "My first en|try in the guild guest book! Ku|ro signed it with a paw print.",
	"rose_bed": "Ku|ro, how did you take up the whole bed?",
	"blue_bed": "There’s a book un|der the pil|low. Sleep stu|dy?",
	"barrel": "It smells like ap|ples. Ku|ro, get your head out of there!",
	"crate": "Some|one stamped “Frag|ile” on the bot|tom. Oops.",
	"firewood": "One log has a lit|tle heart carved in the end. Let’s save that one.",
	"irons": "A pok|er, a shov|el… and a brush full of soot.",
	"fern": "Look, a new leaf! It’s still all curled up.",
	"banner_posts": "Two swords and no wand? I’ll have to fix that.",
	"wall_banner": "Crossed swords. I saw that crest on the guest book.",
	"table": "These lit|tle scratch|es look a lot like claw marks.",
	"bread": "Still warm! I won|der who baked it.",
	"mug": "It’s full of milk. Well, half full now. Right, Ku|ro?",
	"wand": "A star wand! In the name of jus|tice… oh, it’s a pen.",
	"volumes": "Vol|ume twelve?! I’ve on|ly read up to ten!",
	"scroll": "A spell to find lost books. Now that’s use|ful.",
	"ledger": "This whole page is just one spell!",
	"ink": "There’s a tiny paw print in the ink.",
	"stool": "My feet don’t quite reach the floor.",
}
const Resident := preload("res://game/story/guild/resident.gd")
@onready var resident: Resident = $Resident
var room: String
var layout: Node2D
var room_size: Vector2i
var objects: Dictionary[Vector2i, String] = {}
var anchors: Dictionary[Vector2i, Vector2i] = {}
var swinging: Dictionary[Vector2i, Tween] = {}

# Store the selected state per room and tile, independent of animation frames.
var fixtures: Dictionary = {}
var lights: Dictionary[Vector2i, String] = {}
var stool_searched := false
var wake: Tween


func _ready() -> void:
	player = $Yui
	cat = $Kuro


func _load_room(title: String) -> void:
	resident.hide()
	$Shutter.stop()
	if layout:
		layout.free()
	room = title
	layout = ROOMS[room].instantiate()
	add_child(layout)
	move_child(layout, 0)
	ground = layout.get_node("Floor")
	# Walls are anchored on row 1 and extend up to row 0.
	room_size = ground.get_used_rect().end
	position = (get_viewport_rect().size - Vector2(room_size * ground.tile_set.tile_size)) / 2
	held.clear()
	blocked.clear()
	objects.clear()
	anchors.clear()
	swinging.clear()
	lights.clear()
	var furniture: TileMapLayer = layout.get_node("Furniture")
	_index_layer(ground, false)
	_index_layer(furniture, true)
	var details: TileMapLayer = layout.get_node("Details")
	for at in details.get_used_cells():
		var key: String = details.get_cell_tile_data(at).get_custom_data("name")
		if key in LIGHTS:
			lights[at] = key
	for anchor: Vector2i in fixtures.get(room, {}):
		var enabled: bool = fixtures[room][anchor]
		if objects.get(anchor) in ["shutters_open", "shutters_closed"]:
			ground.set_cell(anchor, 0, OPEN if enabled else CLOSED)
		elif lights.has(anchor) or objects.get(anchor) == "hearth_0":
			_set_light(anchor, enabled)
	_sync_hearth()


func _sync_hearth() -> void:
	var furniture: TileMapLayer = layout.get_node("Furniture")
	var lit := furniture.get_used_cells_by_id(0, LIGHTS.hearth_0[0])
	if lit.is_empty():
		$Fireplace.fade_out()
	else:
		# Center the sound between the two cells at the base of the hearth.
		$Fireplace.fade_in_at(_feet(lit[0]) - Vector2(8, 0), player)


# Index the full footprint of each object. TileMap anchors are at the bottom right.
func _index_layer(layer: TileMapLayer, solid: bool) -> void:
	for anchor in layer.get_used_cells():
		var key: String = layer.get_cell_tile_data(anchor).get_custom_data("name")
		if not solid and key not in WALL_OBJECTS:
			continue
		var source := layer.tile_set.get_source(layer.get_cell_source_id(anchor)) as TileSetAtlasSource
		var size := source.get_tile_size_in_atlas(layer.get_cell_atlas_coords(anchor))
		for x in size.x:
			for y in size.y:
				var at := anchor - Vector2i(x, y)
				objects[at] = key
				anchors[at] = anchor
				if solid and key != "stool" and not key.begins_with("chair_"):
					blocked[at] = true


func can_enter(at: Vector2i) -> bool:
	var floor_area := Rect2i(Vector2i(1, 2), room_size - Vector2i(2, 2))
	return floor_area.has_point(at) and super.can_enter(at) and not resident.occupies(at)


func _advance_world(delta: float, _player_before: Vector2) -> void:
	resident.advance(delta, self)


func _populate_room() -> void:
	if room == HALL:
		resident.spawn(self, true)
	elif room == STOICA and not party.skills_for(StoryParty.Character.STOICA):
		resident.spawn(self, false)
	room_changed.emit(room)


func recruit_stoica() -> void:
	resident.hide()
	party.unlock(StoryParty.Character.STOICA)
	changed.emit()


func _arrive(title: String, at: Vector2i, follower: Vector2i, direction: Vector2i) -> void:
	_load_room(title)
	facing = direction
	cat_facing = at - follower
	place_party(at, follower)
	_populate_room()


func _on_blocked(at: Vector2i) -> void:
	var key: String = objects.get(at, "")
	if key == "staircase" and facing == Vector2i.UP:
		_arrive(HALLWAY, cell, _cat_at_stairs(at), Vector2i.UP)
	elif key == "stairwell" and facing == Vector2i.DOWN:
		_arrive(HALL, cell, _cat_at_stairs(at), Vector2i.DOWN)
	elif facing == Vector2i.DOWN and cell.y == room_size.y - 1 and _is_threshold(cell):
		if room == HALL:
			_leave_hall()
		elif DOORS.has(room):
			_cross_door(HALLWAY, DOORS[room], cell - BEDROOM_EXIT, Vector2i.DOWN)


func _cross_door(title: String, target: Vector2i, lane: Vector2i, direction: Vector2i) -> void:
	_arrive(title, target + lane, target + Vector2i.RIGHT - lane, direction)


func _cat_at_stairs(at: Vector2i) -> Vector2i:
	# Both floors share the same two-tile landing. Put Kuro in the other lane.
	return cell + (Vector2i.LEFT if anchors[at].x == cell.x else Vector2i.RIGHT)


func _is_threshold(at: Vector2i) -> bool:
	return objects.get(at, "") in ["threshold_left", "threshold_right"]


func _inspect(at: Vector2i) -> void:
	if resident.occupies(at):
		resident.face_party(at, self)
		if room == STOICA:
			talked_to_stoica.emit()
		else:
			talked_to_master.emit()
		return
	if room == HALL and not stool_searched and (cell == HIDDEN_STOOL or at == HIDDEN_STOOL):
		if party.add_item(&"gelatin"):
			stool_searched = true
			changed.emit()
			inspected.emit("Ku|ro! There’s a pack|et of Gel|a|tin un|der this stool!")
		return
	var key: String = objects.get(at, "")
	if at.y == 1 and lights.has(at + Vector2i.UP):
		_toggle_light(at + Vector2i.UP)
	elif lights.has(at):
		_toggle_light(at)
	elif key in ["bow_door", "moon_door"]:
		var bedroom := YUI if key == "bow_door" else STOICA
		_cross_door(bedroom, BEDROOM_EXIT, cell - DOORS[bedroom], Vector2i.UP)
	elif key in ["shutters_open", "shutters_closed"]:
		_toggle_window(anchors[at])
	elif key == "hearth_0":
		_toggle_light(anchors[at])
	elif key == "books":
		if room == YUI:
			if party.item_count(&"magical_girl_manga") == 0:
				manga_offered.emit()
			else:
				inspected.emit("My mag|i|cal girl man|ga. Vol|ume sev|en’s in my bag!")
		else:
			inspected.emit("These books are in al|pha|bet|i|cal or|der. By spell.")
	elif key == "table":
		var top := Vector2i(at.x, anchors[at].y - 1)
		if lights.has(top):
			_toggle_light(top)
			return
		var prop := layout.get_node("Details").get_cell_tile_data(top) as TileData
		var name_on_table: String = prop.get_custom_data("name") if prop else "table"
		inspected.emit(DESCRIPTIONS.get(name_on_table, DESCRIPTIONS.table))
	elif key.begins_with("passage_"):
		inspected.emit("An|oth|er cor|ri|dor… Let’s leave that one for lat|er.")
	elif room == HALL and (_is_threshold(at) or (_is_threshold(cell) and facing == Vector2i.DOWN)):
		_leave_hall()
	elif key == "missions":
		board_read.emit()
	elif DESCRIPTIONS.has(key):
		inspected.emit(DESCRIPTIONS[key])


func _toggle_window(anchor: Vector2i) -> void:
	if swinging.has(anchor):
		return
	var opening := ground.get_cell_atlas_coords(anchor) == CLOSED
	$Shutter.stream = SHUTTER_OPEN if opening else SHUTTER_CLOSE
	$Shutter.play()
	_set_fixture(anchor, opening)
	var animation := layout.create_tween()
	swinging[anchor] = animation
	for x in ([8, 6, 4] if opening else [4, 6, 8]):
		animation.tween_callback(ground.set_cell.bind(anchor, 2, Vector2i(x, 0)))
		animation.tween_interval(0.085)
	animation.tween_callback(ground.set_cell.bind(anchor, 0, OPEN if opening else CLOSED))
	animation.tween_callback(func(): swinging.erase(anchor))


func _toggle_light(anchor: Vector2i) -> void:
	var enabled: bool = not fixtures.get(room, {}).get(anchor, true)
	_set_light(anchor, enabled)
	if objects.get(anchor) == "hearth_0":
		_sync_hearth()
	_set_fixture(anchor, enabled)


func _set_light(anchor: Vector2i, enabled: bool) -> void:
	var layer: TileMapLayer = layout.get_node("Details" if lights.has(anchor) else "Furniture")
	var key: String = lights.get(anchor, "hearth_0")
	layer.set_cell(anchor, 0, LIGHTS[key][0 if enabled else 1])


func _set_fixture(anchor: Vector2i, enabled: bool) -> void:
	if not fixtures.has(room):
		fixtures[room] = {}
	fixtures[room][anchor] = enabled
	changed.emit()


func start(saved: Dictionary) -> void:
	fixtures = saved.get("fixtures", {}).duplicate(true)
	stool_searched = saved.get("stool_searched", false)
	var title: String = saved.get("room", YUI)
	_load_room(title if title in ROOMS else YUI)
	var at: Vector2i = saved.get("cell", Vector2i.ZERO)
	var follower: Vector2i = saved.get("cat", Vector2i.ZERO)
	# Older saves can place either character under the new hearth accessories.
	if objects.get(at) in ["firewood", "irons"] or objects.get(follower) in ["firewood", "irons"]:
		at = Vector2i(7, 4)
		follower = Vector2i(8, 4)
	if can_enter(at) and can_enter(follower) and FACING.has(at - follower):
		if FACING.has(saved.get("facing")):
			facing = saved.facing
		cat_facing = saved.cat_facing if FACING.has(saved.get("cat_facing")) else at - follower
		place_party(at, follower, saved.get("followers", []))
		_populate_room()
		return
	if room != YUI:
		_load_room(YUI)
	_wake_up()


func _wake_up() -> void:
	# Keep the checkpoint at the start of the scene until Yui lands beside the bed.
	place_party(Vector2i(3, 3), Vector2i(3, 4))
	player.position = _feet(Vector2i(2, 2)) + Vector2(0, 2)
	cat.play(&"idle_left")
	$Quilt.show()
	modulate = Color.BLACK
	wake = create_tween()
	wake.tween_property(self, "modulate", Color.WHITE, 0.85)
	wake.tween_callback($Meow.play)
	wake.tween_callback(cat.play.bind(&"idle_up"))
	wake.tween_interval(0.38)
	wake.tween_property(player, "position:y", player.position.y - 3, 0.16)
	wake.tween_callback(player.play.bind(&"idle_right"))
	wake.tween_interval(0.42)
	wake.tween_callback($Quilt.hide)
	wake.tween_property(player, "position", _feet(cell) - Vector2(4, 20), 0.14)
	wake.tween_property(player, "position", _feet(cell), 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	wake.tween_callback(_pose.bind(false))
	wake.tween_callback(woke_up.emit)


func snapshot() -> Dictionary:
	return {
		"fixtures": fixtures.duplicate(true), "stool_searched": stool_searched,
		"room": room, "cell": cell, "cat": cat_cell,
		"facing": facing, "cat_facing": cat_facing, "followers": follower_cells(),
	}

func _leave_hall() -> void:
	if party.skills_for(StoryParty.Character.STOICA):
		exited.emit()
	else:
		inspected.emit("I prom|ised Sto|i|ca we’d pick our first job to|geth|er.")


func return_to_hall() -> void:
	_arrive(HALL, Vector2i(7, 9), Vector2i(8, 9), Vector2i.UP)
