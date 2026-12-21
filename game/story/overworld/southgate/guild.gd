extends "res://game/story/overworld/field.gd"

signal room_changed(title: String)
signal inspected(text: String)
signal manga_offered
signal talked_to_stoica
signal invite_requested(character: int)
signal bed_used
signal bench_used
signal visitor_met(role: String, text: String, portrait: Texture2D)
signal talked_to_host
signal talked_to_master
signal woke_up
signal changed
signal board_read
signal exited

const HALL := "Guild Hall"
const HALLWAY := "Upstairs Hall"
const YUI := "Yui’s Room"
const STOICA := "Stoica’s Room"
const PATRICIA := "Patricia’s Room"
const BOMB_CRATE := Vector2i(14, 7)
const BENCH := Vector2i(10, 3)
const VISITORS := {
	Vector2i(1, 5): ["SCOUT", preload("res://assets/overworld/southgate/scout.png"),
		"I found a hen’s nest in my pack. I’ve been car|ry|ing her eggs all day!"],
	Vector2i(3, 5): ["KNIGHT", preload("res://assets/overworld/southgate/knight.png"),
		"My first slime ate my boot. The sec|ond one gave it back."],
	Vector2i(12, 3): ["TRADER", preload("res://assets/overworld/southgate/trader.png"),
		"Put goods on the bench be|side me. I’ll leave your coins while you sleep."],
	Vector2i(13, 5): ["BAKER", preload("res://assets/overworld/southgate/baker.png"),
		"Bring Gel|a|tin to my bak|er|y by the wiz|ard’s tow|er. Look for the loaf!"],
}
const HOLT_HOUSE := "Holt’s House"
const BAKERY := "Bakery"
const BLACKSMITH := "Blacksmith"
const APOTHECARY := "Apothecary"
const NORA_HOUSE := "Nora’s House"
const BEN_HOUSE := "Ben’s House"
const IRIS_HOUSE := "Iris’s House"
# Each Southgate interior has a named Sprite2D for its host.
const TOWN_ROOMS := {
	HOLT_HOUSE: "Holt", BAKERY: "Baker", BLACKSMITH: "Flint",
	NORA_HOUSE: "Nora", APOTHECARY: "Ivy", BEN_HOUSE: "Ben", IRIS_HOUSE: "Iris",
}
const ROOMS := {
	BAKERY: preload("res://game/story/overworld/southgate/bakery.tscn"),
	BLACKSMITH: preload("res://game/story/overworld/southgate/blacksmith.tscn"),
	APOTHECARY: preload("res://game/story/overworld/southgate/apothecary.tscn"),
	HOLT_HOUSE: preload("res://game/story/overworld/southgate/holt_house.tscn"),
	NORA_HOUSE: preload("res://game/story/overworld/southgate/nora_house.tscn"),
	BEN_HOUSE: preload("res://game/story/overworld/southgate/ben_house.tscn"),
	IRIS_HOUSE: preload("res://game/story/overworld/southgate/iris_house.tscn"),
	PATRICIA: preload("res://game/story/overworld/southgate/patricia_room.tscn"),
	HALLWAY: preload("res://game/story/overworld/southgate/hallway.tscn"),
	YUI: preload("res://game/story/overworld/southgate/yui_room.tscn"),
	STOICA: preload("res://game/story/overworld/southgate/stoica_room.tscn"),
	HALL: preload("res://game/story/overworld/southgate/hall.tscn"),
}
# Leftmost cell in each two-cell doorway and the matching bedroom mat.
const DOORS := {PATRICIA: Vector2i(2, 2), YUI: Vector2i(7, 2), STOICA: Vector2i(12, 2)}
const BEDROOM_EXIT := Vector2i(6, 8)
const HIDDEN_STOOL := Vector2i(2, 8)
const OPEN := Vector2i(4, 0)
const CLOSED := Vector2i(8, 0)
const SHUTTER_OPEN := preload("res://assets/audio/world/shutter_open.wav")
const SHUTTER_CLOSE := preload("res://assets/audio/world/shutter_close.wav")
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
const Resident := preload("res://game/story/overworld/southgate/resident.gd")
@onready var resident: Resident = $Resident
var market_open := false
var visitors: Dictionary[Vector2i, Sprite2D] = {}
var goods: Sprite2D
var room: String
var layout: Node2D
var host: Sprite2D
var room_size: Vector2i
var objects: Dictionary[Vector2i, String] = {}
var anchors: Dictionary[Vector2i, Vector2i] = {}
var swinging: Dictionary[Vector2i, Tween] = {}

# Store the selected state per room and tile, independent of animation frames.
var fixtures: Dictionary = {}
var lights: Dictionary[Vector2i, String] = {}
var last_stool_day := 0
var wake: Tween


func _ready() -> void:
	player = $Yui
	cat = $Kuro


func _load_room(title: String) -> void:
	resident.hide()
	visitors.clear()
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
	if room == HALL:
		_set_up_bench()
	host = layout.get_node(TOWN_ROOMS[room]) if room in TOWN_ROOMS else null
	if host:
		var at := ground.local_to_map(host.position)
		blocked[at] = true
		objects[at] = "host"
	_sync_hearth()


func _set_up_bench() -> void:
	var bench := Sprite2D.new()
	bench.texture = preload("res://assets/overworld/southgate/display_bench.png")
	bench.position = _feet(BENCH) + Vector2(8, -8)
	layout.add_child(bench)
	for at in [BENCH, BENCH + Vector2i.RIGHT]:
		blocked[at] = true
		objects[at] = "display_bench"
	goods = Sprite2D.new()
	goods.position = Vector2(-4, -5)
	bench.add_child(goods)
	refresh_bench()


func refresh_bench() -> void:
	goods.visible = not party.display.is_empty()
	if goods.visible:
		goods.texture = party.ITEM_DATABASE[party.display.keys()[0]].icon
		goods.scale = Vector2.ONE * (12.0 / goods.texture.get_width())


func _welcome_visitors() -> void:
	for at: Vector2i in VISITORS:
		if party_occupies(at) or not can_enter(at):
			continue
		var guest := Sprite2D.new()
		guest.texture = VISITORS[at][1]
		guest.position = _feet(at) - Vector2(0, 8)
		layout.add_child(guest)
		visitors[at] = guest
		blocked[at] = true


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
		if market_open:
			_welcome_visitors()
		resident.spawn(self, Resident.MASTER)
	elif room == STOICA and not party.is_active(StoryParty.Character.STOICA):
		resident.spawn(self, COMPANIONS[StoryParty.Character.STOICA])
	elif room == PATRICIA and not party.is_active(StoryParty.Character.PATRICIA):
		resident.spawn(self, COMPANIONS[StoryParty.Character.PATRICIA])
	room_changed.emit(room)


func invite(character: int) -> void:
	if resident.sprite_frames == COMPANIONS[character]:
		resident.hide()
	party.invite(character)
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
		elif room in TOWN_ROOMS:
			exited.emit()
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
	if visitors.has(at):
		var guest: Array = VISITORS[at]
		visitor_met.emit(guest[0], guest[2], guest[1])
		return
	if resident.occupies(at):
		resident.face_party(at, self)
		if room == PATRICIA:
			invite_requested.emit(StoryParty.Character.PATRICIA)
		elif room == STOICA:
			if party.skills_for(StoryParty.Character.STOICA):
				invite_requested.emit(StoryParty.Character.STOICA)
			else:
				talked_to_stoica.emit()
		else:
			talked_to_master.emit()
		return
	if room == HALL and (cell == HIDDEN_STOOL or at == HIDDEN_STOOL) \
			and party.hidden_item_ready(last_stool_day, party.replenish.guild_stool):
		if party.add_item(&"gelatin"):
			last_stool_day = party.day
			changed.emit()
			inspected.emit("Ku|ro! There’s a pack|et of Gel|a|tin un|der this stool!")
		return
	var key: String = objects.get(at, "")
	if room == HALL and key == "crate" and at == BOMB_CRATE:
		if party.crate_empty:
			if party.replenish.guild_crate == 1:
				inspected.emit("Just straw. Let’s check a|gain to|mor|row!")
			else:
				inspected.emit("Just straw. Noth|ing else in here.")
		elif party.collect_crate_bomb():
			changed.emit()
			inspected.emit("Ku|ro, look! A %s! In|to the bag it goes." % StoryParty.ITEM_DATABASE[party.crate_bomb].display_name)
		else:
			inspected.emit("My bag’s full. I’ll come back for it.")
	elif key == "host" or (room in [BAKERY, APOTHECARY, BLACKSMITH] and key == "reception"):
		talked_to_host.emit()
	elif room == BLACKSMITH and key == "table":
		inspected.emit("The scales are sewn on one by one. Ku|ro, don’t pull that thread!")
	elif room == BLACKSMITH and key == "barrel":
		inspected.emit("A bar|rel of wa|ter for cool|ing blades. I can see my face in it!")
	elif room == APOTHECARY and key == "barrel":
		inspected.emit("Mint and hon|ey! I could smell them all the way out in the street.")
	elif room == BAKERY and key == "table":
		inspected.emit("The bread smells great. Why’s it tick|ing?")
	elif room in TOWN_ROOMS and (_is_threshold(at) or (_is_threshold(cell) and facing == Vector2i.DOWN)):
		exited.emit()
	elif room == HOLT_HOUSE and key == "firewood":
		inspected.emit("These logs are stuck to|geth|er. Is that sap or slime?")
	elif at.y == 1 and lights.has(at + Vector2i.UP):
		_toggle_light(at + Vector2i.UP)
	elif lights.has(at):
		_toggle_light(at)
	elif key in ["bow_door", "moon_door"]:
		var left: Vector2i = anchors[at] + Vector2i(-1, 1)
		var bedroom: String = DOORS.find_key(left)
		if bedroom == PATRICIA and not party.skills_for(StoryParty.Character.PATRICIA):
			inspected.emit("A crown! No name on the door yet, though. It’s locked.")
		else:
			_cross_door(bedroom, BEDROOM_EXIT, cell - left, Vector2i.UP)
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
		elif room == PATRICIA:
			inspected.emit("“House|hold Ac|counts.” The pages are still stuck to|geth|er.")
		elif room == BEN_HOUSE:
			inspected.emit("A pressed leaf marks the page. It’s shaped like a heart!")
		elif room == IRIS_HOUSE:
			inspected.emit("“Trees of Al|der|fall.” There’s a leaf tucked in be|side each pic|ture.")
		else:
			inspected.emit("These books are in al|pha|bet|i|cal or|der. By spell.")
	elif room == IRIS_HOUSE and key == "table":
		inspected.emit("Two tiny hand|prints in the al|bum. “Ben, age six. I|ris, age six.”")
	elif key == "table":
		var top := Vector2i(at.x, anchors[at].y - 1)
		if lights.has(top):
			_toggle_light(top)
			return
		var prop := layout.get_node("Details").get_cell_tile_data(top) as TileData
		var name_on_table: String = prop.get_custom_data("name") if prop else "table"
		if room == APOTHECARY and name_on_table in ["ledger", "ink"]:
			inspected.emit("I|vy’s notes say to stir un|til the stars come out. In the sky or in the bot|tle?")
		elif room == APOTHECARY:
			inspected.emit("The pur|ple one’s full of tiny stars! How did she get them in there?")
		else:
			inspected.emit(DESCRIPTIONS.get(name_on_table, DESCRIPTIONS.table))
	elif key == "crate" and room == PATRICIA:
		inspected.emit("An en|tire crate of silk rib|bons! And this one’s marked “Sam|ples.”")
	elif key == "rose_bed" and room == PATRICIA:
		inspected.emit("There’s a whole row of rib|bons tucked un|der the pil|low!")
	elif key == "rose_bed" and room == YUI:
		bed_used.emit()
	elif key == "rose_bed" and room == NORA_HOUSE:
		inspected.emit("Lit|tle green leaves are stitched all a|long the hem.")
	elif key == "rose_bed" and room == IRIS_HOUSE:
		inspected.emit("The pil|low smells like the flow|ers out front.")
	elif key == "display_bench":
		bench_used.emit()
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
	# The center window and the outer two lanterns used to hang where doors are now.
	var hall: Dictionary = fixtures.get(HALLWAY, {})
	var moved := {Vector2i(8, 1): Vector2i(5, 1), Vector2i(3, 0): Vector2i(1, 0), Vector2i(12, 0): Vector2i(14, 0)}
	for old in moved:
		if hall.has(old):
			hall[moved[old]] = hall[old]
			hall.erase(old)
	last_stool_day = party.pickup_day(saved, "last_stool_day", "stool_searched")
	var title: String = saved.get("room", YUI)
	_load_room(title if title in ROOMS else YUI)
	var at: Vector2i = saved.get("cell", Vector2i.ZERO)
	var follower: Vector2i = saved.get("cat", Vector2i.ZERO)
	# Older saves may put Yui or Kuro under the bench or hearth accessories.
	if room == HALL and (blocked.has(at) or blocked.has(follower)):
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


func sleep() -> void:
	exploring = false
	var dusk := create_tween()
	dusk.tween_property(self, "modulate", Color.BLACK, 0.5)
	dusk.tween_callback(_wake_up)


func _wake_up() -> void:
	# Keep the checkpoint at the start of the scene until Yui lands beside the bed.
	facing = Vector2i.RIGHT
	cat_facing = Vector2i.UP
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
		"fixtures": fixtures.duplicate(true), "last_stool_day": last_stool_day,
		"room": room, "cell": cell, "cat": cat_cell,
		"facing": facing, "cat_facing": cat_facing, "followers": follower_cells(),
	}

func _leave_hall() -> void:
	if party.skills_for(StoryParty.Character.STOICA):
		exited.emit()
	else:
		inspected.emit("I prom|ised Sto|i|ca we’d pick our first job to|geth|er.")


func visit_house(title: String) -> void:
	_arrive(title, BEDROOM_EXIT, BEDROOM_EXIT + Vector2i.RIGHT, Vector2i.UP)


func return_to_hall() -> void:
	_arrive(HALL, Vector2i(7, 9), Vector2i(8, 9), Vector2i.UP)
