extends "res://game/story/field.gd"

signal room_changed(title: String)
signal inspected(text: String)
signal woke_up

const HALL := "Guild Hall"
const YUI := "Yui’s Room"
const STOICA := "Stoica’s Room"
const ROOMS := {
	YUI: preload("res://game/story/guild/yui_room.tscn"),
	STOICA: preload("res://game/story/guild/stoica_room.tscn"),
	HALL: preload("res://game/story/guild/hall.tscn"),
}
const DESCRIPTIONS := {
	"missions": "A lost hen, a miss|ing ring… and a re|ward for find|ing the hen’s own|er?",
	"reception": "The guest book says “Yu|i and Ku|ro.” Who drew the lit|tle paw print?",
	"rose_bed": "Ku|ro, how did you take up the whole bed?",
	"blue_bed": "There’s a book un|der the pil|low. Sleep stu|dy?",
	"hearth_0": "Warm paws, warm toes. We could stay here all day.",
}
var room: String
var layout: Node2D
var room_size: Vector2i
var objects: Dictionary[Vector2i, String] = {}
var wake: Tween


func _ready() -> void:
	player = $Yui
	cat = $Kuro


func _load_room(title: String) -> void:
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
	var furniture: TileMapLayer = layout.get_node("Furniture")
	# Multi-cell furniture is anchored at its bottom right. Block its entire footprint.
	for anchor in furniture.get_used_cells():
		var source := furniture.tile_set.get_source(furniture.get_cell_source_id(anchor)) as TileSetAtlasSource
		var size := source.get_tile_size_in_atlas(furniture.get_cell_atlas_coords(anchor))
		var key: String = furniture.get_cell_tile_data(anchor).get_custom_data("name")
		for x in size.x:
			for y in size.y:
				var at := anchor - Vector2i(x, y)
				blocked[at] = true
				objects[at] = key


func can_enter(at: Vector2i) -> bool:
	var floor_area := Rect2i(Vector2i(1, 2), room_size - Vector2i(2, 3))
	return floor_area.has_point(at) and super.can_enter(at)


func _arrive(title: String, at: Vector2i, follower: Vector2i, direction: Vector2i) -> void:
	_load_room(title)
	facing = direction
	cat_facing = at - follower
	place_party(at, follower)
	room_changed.emit(title)


func _on_blocked(at: Vector2i) -> void:
	var key: String = objects.get(at, "")
	if key == "staircase" and facing == Vector2i.UP:
		_arrive(YUI if at.x < room_size.x / 2 else STOICA, Vector2i(6, 7), Vector2i(7, 7), Vector2i.UP)
	elif at.y == room_size.y - 1:
		var tile := ground.get_cell_tile_data(at)
		if not tile or not tile.get_custom_data("name").begins_with("exit"):
			return
		match room:
			YUI:
				_arrive(HALL, Vector2i(2, 4), Vector2i(1, 4), Vector2i.DOWN)
			STOICA:
				_arrive(HALL, Vector2i(13, 4), Vector2i(14, 4), Vector2i.DOWN)
			HALL:
				inspected.emit("I should thank who|ev|er brought us here be|fore we go.")
	elif key == "books":
		if room == YUI:
			inspected.emit("A whole shelf of mag|i|cal girl man|ga!")
		else:
			inspected.emit("These books are in al|pha|bet|i|cal or|der. By spell.")
	elif DESCRIPTIONS.has(key):
		inspected.emit(DESCRIPTIONS[key])


func start(saved: Dictionary) -> void:
	var title: String = saved.get("room", YUI)
	_load_room(title if title in ROOMS else YUI)
	var at: Vector2i = saved.get("cell", Vector2i.ZERO)
	var follower: Vector2i = saved.get("cat", Vector2i.ZERO)
	if can_enter(at) and can_enter(follower) and FACING.has(at - follower):
		if FACING.has(saved.get("facing")):
			facing = saved.facing
		cat_facing = saved.cat_facing if FACING.has(saved.get("cat_facing")) else at - follower
		place_party(at, follower)
		room_changed.emit(room)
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
		"room": room, "cell": cell, "cat": cat_cell,
		"facing": facing, "cat_facing": cat_facing,
	}
