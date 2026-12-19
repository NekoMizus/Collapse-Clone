extends Control

signal return_requested

const Battle := preload("res://game/story/battle.tscn")
const Rescue := preload("res://game/story/ember_rescue.tscn")
const EMBER := &"RedSlime"
const GuildScene := preload("res://game/story/guild/guild.tscn")
const Guild := preload("res://game/story/guild/guild.gd")
const Field := preload("res://game/story/field.gd")
const Forest := preload("res://game/story/forest.gd")
const Dialogue := preload("res://game/story/dialogue.gd")
const OPENING := [
	{"text": "Ku|ro? I could hear the train a sec|ond a|go. Now all I hear are birds.", "voice": Dialogue.CURIOUS},
	{"text": "There you are! You’ve got pine nee|dles in your whisk|ers.", "voice": Dialogue.BRIGHT},
	{"text": "Those are paw prints. Yours go this way… but what made the round ones?", "voice": Dialogue.CURIOUS},
]
const ROCKFALL := {
	"text": "The trail keeps go|ing be|hind these rocks. E|ven you could|n’t squeeze through there.",
	"voice": Dialogue.THOUGHTFUL,
}
const KEY_DIRECTIONS := {
	KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN,
	KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT,
}
const PAD_DIRECTIONS := {
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
}
enum Mode { INTRO, WALK, MESSAGE, ENCOUNTER, BATTLE, FIELD_MENU, RESCUE, WAKE }
@onready var forest: Forest = $Window/View/Forest
@onready var forest_music: AudioStreamPlayer = $ForestMusic
@onready var dialogue: Dialogue = $Dialogue
@onready var field: Field = forest
var guild: Guild
var slot_number := 0
var profile := PlayerProfile
var party := StoryParty.new()
var mode := Mode.INTRO
var previous_mode := Mode.INTRO
var menu_opener: Button
var line := 0
var rescue_seen := false
var battle: Control
var transition: AnimationPlayer
var opponent: OverworldMonster
var swipe_start := Vector2.INF


func _ready() -> void:
	forest.party = party
	forest.reached_enemy.connect(_start_battle)
	forest.reached_rockfall.connect(_at_rocks)
	forest.found_gelatin.connect(_on_found_gelatin)
	$Dialogue/Next.pressed.connect(_advance)
	$WalkInput.gui_input.connect(_on_map_input)
	$Bag.pressed.connect(_open_field_menu.bind($BagMenu))
	$BagMenu.close_requested.connect(_close_field_menu)
	$BagMenu.item_used.connect(_save_checkpoint.unbind(2))
	$Help.pressed.connect(_open_field_menu.bind($Controls))
	$Controls/Card/Close.pressed.connect(_close_field_menu)
	forest.facing = Vector2i.RIGHT
	forest.player.play(&"idle_right")
	$SaveExit.visible = slot_number > 0
	if slot_number > 0:
		$Chapter.text += "     /     SLOT %d" % slot_number
	$SaveExit.pressed.connect(_save_and_exit)
	var saved := profile.story_slot(slot_number)
	if not saved.is_empty():
		party.restore(saved.get("party", {}))
		forest.restore(saved.get("forest", {}))
		line = clampi(saved.get("line", 0), 0, OPENING.size())
		rescue_seen = saved.get("rescue_seen", false)
		_sync_marks()
	$PartyStrip.inspect_requested.connect(_inspect_member)
	$PartyStrip.card_input.connect(_on_map_input)
	$MemberStats/Close.pressed.connect(_close_field_menu)
	$MemberStats.gui_input.connect(_on_stats_backdrop)
	$PartyStrip.setup(party)
	if rescue_seen:
		_enter_guild(saved.get("guild", {}))
	elif EMBER in forest.defeated:
		# Also covers older saves that cleared Ember before the rescue existed.
		_play_rescue()
	elif line == OPENING.size():
		_explore()
	else:
		_message(OPENING[line])
	if saved.is_empty():
		_save_checkpoint()


func _save_checkpoint() -> bool:
	if slot_number == 0 or mode in [Mode.ENCOUNTER, Mode.BATTLE]:
		return true
	return profile.save_story(slot_number, {
		"line": line, "party": party.snapshot(), "forest": forest.snapshot(),
		"rescue_seen": rescue_seen,
		"guild": guild.snapshot() if guild and mode != Mode.WAKE else {},
	})


func _save_and_exit() -> void:
	if _save_checkpoint():
		return_requested.emit()


func _sync_marks() -> void:
	for mark: AnimatedSprite2D in [$GreenMark, $BlueMark, $RedMark]:
		mark.modulate.a = 0.25
		for enemy in forest.enemies:
			if enemy.sprite_frames == mark.sprite_frames:
				mark.modulate.a = 1.0
				break


func _message(cue: Dictionary) -> void:
	field.exploring = false
	field.held.clear()
	dialogue.show_line(cue.text, cue.voice)
	$Bag.hide()
	$Help.hide()


func _advance() -> void:
	if dialogue.finish_line() or field.moving:
		return
	match mode:
		Mode.INTRO:
			line += 1
			if line == OPENING.size():
				_explore()
			else:
				if line == 1:
					field.facing = Vector2i.DOWN
					field.player.play(&"idle_down")
					field.cat.play(&"idle_up")
				if line == 2:
					field.walk(Vector2i.UP)
				_message(OPENING[line])
			_save_checkpoint()
		Mode.MESSAGE:
			_explore()


func _explore() -> void:
	mode = Mode.WALK
	field.exploring = true
	dialogue.hide()
	$PartyStrip.refresh()
	$PartyStrip.show()
	$Bag.show()
	$Help.show()
	$SaveExit.visible = slot_number > 0


func _on_map_input(event: InputEvent, character := StoryParty.Character.NEUTRAL) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var on_card := character != StoryParty.Character.NEUTRAL
	var on_map := not on_card and Rect2(Vector2.ZERO, $Window.size).has_point(event.position)
	if not field.exploring and not on_card:
		# WalkInput also covers the party strip below the map.
		if event.pressed and mode in [Mode.INTRO, Mode.MESSAGE] and on_map:
			_advance()
		return
	if event.pressed:
		swipe_start = event.position
	elif swipe_start != Vector2.INF:
		var delta: Vector2 = event.position - swipe_start
		swipe_start = Vector2.INF
		if delta.length() < 16:
			if on_card and Rect2(Vector2.ZERO, $PartyStrip.cards[character].size).has_point(event.position):
				_inspect_member(character)
			elif on_map:
				field.interact()
		elif field.exploring and not field.moving:
			if absf(delta.x) > absf(delta.y):
				field.walk(Vector2i.RIGHT if delta.x > 0 else Vector2i.LEFT)
			else:
				field.walk(Vector2i.DOWN if delta.y > 0 else Vector2i.UP)


func _inspect_member(character: int) -> void:
	if mode not in [Mode.WALK, Mode.INTRO, Mode.MESSAGE]:
		return
	$MemberStats/Sheet.show_member(party, character)
	_open_field_menu($MemberStats)


func _on_stats_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_field_menu()


func _open_field_menu(menu: Control) -> void:
	if mode != Mode.WALK and menu != $MemberStats:
		return
	previous_mode = mode
	menu_opener = get_viewport().gui_get_focus_owner() as Button
	mode = Mode.FIELD_MENU
	field.exploring = false
	field.process_mode = Node.PROCESS_MODE_DISABLED
	field.held.clear()
	swipe_start = Vector2.INF
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	if menu == $BagMenu:
		menu_opener = $Bag
		$BagMenu.open_for(party)
	elif menu == $Controls:
		menu_opener = $Help
		$Controls.show()
		$Controls/Card/Close.grab_focus()
	else:
		$MemberStats.show()
		$MemberStats/Close.grab_focus()


func _close_field_menu() -> void:
	$BagMenu.hide()
	$Controls.hide()
	$MemberStats.hide()
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	field.process_mode = Node.PROCESS_MODE_INHERIT
	mode = previous_mode
	if mode == Mode.WALK:
		_explore()
	if is_instance_valid(menu_opener):
		menu_opener.grab_focus()


func _input(event: InputEvent) -> void:
	if mode in [Mode.ENCOUNTER, Mode.WAKE]:
		get_viewport().set_input_as_handled()
		return
	var bag_shortcut: bool = event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo
	if mode == Mode.FIELD_MENU:
		if event.is_action_pressed(&"ui_cancel") or ($BagMenu.visible and bag_shortcut):
			_close_field_menu()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and mode in [Mode.WALK, Mode.INTRO, Mode.MESSAGE]:
		if mode == Mode.WALK and PAD_DIRECTIONS.has(event.button_index):
			_move_input(PAD_DIRECTIONS[event.button_index], event.pressed)
		elif event.button_index == JOY_BUTTON_A and event.pressed:
			_interact_or_advance()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if mode == Mode.BATTLE or not event is InputEventKey or event.echo:
		return
	var code: Key = event.keycode
	if $SaveExit.has_focus() and event.is_action(&"ui_accept"):
		return
	if mode == Mode.WALK and event.pressed and code == KEY_ESCAPE:
		_open_field_menu($Controls)
	elif mode == Mode.WALK and bag_shortcut:
		_open_field_menu($BagMenu)
	elif mode == Mode.WALK and KEY_DIRECTIONS.has(code):
		_move_input(KEY_DIRECTIONS[code], event.pressed)
	elif mode in [Mode.WALK, Mode.INTRO, Mode.MESSAGE] and event.pressed and code == KEY_X:
		_interact_or_advance()
	elif mode in [Mode.INTRO, Mode.MESSAGE] and event.pressed and code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _move_input(direction: Vector2i, pressed: bool) -> void:
	if pressed:
		field.press(direction)
	else:
		field.held.erase(direction)


func _interact_or_advance() -> void:
	if mode == Mode.WALK:
		field.interact()
	else:
		_advance()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		_save_checkpoint()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(field):
		field.held.clear()
		swipe_start = Vector2.INF


func _at_rocks() -> void:
	mode = Mode.MESSAGE
	_message(ROCKFALL)


func _on_found_gelatin() -> void:
	mode = Mode.MESSAGE
	_message({"text": "Ku|ro, look! I found Gel|a|tin be|hind this rock!", "voice": Dialogue.BRIGHT})
	_save_checkpoint()


func _start_battle(enemy: OverworldMonster, opening := StoryBattleRound.Opening.NEUTRAL) -> void:
	if mode != Mode.WALK:
		return
	_save_checkpoint()
	$SaveExit.hide()
	$PartyStrip.hide()
	$Bag.hide()
	mode = Mode.ENCOUNTER
	forest_music.stream_paused = true
	forest.exploring = false
	forest.held.clear()
	swipe_start = Vector2.INF
	opponent = enemy
	transition = enemy.transition.instantiate()
	add_child(transition)
	transition.play(&"cover")
	await transition.animation_finished

	battle = Battle.instantiate()
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	battle.party = party
	battle.encounter = enemy.encounter
	battle.enemy_title = enemy.title
	battle.ends_opening = enemy.name == EMBER
	battle.enemy_health = enemy.health
	battle.opening = opening
	battle.enemy_frames = enemy.battler
	battle.finished.connect(_finish_battle, CONNECT_ONE_SHOT)
	$Window.hide()
	dialogue.hide()
	$Help.hide()
	add_child(battle)
	transition.play(&"reveal")
	await transition.animation_finished
	transition.queue_free()
	transition = null
	battle.process_mode = Node.PROCESS_MODE_INHERIT
	mode = Mode.BATTLE


func _finish_battle(victory: bool) -> void:
	var rescue: bool = battle.ends_opening
	if victory:
		var dropped_item: StringName = battle.round_data.dropped_item
		if dropped_item != &"":
			party.add_item(dropped_item)
	if victory or rescue:
		forest.remove_enemy(opponent)
		_sync_marks()
		forest.place_party(forest.cell, forest.cat_cell)
	else:
		forest.retreat_from(opponent)
	battle.queue_free()
	battle = null
	opponent = null
	if rescue:
		_play_rescue()
		_save_checkpoint()
		return
	$Window.show()
	forest_music.stream_paused = false
	_explore()
	_save_checkpoint()


func _play_rescue() -> void:
	mode = Mode.RESCUE
	forest_music.stop()
	$Window.hide()
	$SaveExit.hide()
	$PartyStrip.hide()
	var scene := Rescue.instantiate()
	scene.finished.connect(_end_rescue.bind(scene), CONNECT_ONE_SHOT)
	add_child(scene)


func _end_rescue(scene: Node) -> void:
	scene.queue_free()
	rescue_seen = true
	_enter_guild({})


func _enter_guild(saved: Dictionary) -> void:
	mode = Mode.WAKE
	forest.hide()
	forest.process_mode = Node.PROCESS_MODE_DISABLED
	forest.camera.enabled = false
	$Window/View.canvas_transform = Transform2D.IDENTITY
	$Window/View/Void.show()
	$Window.show()
	$PartyStrip.hide()
	$SaveExit.hide()
	$Help.hide()
	$Bag.hide()
	dialogue.hide()
	_show_guild_header()
	forest_music.stream = preload("res://assets/audio/lively_city.ogg")
	forest_music.play()
	party.recover_from_defeat()
	guild = GuildScene.instantiate()
	guild.party = party
	field = guild
	$Window/View.add_child(guild)
	guild.room_changed.connect(_on_room_changed)
	guild.inspected.connect(_guild_message)
	guild.changed.connect(_save_checkpoint)
	guild.woke_up.connect(_on_wake, CONNECT_ONE_SHOT)
	guild.start(saved)
	if mode == Mode.WAKE:
		$Title.text = guild.room
		_save_checkpoint()


func _show_guild_header() -> void:
	for mark in [$GreenMark, $BlueMark, $RedMark]:
		mark.hide()
	$Encounters.text = "ADVENTURERS’ GUILD"
	var crest := AtlasTexture.new()
	crest.atlas = preload("res://assets/overworld/guild/guild.png")
	crest.region = Rect2(96, 48, 32, 32)
	$Woodcut/Fir.texture = crest
	$Woodcut/Fir.position = Vector2(3, 5)
	$Woodcut/Fir.size = Vector2(56, 56)
	$Title.add_theme_font_size_override("font_size", 36)


func _on_room_changed(title: String) -> void:
	$Title.text = title
	_explore()
	_save_checkpoint()


func _on_wake() -> void:
	$PartyStrip.show()
	$SaveExit.visible = slot_number > 0
	_guild_message("Ku|ro? Where are we? Last thing I re|mem|ber, we were in the woods…")
	_save_checkpoint()


func _guild_message(text: String) -> void:
	dialogue.position.y = 120 if guild.cell.y >= 6 else 511
	mode = Mode.MESSAGE
	_message({"text": text, "voice": Dialogue.CURIOUS})
