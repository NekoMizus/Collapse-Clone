extends Control

signal return_requested

const Battle := preload("res://game/story/battle.tscn")
const Rescue := preload("res://game/story/ember_rescue.tscn")
const EMBER := &"RedSlime"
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
enum Mode { INTRO, WALK, MESSAGE, ENCOUNTER, BATTLE, FIELD_MENU, RESCUE }
@onready var forest: Forest = $Window/View/Forest
@onready var forest_music: AudioStreamPlayer = $ForestMusic
@onready var dialogue: Dialogue = $Dialogue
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
	if EMBER in forest.defeated:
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
	forest.exploring = false
	forest.held.clear()
	dialogue.show_line(cue.text, cue.voice)
	$Bag.hide()
	$Help.hide()


func _advance() -> void:
	if dialogue.finish_line() or forest.moving:
		return
	match mode:
		Mode.INTRO:
			line += 1
			if line == OPENING.size():
				_explore()
			else:
				if line == 1:
					forest.facing = Vector2i.DOWN
					forest.player.play(&"idle_down")
					forest.cat.play(&"idle_up")
				if line == 2:
					forest.walk(Vector2i.UP)
				_message(OPENING[line])
			_save_checkpoint()
		Mode.MESSAGE:
			_explore()


func _explore() -> void:
	mode = Mode.WALK
	forest.exploring = true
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
	if not forest.exploring and not on_card:
		# WalkInput also covers the party strip below the map.
		if event.pressed and mode in [Mode.INTRO, Mode.MESSAGE] and $Window.get_global_rect().has_point(event.global_position):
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
		elif forest.exploring and not forest.moving:
			if absf(delta.x) > absf(delta.y):
				forest.walk(Vector2i.RIGHT if delta.x > 0 else Vector2i.LEFT)
			else:
				forest.walk(Vector2i.DOWN if delta.y > 0 else Vector2i.UP)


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
	forest.exploring = false
	forest.process_mode = Node.PROCESS_MODE_DISABLED
	forest.held.clear()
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
	forest.process_mode = Node.PROCESS_MODE_INHERIT
	mode = previous_mode
	if mode == Mode.WALK:
		_explore()
	if is_instance_valid(menu_opener):
		menu_opener.grab_focus()


func _input(event: InputEvent) -> void:
	if mode == Mode.ENCOUNTER:
		get_viewport().set_input_as_handled()
		return
	var bag_shortcut: bool = event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo
	if mode == Mode.FIELD_MENU:
		if event.is_action_pressed(&"ui_cancel") or ($BagMenu.visible and bag_shortcut):
			_close_field_menu()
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
		if event.pressed:
			forest.press(KEY_DIRECTIONS[code])
		else:
			forest.held.erase(KEY_DIRECTIONS[code])
	elif mode in [Mode.INTRO, Mode.MESSAGE] and event.pressed and code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		_save_checkpoint()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(forest):
		forest.held.clear()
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
	scene.finished.connect(_end_rescue)
	add_child(scene)


func _end_rescue() -> void:
	rescue_seen = true
	_save_and_exit()
