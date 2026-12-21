extends "res://game/story/overworld/field.gd"

signal talked_to_bram
signal townsperson_met(speaker: String, text: String, portrait: Texture2D)
signal entered_guild
signal entered_house(title: String)
signal left_kingdom
signal inspected(text: String)

const SIZE := Vector2i(46, 24)
const GUILD := Vector2i(12, 9)
const HOLT_HOUSE := Vector2i(4, 9)
const BAKERY := Vector2i(22, 9)
const BLACKSMITH := Vector2i(5, 17)
const NORA_HOUSE := Vector2i(12, 17)
const APOTHECARY := Vector2i(23, 17)
const BARREL := APOTHECARY + Vector2i(3, 0)
const BEN_HOUSE := Vector2i(30, 17)
const IRIS_HOUSE := Vector2i(38, 16)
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
const GATE := 16
const BRAM_HOME := Vector2i(17, 11)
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
const PITCH := Vector2i(33, 4)
const DRILL := {
	# Red flag
	PITCH + Vector2i(1, 2): {"pose": "red_flag"},
	PITCH + Vector2i(2, 2): {"pose": "red_knight", "name": "PIP", "line": "I can hold off one of you! Wait, where’s your mage?"},
	PITCH + Vector2i(3, 2): {"pose": "blue_scout", "name": "KIT", "line": "Keep your eyes on me, Pip. That’s it…"},
	PITCH + Vector2i(2, 1): {"pose": "blue_mage", "name": "NELL", "line": "Shh! One more step and that red flag’s mine."},
	# Midfield
	PITCH + Vector2i(5, 2): {"pose": "red_knight", "name": "BRYN", "line": "Ha! Got you right on the el|bow!"},
	PITCH + Vector2i(6, 2): {"pose": "blue_knight", "name": "OTIS", "line": "That was my sleeve! Cloth doesn’t count!"},
	PITCH + Vector2i(6, 4): {"pose": "red_scout", "name": "TESS", "line": "Bet I can slip past you on the left."},
	PITCH + Vector2i(7, 4): {"pose": "blue_scout", "name": "FINN", "line": "My left or your— Hey! Get back here!"},
	# Blue flag
	PITCH + Vector2i(11, 4): {"pose": "blue_flag"},
	PITCH + Vector2i(10, 4): {"pose": "blue_knight", "name": "GUS", "line": "Two on one? Good thing I brought both fists!"},
	PITCH + Vector2i(9, 4): {"pose": "red_scout", "name": "ROOK", "line": "I’ll keep him bus|y! Go, Bea, go!"},
	PITCH + Vector2i(10, 5): {"pose": "red_mage", "name": "BEA", "line": "I could just float the flag o|ver here… Is that cheat|ing?"},
}
const COBBLE := 0
const BATTLEMENT := 1
const WALL := 2
const BARS := 4
const TIMBER := 5
const DOOR := 6
const WINDOW := 7
const RED := 8
const BLUE := 10
const GREEN := 12
const PURPLE := 14
const CREST := 16
const ANVIL := 17
const FLASK := 18
const STAR := 19
const CHIMNEY := 20
const FORGE := 21
const SHRUB := 22
const LAMP := 23
const CORNER := 24
const SHOPS := {
	BLACKSMITH + Vector2i.LEFT: "The black|smith’s forge. I can feel the heat from here!",
	Vector2i(29, 9): "The wiz|ard’s tow|er. How many stairs do you think that is?",
}

var bram: AnimatedSprite2D
var bram_cell := BRAM_HOME
var _bram_from := BRAM_HOME
var _bram_wait := 1.5
var family: Dictionary[Vector2i, Sprite2D] = {}
var ball := Sprite2D.new()
var _play_time := 0.0
var streets := TileMapLayer.new()
var buildings := TileMapLayer.new()
var camera := Camera2D.new()


func _ready() -> void:
	ground = TileMapLayer.new()
	ground.tile_set = preload("res://assets/overworld/alderfall/forest.tres")
	ground.material = preload("res://game/story/overworld/alderfall/forest_ink.tres")
	add_child(ground)
	for layer in [streets, buildings]:
		layer.tile_set = preload("res://assets/overworld/southgate/town.tres")
		add_child(layer)
	for x in SIZE.x:
		for y in SIZE.y:
			var at := Vector2i(x, y)
			var seed_value := absi(hash(at))
			var grass := 1 + seed_value % 3 if seed_value % 8 == 0 else 0
			ground.set_cell(at, 0, Vector2i(grass, 0))
			if x in [GATE, GATE + 1] or (x >= 3 and x <= 31 and y in [10, 11]) \
					or (x >= 3 and x <= IRIS_HOUSE.x + 1 and y in [18, 19]):
				_put(at, COBBLE)
		for y in [0, SIZE.y - 2]:
			if x in [GATE, GATE + 1] and y > 0:
				continue
			_put(Vector2i(x, y), BATTLEMENT)
			_put(Vector2i(x, y + 1), BARS if x in [GATE, GATE + 1] else WALL)
	_sparring_grounds()
	_gardens()
	for x in [0, 7, 14, 18, 26, 34, 42]:
		for column in [x, x + 1]:
			_put(Vector2i(column, 2), WALL)
			_put(Vector2i(column, 21), BATTLEMENT)
			_put(Vector2i(column, 22), WALL)
	for x in [15, 18]:
		for y in [3, 20]:
			_put(Vector2i(x, y), LAMP)
	for x in [3, 8, 20, 25, 30]:
		for y in [12, 20]:
			_put(Vector2i(x, y), SHRUB)
	_house(GUILD, RED, CREST, 3)
	_house(BLACKSMITH, BLUE, ANVIL)
	_house(APOTHECARY, GREEN, FLASK)
	var barrel := Sprite2D.new()
	barrel.texture = preload("res://assets/overworld/southgate/guild.png")
	barrel.region_enabled = true
	barrel.region_rect = Rect2(128, 96, 16, 16)
	barrel.position = buildings.map_to_local(BARREL)
	buildings.add_child(barrel)
	blocked[BARREL] = true
	_house(Vector2i(29, 9), PURPLE, STAR, 1)
	_house(HOLT_HOUSE, BLUE)
	var axe := Sprite2D.new()
	axe.texture = preload("res://assets/overworld/southgate/axe.png")
	axe.position = buildings.map_to_local(HOLT_HOUSE + Vector2i.UP)
	buildings.add_child(axe)
	_house(BAKERY, RED)
	_put(BAKERY + Vector2i(-1, -4), CHIMNEY)
	var loaf := Sprite2D.new()
	loaf.texture = preload("res://assets/overworld/southgate/guild.png")
	loaf.region_enabled = true
	loaf.region_rect = Rect2(80, 160, 16, 16)
	loaf.position = buildings.map_to_local(BAKERY + Vector2i.UP)
	buildings.add_child(loaf)
	_house(NORA_HOUSE, RED)
	_house(BEN_HOUSE, BLUE)
	_iris_house()
	_set_up_family()
	bram = _actor(preload("res://assets/overworld/southgate/bram.tres"))
	cat = _actor(preload("res://assets/overworld/party/cat.tres"))
	player = _actor(preload("res://assets/overworld/party/yui.tres"))
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = SIZE.x * 16
	camera.limit_bottom = SIZE.y * 16
	player.add_child(camera)


func place_party(yui_at: Vector2i, cat_at: Vector2i, trail: Array = []) -> void:
	# Move old saves on the family's lawn to the street in front of Nora's house.
	if FAMILY.has(yui_at) or FAMILY.has(cat_at):
		yui_at = NORA_HOUSE + 2 * Vector2i.DOWN
		cat_at = yui_at + Vector2i.RIGHT
		trail = []
	elif yui_at == BARREL or cat_at == BARREL or BARREL in trail:
		yui_at = BARREL + Vector2i.DOWN
		cat_at = yui_at + Vector2i.LEFT
		trail = []
	# Move old saves on a player, tree or cottage to a clear lane with room for Kuro.
	elif blocked.has(yui_at) or blocked.has(cat_at):
		yui_at = Vector2i(clampi(yui_at.x, 1, SIZE.x - 1), 10 if yui_at.y <= 12 else 18)
		cat_at = yui_at + Vector2i.LEFT
		trail = []
	super.place_party(yui_at, cat_at, trail)
	# A saved party can be standing on the crossroads when town loads.
	if party_occupies(bram_cell) or party_occupies(_bram_from):
		for x in range(-BRAM_RADIUS, BRAM_RADIUS + 1):
			var at := BRAM_HOME + Vector2i(x, 0)
			if can_enter(at) and not party_occupies(at):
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


func _set_up_family() -> void:
	for at: Vector2i in FAMILY:
		var member := Sprite2D.new()
		member.texture = FAMILY[at].portrait
		member.position = ground.map_to_local(at)
		add_child(member)
		family[at] = member
		blocked[at] = true
	ball.texture = preload("res://assets/overworld/southgate/ball.png")
	add_child(ball)
	_play_keep_away(0.0)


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


func _sparring_grounds() -> void:
	var chalk := Node2D.new()
	# Inset the sidelines by half a tile. Leave a full tile below the wall towers.
	chalk.position = Vector2(PITCH * 16) + Vector2(8, 0)
	chalk.draw.connect(func():
		var color := Color("fff4ca99")
		chalk.draw_rect(Rect2(0, 0, 192, 128), color, false, 1)
		chalk.draw_dashed_line(Vector2(96, 0), Vector2(96, 128), color, 1, 4)
		chalk.draw_arc(Vector2(96, 64), 16, 0, TAU, 32, color, 1)
	)
	add_child(chalk)
	for at: Vector2i in DRILL:
		var pose: String = DRILL[at].pose
		var sprite := _actor(SPARRING)
		sprite.position = _feet(at)
		sprite.flip_h = pose.begins_with("blue")
		blocked[at] = true
		if pose.ends_with("flag"):
			sprite.animation = pose
		else:
			sprite.play(pose, 0.9 + 0.05 * (at.x % 5))
			sprite.frame = (at.x + at.y) % 4
			# The first stride extends a fist toward the opposing runner.
			if not sprite.flip_h and DRILL.get(at + Vector2i.RIGHT, {}).get("pose", "").begins_with("blue"):
				sprite.draw.connect(_draw_clash.bind(sprite))


func _draw_clash(runner: AnimatedSprite2D) -> void:
	if runner.frame != 0:
		return
	var gold := Color("ffbd46")
	runner.draw_rect(Rect2(7, -9, 2, 7), gold)
	runner.draw_rect(Rect2(5, -7, 6, 3), gold)
	runner.draw_rect(Rect2(7, -8, 2, 5), Color("fffacd"))
	runner.draw_rect(Rect2(6, -6, 4, 1), Color("fffacd"))


func _gardens() -> void:
	var garden := TileMapLayer.new()
	garden.tile_set = ground.tile_set
	garden.material = ground.material
	add_child(garden)
	for tree in [Vector2i(1, 9), Vector2i(4, 4), Vector2i(7, 5), Vector2i(10, 4),
			Vector2i(20, 4), Vector2i(25, 4), Vector2i(26, 8), Vector2i(31, 7),
			Vector2i(1, 16), Vector2i(9, 15), Vector2i(19, 16), Vector2i(27, 15),
			IRIS_HOUSE + Vector2i(4, 0)]:
		garden.set_cell(tree, 2, Vector2i.ZERO)
		blocked[tree] = true
		blocked[tree + Vector2i.RIGHT] = true
	for x in [1, 5, 10, 12, 21, 23, 28]:
		# Keep the flowers along the edge of the children's play area.
		for y in [12, 21 if x in [10, 12] else 20]:
			_plant_flowers(garden, Vector2i(x, y))
	for offset in [Vector2i(-3, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(-2, 4)]:
		_plant_flowers(garden, IRIS_HOUSE + offset)


func _plant_flowers(garden: TileMapLayer, at: Vector2i) -> void:
	garden.set_cell(at, 4, Vector2i(1, 0))
	garden.set_cell(at + Vector2i.RIGHT, 4, Vector2i(2, 0))


func _iris_house() -> void:
	_house(IRIS_HOUSE, PURPLE)
	_put(IRIS_HOUSE + Vector2i.DOWN, COBBLE)
	_put(IRIS_HOUSE + Vector2i.ONE, COBBLE)
	var door := buildings.map_to_local(IRIS_HOUSE)
	var dormer := Sprite2D.new()
	dormer.texture = preload("res://assets/overworld/southgate/dormer.png")
	dormer.position = door + Vector2(-12, -40)
	buildings.add_child(dormer)
	for side in [-1, 1]:
		var flowers := Sprite2D.new()
		flowers.texture = preload("res://assets/overworld/southgate/wisteria.png")
		flowers.flip_h = side > 0
		flowers.position = door + Vector2(side * 24, -18)
		buildings.add_child(flowers)


func _actor(frames: SpriteFrames) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.offset.y = -8
	add_child(actor)
	return actor


func _put(at: Vector2i, tile: int, flip := false) -> void:
	var layer := streets if tile == COBBLE else buildings
	var transform_id := TileSetAtlasSource.TRANSFORM_FLIP_H if flip else 0
	layer.set_cell(at, 0, Vector2i(tile % 8, tile / 8), transform_id)
	if layer == buildings:
		blocked[at] = true


func _house(door: Vector2i, roof: int, sign := -1, radius := 2) -> void:
	var height := 5 if sign == STAR else 2
	for x in range(-radius, radius + 1):
		var base := door + Vector2i(x, 0)
		_put(base, DOOR if x == 0 else (WINDOW if abs(x) == 1 else TIMBER))
		for y in range(1, height):
			_put(base + Vector2i.UP * y, WALL if sign == STAR else TIMBER)
		var top := base + Vector2i.UP * (height + 1)
		if abs(x) == radius:
			var corner := CORNER + roof - RED
			_put(top, corner, x > 0)
			_put(top + Vector2i.DOWN, corner + 1, x > 0)
		else:
			_put(top, roof)
			_put(top + Vector2i.DOWN, roof)
	if sign >= 0:
		_put(door + Vector2i.UP, sign)
	if sign == ANVIL:
		_put(door + Vector2i.LEFT, FORGE)
		_put(door + Vector2i(-1, -4), CHIMNEY)
	elif sign == STAR or sign == CREST:
		_put(door + Vector2i.UP * (height + 2), roof + 1)
		if sign == STAR:
			_put(door + Vector2i(0, -3), WINDOW)
		else:
			for x in [-2, 2]:
				_put(door + Vector2i(x, -1), WINDOW)


func _on_blocked(at: Vector2i) -> void:
	if at == GUILD:
		entered_guild.emit()
	elif at in HOUSES:
		entered_house.emit(HOUSES[at])
	elif at.y == SIZE.y:
		left_kingdom.emit()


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
	elif SHOPS.has(at):
		inspected.emit(SHOPS[at])
	elif at.y == 1 and at.x in [GATE, GATE + 1]:
		inspected.emit("The north gate’s locked. Al|der|fall Wood is south of here.")
	else:
		_on_blocked(at)
