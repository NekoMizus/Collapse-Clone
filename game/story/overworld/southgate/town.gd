extends "res://game/story/overworld/field.gd"

signal talked_to_bram
signal townsperson_met(speaker: String, text: String, portrait: Texture2D)
signal entered_guild
signal entered_house(title: String)
signal left_kingdom
signal inspected(text: String)

const SIZE := Vector2i(74, 58)
const GUILD := Vector2i(36, 20)
const HOLT_HOUSE := Vector2i(19, 36)
const BAKERY := Vector2i(6, 29)
const BLACKSMITH := Vector2i(6, 18)
const NORA_HOUSE := Vector2i(66, 29)
const APOTHECARY := Vector2i(67, 18)
const BARREL := APOTHECARY + Vector2i(2, 1)
const BEN_HOUSE := Vector2i(7, 9)
const IRIS_HOUSE := Vector2i(13, 9)
const Guild := preload("res://game/story/overworld/southgate/guild.gd")
const HOUSES := {
	HOLT_HOUSE: Guild.HOLT_HOUSE,
	BAKERY: Guild.BAKERY,
	BLACKSMITH: Guild.BLACKSMITH,
	NORA_HOUSE: Guild.NORA_HOUSE,
	APOTHECARY: Guild.APOTHECARY,
	BEN_HOUSE: Guild.BEN_HOUSE,
	IRIS_HOUSE: Guild.IRIS_HOUSE,
}
const GATE := 36 # Left lane of both portcullises.
const FROM_WOOD := Vector2i(GATE, SIZE.y - 4)
const SIDE_ROAD := 20
const WEST_ROAD := "West road. Let’s stay in South|gate, Ku|ro. The forge is just up here."
const EAST_ROAD := "East road. The oth|er towns can wait. Our Guild is back a|cross the bridge."
const BRAM_HOME := Vector2i(32, 25)
const BRAM_RADIUS := 3
const BRAM_STEP := 0.32
const POPPY := NORA_HOUSE + Vector2i(-2, 3)
const THEO := NORA_HOUSE + Vector2i(0, 3)
const MILO := NORA_HOUSE + Vector2i(2, 3)
const FAMILY := {
	POPPY: {"name": "POPPY", "portrait": preload("res://assets/overworld/southgate/poppy.png"),
		"line": "A lit|tle low|er, Mi|lo! I want Dad to think he’s got a chance."},
	THEO: {"name": "THEO", "portrait": preload("res://assets/overworld/southgate/theo.png"),
		"line": "My wife No|ra thinks I’m let|ting the kids win. I haven’t touched that ball since lunch!"},
	MILO: {"name": "MILO", "portrait": preload("res://assets/overworld/southgate/milo.png"),
		"line": "High|er, Pop|py! Dad’s got his tall boots on!"},
}
const PASS_SECONDS := 1.4
const SPARRING := preload("res://assets/overworld/southgate/sparring.tres")
const PITCH := Vector2i(4, 39)
const DRILL := {
	# Red flag
	PITCH + Vector2i(1, 4): {"pose": "red_flag"},
	PITCH + Vector2i(3, 5): {"pose": "red_knight", "name": "PIP", "line": "I can hold off one of you! Wait, where’s your mage?"},
	PITCH + Vector2i(4, 5): {"pose": "blue_scout", "name": "KIT", "line": "Keep your eyes on me, Pip. That’s it…"},
	PITCH + Vector2i(6, 2): {"pose": "blue_mage", "name": "NELL", "line": "Shh! One more step and that red flag’s mine."},
	# Midfield
	PITCH + Vector2i(3, 3): {"pose": "red_knight", "name": "BRYN", "line": "Ha! Got you right on the el|bow!"},
	PITCH + Vector2i(4, 3): {"pose": "blue_knight", "name": "OTIS", "line": "That was my sleeve! Cloth doesn’t count!"},
	PITCH + Vector2i(10, 6): {"pose": "red_scout", "name": "TESS", "line": "Bet I can slip past you on the left."},
	PITCH + Vector2i(11, 6): {"pose": "blue_scout", "name": "FINN", "line": "My left or your— Hey! Get back here!"},
	# Blue flag
	PITCH + Vector2i(15, 4): {"pose": "blue_flag"},
	PITCH + Vector2i(12, 2): {"pose": "blue_knight", "name": "GUS", "line": "Two on one? Good thing I brought both fists!"},
	PITCH + Vector2i(6, 6): {"pose": "red_scout", "name": "ROOK", "line": "I’ll keep him bus|y! Go, Bea, go!"},
	PITCH + Vector2i(13, 6): {"pose": "red_mage", "name": "BEA", "line": "I could just float the flag o|ver here… Is that cheat|ing?"},
}
const LANDMARKS := {
	BLACKSMITH + Vector2i(-1, 1): "The black|smith’s forge. I can feel the heat from here!",
	Vector2i(2, 19): WEST_ROAD,
	Vector2i(71, 19): EAST_ROAD,
	Vector2i(39, 41): "North to the Guild. South to Al|der|fall Wood. West to the train|ing grounds. East to the farm.",
	Vector2i(59, 9): "A note on the door says “Gone to mar|ket.”",
	Vector2i(66, 9): "I hear some|one prac|tic|ing scales. Let’s leave them to it.",
	Vector2i(15, 31): "A pair of mud|dy boots and a note. “Back af|ter prac|tice!”",
	Vector2i(59, 31): "A bas|ket of car|rots by the door. They must be out in the fields.",
}

@onready var bram: AnimatedSprite2D = $Bram
@onready var streets: TileMapLayer = $Streets
@onready var camera: Camera2D = $Yui/Camera
@onready var ball: Sprite2D = $Ball
@onready var family: Dictionary[Vector2i, Sprite2D] = {POPPY: $Poppy, THEO: $Theo, MILO: $Milo}

var bram_cell := BRAM_HOME
var _bram_from := BRAM_HOME
var _bram_wait := 1.5
var _play_time := 0.0


func _ready() -> void:
	ground = $Grass
	player = $Yui
	cat = $Kuro
	_block_tiles($Collision)
	for at: Vector2i in FAMILY:
		blocked[at] = true
	_play_keep_away(0.0)
	_start_drill()


func place_party(yui_at: Vector2i, cat_at: Vector2i, trail: Array = []) -> void:
	# Streets from the old town can now be under the lake or behind a wall.
	# Check static obstacles first. Bram yields his spot to a returning party.
	if not super.can_enter(yui_at) or not super.can_enter(cat_at) or not FACING.has(yui_at - cat_at):
		yui_at = GUILD + Vector2i.DOWN
		cat_at = yui_at + Vector2i.RIGHT
		trail = []
	super.place_party(yui_at, cat_at, trail)
	# A saved party can be standing on the crossroads when town loads.
	if party_occupies(bram_cell) or party_occupies(_bram_from):
		for x in range(-BRAM_RADIUS, BRAM_RADIUS + 1):
			var at := BRAM_HOME + Vector2i(x, 0)
			if streets.get_cell_source_id(at) >= 0 and can_enter(at) and not party_occupies(at):
				bram_cell = at
				break
	_stop_bram(bram_cell, Vector2i.DOWN)


func can_enter(at: Vector2i) -> bool:
	# Reserve both ends of a step until his feet reach the next tile.
	return at != bram_cell and at != _bram_from and super.can_enter(at)


func _stop_bram(at: Vector2i, direction: Vector2i) -> void:
	bram_cell = at
	_bram_from = at
	bram.position = _feet(at)
	bram.play("idle_" + FACING[direction])
	_bram_wait = randf_range(0.7, 1.8)


func _advance_world(delta: float, _player_before: Vector2) -> void:
	_play_keep_away(delta)
	if bram_cell != _bram_from:
		bram.position = bram.position.move_toward(_feet(bram_cell), 16.0 * delta / BRAM_STEP)
		if bram.position == _feet(bram_cell):
			_stop_bram(bram_cell, bram_cell - _bram_from)
		return
	_bram_wait -= delta
	if _bram_wait > 0:
		return
	var directions := FACING.keys()
	directions.shuffle()
	for direction: Vector2i in directions:
		var next := bram_cell + direction
		if next.distance_squared_to(BRAM_HOME) > BRAM_RADIUS * BRAM_RADIUS:
			continue
		if streets.get_cell_source_id(next) < 0 or not can_enter(next) or party_occupies(next):
			continue
		bram_cell = next
		bram.play("walk_" + FACING[direction])
		return
	_bram_wait = 0.5


func _play_keep_away(delta: float) -> void:
	const RELEASE := 0.15
	const CATCH := 1.0 - RELEASE
	const HOP_HEIGHT := 3.0
	_play_time = fmod(_play_time + delta, 2.0 * PASS_SECONDS)
	var phase := fmod(_play_time, PASS_SECONDS) / PASS_SECONDS
	var from_left := _play_time < PASS_SECONDS
	var thrower := family[POPPY if from_left else MILO]
	var catcher := family[MILO if from_left else POPPY]
	# Each child hops to throw or catch. Theo jumps just too late.
	thrower.offset.y = -_arc_height(phase, RELEASE, RELEASE, HOP_HEIGHT)
	catcher.offset.y = -_arc_height(phase, CATCH, RELEASE, HOP_HEIGHT)
	family[THEO].offset.y = -_arc_height(phase, 0.56, 0.19, 6)
	var hand := Vector2(10 if from_left else -10, 0)
	var t := clampf(inverse_lerp(RELEASE, CATCH, phase), 0.0, 1.0)
	ball.position = (thrower.position + hand).lerp(catcher.position - hand, t)
	if phase < RELEASE:
		ball.position.y += thrower.offset.y
	elif phase > CATCH:
		ball.position.y += catcher.offset.y
	else:
		ball.position.y -= HOP_HEIGHT + _arc_height(t, 0.5, 0.5, 17)
	ball.position = ball.position.round()


func _arc_height(phase: float, peak: float, radius: float, height: float) -> float:
	var t := (phase - peak) / radius
	return roundf(height * maxf(0.0, 1.0 - t * t))


func _start_drill() -> void:
	for at: Vector2i in DRILL:
		blocked[at] = true
		var pose: String = DRILL[at].pose
		if pose.ends_with("flag"):
			continue
		var runner: AnimatedSprite2D = get_node(DRILL[at].name)
		runner.play(pose, 0.9 + 0.05 * (at.x % 5))
		runner.frame = (at.x + at.y) % 4
		# The first stride extends a fist toward the opposing runner.
		if not runner.flip_h and DRILL.get(at + Vector2i.RIGHT, {}).get("pose", "").begins_with("blue"):
			runner.draw.connect(_draw_clash.bind(runner))


func _draw_clash(runner: AnimatedSprite2D) -> void:
	if runner.frame != 0:
		return
	var gold := Color("ffbd46")
	runner.draw_rect(Rect2(7, -9, 2, 7), gold)
	runner.draw_rect(Rect2(5, -7, 6, 3), gold)
	runner.draw_rect(Rect2(7, -8, 2, 5), Color("fffacd"))
	runner.draw_rect(Rect2(6, -6, 4, 1), Color("fffacd"))


func _on_blocked(at: Vector2i) -> void:
	if at == GUILD:
		entered_guild.emit()
	elif at in HOUSES:
		entered_house.emit(HOUSES[at])
	elif at.y == SIZE.y and at.x in [GATE, GATE + 1]:
		left_kingdom.emit()
	elif at.y in [SIDE_ROAD, SIDE_ROAD + 1] and at.x in [-1, SIZE.x]:
		inspected.emit(WEST_ROAD if at.x < 0 else EAST_ROAD)


func _inspect(at: Vector2i) -> void:
	if at == bram_cell or at == _bram_from:
		_stop_bram(at, -facing)
		talked_to_bram.emit()
	elif FAMILY.has(at):
		var member: Dictionary = FAMILY[at]
		townsperson_met.emit(member.name, member.line, member.portrait)
	elif DRILL.has(at):
		var participant: Dictionary = DRILL[at]
		if participant.has("line"):
			var portrait := SPARRING.get_frame_texture(participant.pose, 0)
			townsperson_met.emit(participant.name, participant.line, portrait)
		else:
			inspected.emit("Cap|ture the flag! The ad|ven|tur|ers are prac|tic|ing in teams.")
	elif at == BARREL:
		if not party.hidden_item_ready(party.last_potion_day, party.replenish.apothecary_barrel):
			inspected.emit("Just a few mint leaves left.")
		elif party.add_item(&"mana_potion"):
			party.last_potion_day = party.day
			inspected.emit("There’s a Ma|na Po|tion tucked un|der the mint leaves!")
		else:
			inspected.emit("A Ma|na Po|tion! I’ll come back when there’s room in my bag.")
	elif Rect2i(30, 21, 2, 2).has_point(at):
		inspected.emit("Guild jobs are post|ed in|side. For Al|der|fall Wood, cross the south bridge and go past the mar|ket.")
	elif Rect2i(41, 21, 2, 2).has_point(at):
		inspected.emit("A map of South|gate! West bridge for Flint’s forge. East bridge for I|vy’s shop.")
	elif LANDMARKS.has(at):
		inspected.emit(LANDMARKS[at])
	elif at.y == 2 and at.x in [GATE, GATE + 1]:
		inspected.emit("The north gate’s locked. Al|der|fall Wood is south of here.")
	else:
		_on_blocked(at)
