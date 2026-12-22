extends Control

signal return_requested
signal boss_dialogue_finished

const Battle := preload("res://game/story/battle/battle.tscn")
const MissionBoss := preload("res://game/story/cutscenes/mission_boss.gd")
const HallEvent := preload("res://game/story/cutscenes/hall_event.gd")
const FemmeEvent := preload("res://game/story/cutscenes/femme_futile.gd")
const PatriciaEvent := preload("res://game/story/cutscenes/patricia.gd")
const Rescue := preload("res://game/story/cutscenes/ember_rescue.tscn")
const EMBER := &"RedSlime"
const GuildScene := preload("res://game/story/overworld/southgate/guild.tscn")
const Guild := preload("res://game/story/overworld/southgate/guild.gd")
const Field := preload("res://game/story/overworld/field.gd")
const TownScene := preload("res://game/story/overworld/southgate/town.tscn")
const Town := preload("res://game/story/overworld/southgate/town.gd")
const EncounterField := preload("res://game/story/overworld/encounter_field.gd")
const Den := preload("res://game/story/overworld/whitewolf/den.gd")
const DenScene := preload("res://game/story/overworld/whitewolf/den.tscn")
const Beach := preload("res://game/story/overworld/beach/beach.gd")
const BeachScene := preload("res://game/story/overworld/beach/beach.tscn")
const Missions := preload("res://game/story/missions/missions.gd")
const Mountain := preload("res://game/story/overworld/whitewolf/mountain.gd")
const MountainScene := preload("res://game/story/overworld/whitewolf/mountain.tscn")
const ForestScene := preload("res://game/story/overworld/alderfall/forest.tscn")
const Forest := preload("res://game/story/overworld/alderfall/forest.gd")
const Dialogue := preload("res://game/story/dialogue/dialogue.gd")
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
const Job := Missions.Job
const Assignment := Missions.Assignment
const BEAR_REWARD: int = Missions.JOBS[Job.BEAR].gold
enum FemmeState { UNSEEN, INTRO, CHALLENGED, DEFEATED }
enum Mode { INTRO, WALK, MESSAGE, ENCOUNTER, BATTLE, FIELD_MENU, RESCUE, WAKE, SLEEP }
@onready var forest: Forest = $Window/View/Forest
@onready var forest_music: AudioStreamPlayer = $ForestMusic
@onready var dialogue: Dialogue = $Dialogue
@onready var field: Field = forest
var assignment := Assignment.AVAILABLE
var daily_jobs: Array[int]
var choice_actions: Array[Callable] = []
var outing := {}
var job := Job.SLIMES
var wolf_job: bool:
	get:
		return job == Job.WOLVES
var den_outing := {}
var den: Den
var beach_outing := {}
var beach: Beach
var mountain_outing := {}
var mountain: Mountain
var town: Town
var guild: Guild
var slot_number := 0
var difficulty := StoryDifficulty.Mode.NORMAL
var adaptive_rating := 0
var profile := PlayerProfile
var party := StoryParty.new()
var mode := Mode.INTRO
var previous_mode := Mode.INTRO
var menu_opener: Button
var line := 0
var guild_lines: Array[Dictionary] = []
var rescue_seen := false
var femme_state := FemmeState.UNSEEN
var femme_defeated_day := 0
var hall_event: HallEvent
var femme_event: FemmeEvent:
	get:
		return hall_event as FemmeEvent
var battle: Control
var transition: AnimationPlayer
var opponent: OverworldMonster
var swipe_start := Vector2.INF


func _ready() -> void:
	_connect_forest()
	$Dialogue/Next.pressed.connect(_advance)
	$BossShade.gui_input.connect(_on_boss_input)
	var choices := $Dialogue/Choices as GridContainer
	for i in 2:
		var extra := $Dialogue/Choices/Take.duplicate() as Button
		extra.hide()
		choices.add_child(extra)
	for option in choices.get_children():
		option.pressed.connect(_select_choice.bind(option.get_index()))
	$WalkInput.gui_input.connect(_on_map_input)
	$Bag.pressed.connect(_open_field_menu.bind($BagMenu))
	$BagMenu.close_requested.connect(_close_field_menu)
	$BagMenu.gear_changed.connect(_save_checkpoint)
	$BagMenu.item_used.connect(_save_checkpoint.unbind(1))
	$CraftingMenu.close_requested.connect(_close_field_menu)
	$CraftingMenu.item_crafted.connect(_update_guild_objective)
	$CraftingMenu.item_crafted.connect(_save_checkpoint)
	$Help.pressed.connect(_open_field_menu.bind($Controls))
	$Controls/Card/Close.pressed.connect(_close_field_menu)
	$MissionBoard.close_requested.connect(_close_field_menu)
	$MissionBoard.accepted.connect(_accept_job)
	forest.facing = Vector2i.RIGHT
	forest.player.play(&"idle_right")
	$SaveExit.visible = slot_number > 0
	$SaveExit.pressed.connect(_save_and_exit)
	var saved := profile.story_slot(slot_number)
	if not saved.is_empty():
		difficulty = StoryDifficulty.saved_mode(saved)
		adaptive_rating = StoryDifficulty.saved_rating(saved)
		party.restore(saved.get("party", {}))
		if not saved.get("rescue_seen", false):
			forest.restore(saved.get("forest", {}))
		else:
			forest.last_gelatin_day = party.pickup_day(saved.get("forest", {}), "last_gelatin_day", "gelatin_found")
			assignment = saved.get("assignment", Assignment.AVAILABLE)
			femme_state = saved.get("femme_state", FemmeState.UNSEEN)
			if femme_state == FemmeState.DEFEATED:
				# Older saves recorded the win but not its date. Day 7 was the last possible fight.
				femme_defeated_day = saved.get("femme_defeated_day", mini(party.day, 7))
			outing = saved.get("outing", {})
			job = saved.get("job", Job.WOLVES if saved.get("wolf_job", false) else Job.SLIMES)
			den_outing = saved.get("den_outing", {})
			beach_outing = saved.get("beach_outing", {})
			mountain_outing = saved.get("mountain_outing", {})
		line = clampi(saved.get("line", 0), 0, OPENING.size())
		rescue_seen = saved.get("rescue_seen", false)
		_sync_marks()
	if slot_number > 0:
		$Chapter.text += "     /     SLOT %d   ·   %s" % [slot_number, StoryDifficulty.NAMES[difficulty].to_upper()]
	daily_jobs = Missions.restore(saved.get("daily_jobs"), _posted_job())
	$PartyStrip.inspect_requested.connect(_inspect_member)
	$PartyStrip.card_input.connect(_on_map_input)
	$MemberStats.slot_requested.connect(_open_gear)
	$MemberStats/Close.pressed.connect(_close_field_menu)
	$MemberStats.gui_input.connect(_on_stats_backdrop)
	$PartyStrip.setup(party)
	if rescue_seen:
		var location: String = saved.get("location", "guild")
		_enter_guild(saved.get("guild", {}), location in ["town", "wood", "mountain", "den", "beach"])
		if location == "town":
			_enter_town(saved.get("town", {}))
		elif location in ["wood", "mountain", "den", "beach"]:
			_enter_wood(true)
			if location == "beach":
				_enter_beach(true)
			elif location != "wood":
				_enter_mountain(true)
			if location == "den":
				_enter_den(true)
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
	if slot_number == 0 or battle or mode in [Mode.ENCOUNTER, Mode.SLEEP]:
		return true
	var location := "guild" if rescue_seen else "opening"
	if field == guild and guild and guild.room in Guild.TOWN_ROOMS:
		location = "house"
	elif field == town:
		location = "town"
	elif field == beach:
		location = "beach"
		beach_outing = beach.snapshot()
	elif field == den:
		location = "den"
		den_outing = den.snapshot()
	elif field == mountain:
		location = "mountain"
		mountain_outing = mountain.snapshot()
	elif field == forest and forest.revisit:
		location = "wood"
		outing = forest.snapshot()
	return profile.save_story(slot_number, {
		"difficulty": difficulty, "adaptive_rating": adaptive_rating,
		"location": location, "assignment": assignment, "outing": outing,
		"job": job, "mountain_outing": mountain_outing, "den_outing": den_outing,
		"beach_outing": beach_outing, "daily_jobs": daily_jobs,
		"town": {"cell": town.cell, "cat": town.cat_cell, "facing": town.facing, "followers": town.follower_cells()} if field == town else {},
		"line": line, "party": party.snapshot(),
		"forest": {"last_gelatin_day": forest.last_gelatin_day} if rescue_seen else forest.snapshot(),
		"rescue_seen": rescue_seen, "femme_state": femme_state,
		"femme_defeated_day": femme_defeated_day,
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
	dialogue.show_line(cue.text, cue.voice, cue.get("has_choice", false))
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
			if $Dialogue/Choices.visible:
				return
			if not guild_lines.is_empty():
				_next_guild_line()
			elif battle:
				dialogue.hide()
				$BossShade.hide()
				boss_dialogue_finished.emit()
			elif femme_event and not femme_event.resolved:
				femme_state = FemmeState.CHALLENGED
				mode = Mode.WALK
				dialogue.hide()
				_start_battle(femme_event.nurse)
			else:
				if hall_event:
					hall_event.leave()
					hall_event = null
				_explore()


func _explore() -> void:
	choice_actions.clear()
	$Dialogue/Line.offset_right = 650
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
	_open_field_menu($MemberStats)
	$MemberStats.open_for(party, character)


func _open_gear(character: int, slot: StoryItem.GearSlot) -> void:
	$MemberStats.hide()
	$BagMenu.open_gear(party, character, slot)


func _on_stats_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_field_menu()


func _open_field_menu(menu: Control, selling := false) -> void:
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
		$BagMenu.open_for(party, selling)
	elif menu == $CraftingMenu:
		var shop := StoryParty.Shop.BLACKSMITH if guild.room == Guild.BLACKSMITH else StoryParty.Shop.APOTHECARY
		$CraftingMenu.open_for(party, shop, guild.host.texture)
	elif menu == $MissionBoard:
		$MissionBoard.open_for(party.day, daily_jobs, assignment, job)
	elif menu == $Controls:
		menu_opener = $Help
		$Controls.show()
		$Controls/Card/Close.grab_focus()


func _close_field_menu() -> void:
	if $BagMenu.visible and $BagMenu.gear_slot != StoryItem.GearSlot.NONE:
		$BagMenu.hide()
		$MemberStats.open_for(party, $BagMenu.gear_member, $BagMenu.gear_slot)
		return
	$BagMenu.hide()
	$CraftingMenu.hide()
	$MissionBoard.hide()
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
	if mode in [Mode.ENCOUNTER, Mode.WAKE, Mode.SLEEP]:
		get_viewport().set_input_as_handled()
		return
	var bag_shortcut: bool = event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo
	if mode == Mode.FIELD_MENU:
		if event.is_action_pressed(&"ui_cancel") or ($BagMenu.visible and bag_shortcut):
			_close_field_menu()
			get_viewport().set_input_as_handled()
		elif $MissionBoard.visible:
			$MissionBoard.handle_input(event)
		elif $CraftingMenu.visible:
			$CraftingMenu.handle_input(event)
		return
	if mode == Mode.MESSAGE and $Dialogue/Choices.visible:
		_choice_input(event)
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


func _on_boss_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_advance()


func _is_mission_boss() -> bool:
	var area := field as EncounterField
	# The Giant Crab also appears on free trips and during other jobs.
	return area and opponent == area.boss and assignment == Assignment.ACTIVE and (area != beach or job == Job.BEACH)


func _start_battle(enemy: OverworldMonster, opening := StoryBattleRound.Opening.NEUTRAL) -> void:
	if mode != Mode.WALK:
		return
	_save_checkpoint()
	$SaveExit.hide()
	$PartyStrip.hide()
	$Bag.hide()
	mode = Mode.ENCOUNTER
	forest_music.stream_paused = true
	if field == mountain:
		mountain.set_ambience(false)
	field.exploring = false
	field.held.clear()
	swipe_start = Vector2.INF
	opponent = enemy
	transition = enemy.transition.instantiate()
	add_child(transition)
	transition.play(&"cover")
	await transition.animation_finished

	battle = Battle.instantiate()
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	battle.party = party
	if femme_event:
		femme_event.configure_battle(battle, party)
	battle.difficulty = StoryDifficulty.new(difficulty, battle.party, adaptive_rating)
	battle.allow_kuro_rescue = rescue_seen
	battle.encounter = enemy.encounter
	battle.enemy_title = enemy.title
	if field == mountain:
		battle.encounter_title = "Mountain encounter"
	elif field == den:
		battle.encounter_title = "Cave encounter"
	elif field == beach:
		battle.encounter_title = "Beach encounter"
	battle.ends_opening = not forest.revisit and enemy.name == EMBER
	battle.enemy_health = enemy.health
	var has_intro := false
	if _is_mission_boss():
		guild_lines = MissionBoss.intro(job, enemy, party)
		has_intro = not guild_lines.is_empty()
	if not has_intro:
		battle.opening = opening
	battle.enemy_frames = enemy.battler
	battle.finished.connect(_finish_battle, CONNECT_ONE_SHOT)
	$Window.hide()
	dialogue.hide()
	$Help.hide()
	add_child(battle)
	if has_intro:
		move_child(battle, $BossShade.get_index())
	transition.play(&"reveal")
	await transition.animation_finished
	transition.queue_free()
	transition = null
	if has_intro:
		$BossShade.show()
		_next_guild_line()
		await boss_dialogue_finished
		battle.finish_intro(opening)
	battle.process_mode = Node.PROCESS_MODE_INHERIT
	mode = Mode.BATTLE


func _finish_battle(victory: bool) -> void:
	if difficulty == StoryDifficulty.Mode.ADAPTIVE:
		adaptive_rating = battle.difficulty.next_rating(battle.round_data)
	if femme_event:
		if victory:
			femme_state = FemmeState.DEFEATED
			femme_defeated_day = party.day
		guild_lines = femme_event.outcome(victory, battle.party, party)
		battle.queue_free()
		battle = null
		opponent = null
		$Window.show()
		forest_music.stream_paused = false
		_next_guild_line()
		_save_checkpoint()
		return
	var rescue: bool = battle.ends_opening
	var notice := ""
	var area := field as EncounterField
	if victory:
		party.coins += battle.round_data.gold
		for item: StringName in battle.round_data.drops:
			party.add_item(item, battle.round_data.drops[item])
	if victory or rescue or battle.round_data.state == ClassicRound.State.FLED:
		area.remove_enemy(opponent)
		if forest.revisit:
			if _is_mission_boss():
				assignment = Assignment.REPORT
				notice = "That’s the last one! Let’s tell the Guild|mas|ter."
			elif area.reveal_boss():
				if area == beach:
					notice = "Ku|ro, look at those claws! A gi|ant crab just came a|shore!"
				elif area == den:
					notice = "Hear that growl? The bear’s at the back of the cave!"
				elif area == mountain:
					notice = "An al|pha wolf! Up by the den!"
				else:
					notice = "Ku|ro, look! A red slime in the south clear|ing!"
			_update_objective()
		else:
			_sync_marks()
		area.place_party(area.cell, area.cat_cell, area.follower_cells())
	else:
		area.retreat_from(opponent)
	battle.queue_free()
	battle = null
	opponent = null
	if rescue:
		_play_rescue()
		_save_checkpoint()
		return
	$Window.show()
	forest_music.stream_paused = false
	if field == mountain:
		mountain.set_ambience(true)
	_explore()
	if notice:
		_guild_message(notice)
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


func _enter_guild(saved: Dictionary, outdoors := false) -> void:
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
	# Outdoor saves also build the Guild, but the party hasn't entered it.
	if not outdoors and saved.get("room") not in Guild.TOWN_ROOMS:
		party.rest_at_guild()
	guild = GuildScene.instantiate()
	guild.party = party
	guild.market_open = assignment in [Assignment.REPORT, Assignment.COMPLETE]
	field = guild
	if not outdoors:
		_play_field_music()
	$Window/View.add_child(guild)
	guild.room_changed.connect(_on_room_changed)
	guild.inspected.connect(_guild_message)
	guild.manga_offered.connect(_offer_manga)
	guild.talked_to_stoica.connect(_meet_stoica)
	guild.talked_to_host.connect(_meet_host)
	guild.talked_to_master.connect(_meet_master)
	guild.changed.connect(_save_checkpoint)
	guild.invite_requested.connect(_offer_invitation)
	guild.bench_used.connect(_open_field_menu.bind($BagMenu, true))
	$BagMenu.display_changed.connect(guild.refresh_bench)
	$BagMenu.display_changed.connect(_save_checkpoint)
	guild.bed_used.connect(_offer_sleep)
	guild.visitor_met.connect(_meet_visitor)
	guild.board_read.connect(_read_board)
	guild.exited.connect(_enter_town)
	guild.set_block_signals(outdoors)
	guild.start(saved)
	guild.set_block_signals(false)
	if outdoors:
		return
	if mode == Mode.WAKE:
		guild.woke_up.connect(_on_wake, CONNECT_ONE_SHOT)
		$Title.text = guild.room
		_save_checkpoint()


func _show_guild_header() -> void:
	for mark in [$GreenMark, $BlueMark, $RedMark]:
		mark.hide()
	$Encounters.text = "ADVENTURERS’ GUILD"
	var crest := AtlasTexture.new()
	crest.atlas = preload("res://assets/overworld/southgate/guild.png")
	crest.region = Rect2(96, 48, 32, 32)
	$Woodcut/Fir.texture = crest
	$Woodcut/Fir.position = Vector2(3, 5)
	$Woodcut/Fir.size = Vector2(56, 56)
	$Title.add_theme_font_size_override("font_size", 36)


func _patricia_due() -> bool:
	return femme_state == FemmeState.DEFEATED and party.day > femme_defeated_day \
			and not party.skills_for(StoryParty.Character.PATRICIA)


func _update_guild_objective() -> void:
	if assignment == Assignment.REPORT:
		$Encounters.text = "REPORT TO GUILDMASTER"
	elif assignment == Assignment.COMPLETE:
		$Encounters.text = "SLEEP IN YUI’S BED"
	else:
		$Encounters.text = "DAY %d  /  %s" % [party.day, StoryParty.coin_text(party.coins).to_upper()]


func _on_room_changed(title: String) -> void:
	if title == Guild.HOLT_HOUSE:
		$Woodcut/Fir.texture = preload("res://assets/overworld/southgate/axe.png")
	elif guild.host:
		$Woodcut/Fir.texture = guild.host.texture
	_update_guild_objective()
	$Title.text = title
	# An interrupted introduction restarts until the recruit is in the saved roster.
	var entering := mode != Mode.WAKE or femme_state in [FemmeState.INTRO, FemmeState.CHALLENGED]
	if title == Guild.HALL and _patricia_due():
		var arrival := PatriciaEvent.new()
		hall_event = arrival
		guild.add_child(arrival)
		guild_lines = arrival.intro()
	elif entering and title == Guild.HALL and party.day in [5, 6, 7] and femme_state != FemmeState.DEFEATED:
		hall_event = FemmeEvent.new()
		guild.add_child(hall_event)
		if femme_state == FemmeState.UNSEEN:
			femme_state = FemmeState.INTRO
		guild_lines = femme_event.intro(femme_state == FemmeState.CHALLENGED)
	if hall_event:
		$PartyStrip.hide()
		$SaveExit.hide()
		_next_guild_line()
	else:
		_explore()
	_save_checkpoint()


func _on_wake() -> void:
	$PartyStrip.show()
	$SaveExit.visible = slot_number > 0
	_guild_message("Up, Ku|ro! We’re in the Beast Di|vi|sion now! Let’s go get Sto|i|ca.")
	_save_checkpoint()


func _guild_message(text: String) -> void:
	guild_lines.assign([{"text": text}])
	_next_guild_line()


func _next_guild_line() -> void:
	var cue: Dictionary = guild_lines.pop_front()
	if cue.has("action"):
		cue.action.call()
	var speaker: String = cue.get("speaker", "YUI")
	$Dialogue/Speaker.text = speaker
	match speaker:
		"PARTY":
			guild.invite(cue.recruit)
			$Dialogue/Portrait.texture = preload("res://game/board/board.gd").NORMAL[cue.recruit - 1]
			cue.voice = null
		"PATRICIA":
			$Dialogue/Portrait.texture = preload("res://assets/blocks/patricia.png")
			cue.voice = Dialogue.PATRICIA
		"STOICA":
			$Dialogue/Portrait.texture = preload("res://assets/blocks/stoica.png")
			cue.voice = Dialogue.STOICA
		"GUILDMASTER":
			$Dialogue/Portrait.texture = preload("res://assets/overworld/southgate/guildmaster_portrait.png")
			cue.voice = Dialogue.MASTER
		_ when cue.has("portrait"):
			$Dialogue/Portrait.texture = cue.portrait
			cue.voice = null
		_:
			$Dialogue/Portrait.texture = preload("res://assets/blocks/yui.png")
			cue.voice = cue.get("voice", Dialogue.CURIOUS)
	dialogue.position.y = 120 if hall_event or (field == guild and guild.cell.y >= 6) else 511
	mode = Mode.MESSAGE
	_message(cue)


func _offer(text: String, accept: String, action: Callable, decline := "Later") -> void:
	_show_choices({"text": text}, [accept, decline], [action, _explore])


func _show_choices(cue: Dictionary, labels: Array, actions: Array) -> void:
	choice_actions.assign(actions)
	var choices := $Dialogue/Choices as GridContainer
	choices.columns = 2 if labels.size() > 2 else 1
	choices.offset_left = 548 if choices.columns == 2 else 661
	$Dialogue/Line.offset_right = choices.offset_left - 11
	for option in choices.get_children():
		option.visible = option.get_index() < labels.size()
		if option.visible:
			option.text = labels[option.get_index()]
	cue.has_choice = true
	guild_lines.assign([cue])
	_next_guild_line()


func _baker_line(text: String) -> Dictionary:
	return {"speaker": "BAKER", "text": text, "portrait": preload("res://assets/overworld/southgate/baker.png")}


func _meet_baker() -> void:
	var order := party.bakery_order
	if order != &"":
		if party.day < party.bakery_ready_day:
			guild_lines.assign([_baker_line("Your %s jel|ly’s still set|ting. Come back to|mor|row!" % StoryParty.DYES[order].to_lower())])
		elif party.collect_jelly():
			_save_checkpoint()
			guild_lines.assign([
				_baker_line("Some|thing went wrong with the rec|i|pe. It grew a fuse."),
				_baker_line("Here’s your %s. At least I got the col|or right!" % StoryParty.ITEM_DATABASE[order].display_name),
			])
		else:
			guild_lines.assign([_baker_line("Your bag’s full! I’ll keep it here. Far from the ov|en.")])
	elif party.item_count(&"gelatin") == 0:
		guild_lines.assign([_baker_line("Bring me one Gel|a|tin and I’ll make you a star-shaped jel|ly!")])
	else:
		_show_choices(_baker_line("Spare one Gel|a|tin? I’ll make you a star-shaped jel|ly!"), ["Give Gelatin", "Later"], [_pick_dye, _explore])
		return
	_next_guild_line()


func _pick_dye() -> void:
	var actions: Array[Callable] = []
	for dye in StoryParty.DYES:
		actions.append(_order_jelly.bind(dye))
	_show_choices(_baker_line("What col|or dye shall I use?"), StoryParty.DYES.values(), actions)


func _order_jelly(dye: StringName) -> void:
	if not party.order_jelly(dye):
		_meet_baker()
		return
	_save_checkpoint()
	guild_lines.assign([_baker_line("%s it is! Come back to|mor|row. Now, which jar was the sug|ar?" % StoryParty.DYES[dye])])
	_next_guild_line()


func _offer_manga() -> void:
	_offer("My mag|i|cal girl man|ga! Should I take one?", "Take one", _take_manga, "Leave it")


func _meet_bram() -> void:
	var portrait := town.bram.sprite_frames.get_frame_texture(&"idle_down", 0)
	guild_lines.assign([
		{"speaker": "BRAM", "portrait": portrait, "text": "Folks in the towns in|side the in|ner walls look down on South|gate."},
		{"speaker": "BRAM", "portrait": portrait, "text": "Just ’cause we’re on the king|dom’s edge! Who do they think guards it?"},
	])
	_next_guild_line()


func _meet_host() -> void:
	var portrait := guild.host.texture
	match guild.room:
		Guild.BAKERY:
			_meet_baker()
		Guild.APOTHECARY, Guild.BLACKSMITH:
			_open_field_menu($CraftingMenu)
		Guild.HOLT_HOUSE:
			var complaint := "Blast those Al|der|fall slimes! A lum|ber|jack shouldn’t have to peel his logs a|part!"
			if job == Job.SLIMES and assignment in [Assignment.REPORT, Assignment.COMPLETE]:
				complaint = "Slimes gone? Good. Now help me pry my axe off my boot."
			_meet_visitor("HOLT", complaint, portrait)
		Guild.NORA_HOUSE:
			guild_lines.assign([
				{"speaker": "NORA", "portrait": portrait, "text": "It all start|ed with one lit|tle fern. Now I’m run|ning out of win|dow|sills!"},
				{"speaker": "NORA", "portrait": portrait, "text": "My hus|band The|o plays ball with the kids out front now. See that bent frond? That’s why."},
			])
			_next_guild_line()
		Guild.BEN_HOUSE:
			guild_lines.assign([
				{"speaker": "BEN", "portrait": portrait, "text": "Ev|er since the Guild got so pop|u|lar, ad|ven|tur|ers have been pour|ing in|to town."},
				{"speaker": "BEN", "portrait": portrait, "text": "Do they all have to clank past my win|dow at dawn?"},
				{"speaker": "BEN", "portrait": portrait, "text": "Well… as long as I’m up, I could ask I|ris out for break|fast."},
			])
			_next_guild_line()
		Guild.IRIS_HOUSE:
			guild_lines.assign([
				{"speaker": "IRIS", "portrait": portrait, "text": "Ben and I have been friends since we were kids. We used to trade pressed leaves."},
				{"speaker": "IRIS", "portrait": portrait, "text": "I tucked a heart-shaped one in his book this time. Too sub|tle?"},
			])
			_next_guild_line()


func _meet_visitor(role: String, text: String, portrait: Texture2D) -> void:
	guild_lines.assign([{"speaker": role, "text": text, "portrait": portrait}])
	_next_guild_line()


func _offer_invitation(character: int) -> void:
	_offer("Ask %s to join the par|ty?" % StoryParty.NAMES[character], "Invite", _invite.bind(character))


func _invite(character: int) -> void:
	guild.invite(character)
	_guild_message("%s joined the par|ty!" % StoryParty.NAMES[character])


func _offer_sleep() -> void:
	var text := "Sleep un|til morn|ing?"
	if not party.display.is_empty():
		text += " The goods on the bench will sell for %s." % StoryParty.coin_text(party.display_value())
	_offer(text, "Sleep", _sleep)


func _sleep() -> void:
	_save_checkpoint()
	mode = Mode.SLEEP
	dialogue.hide()
	$SaveExit.hide()
	$PartyStrip.hide()
	party.dismiss_companions()
	guild.woke_up.connect(_morning, CONNECT_ONE_SHOT)
	guild.sleep()


func _morning() -> void:
	var earnings := party.sleep()
	if assignment == Assignment.COMPLETE:
		assignment = Assignment.AVAILABLE
		job = Job.SLIMES
		beach_outing = {}
		den_outing = {}
		mountain_outing = {}
		outing = {}
		guild.market_open = false
	daily_jobs = Missions.draw(daily_jobs, _posted_job())
	_on_room_changed(guild.room)
	var text := "Day %d • " % party.day
	if earnings:
		text += "We sold our goods for %s! " % StoryParty.coin_text(earnings)
	match assignment:
		Assignment.AVAILABLE:
			if _patricia_due():
				text += "Ku|ro, some|one’s down|stairs! Let’s go see."
			elif party.skills_for(StoryParty.Character.PATRICIA):
				text += "Let’s get the girls and check the board!"
			else:
				text += "Let’s ask Sto|i|ca in her room, then check the board."
		Assignment.ACTIVE:
			match job:
				Job.BEAR: text += "Back to Bear Cave!"
				Job.BEACH: text += "Back to Shell|bell Beach!"
				Job.WOLVES: text += "Back to White Wolf Moun|tain!"
				Job.SLIMES: text += "Back to Al|der|fall Wood!"
		Assignment.REPORT:
			text += "We still need to see the Guild|mas|ter."
	_guild_message(text)


func _choice_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	var code: Key = event.keycode if event is InputEventKey else KEY_NONE
	if event.is_action(&"ui_cancel") or button == JOY_BUTTON_B:
		_explore()
	else:
		var choices := $Dialogue/Choices as GridContainer
		var focused := get_viewport().gui_get_focus_owner()
		var index := focused.get_index() if focused and focused.get_parent() == choices else 0
		var columns := choices.columns
		if code in [KEY_W, KEY_UP] or button == JOY_BUTTON_DPAD_UP:
			index -= columns
		elif code in [KEY_S, KEY_DOWN] or button == JOY_BUTTON_DPAD_DOWN:
			index += columns
		elif code in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT] or button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			if columns == 2:
				index ^= 1
		elif event.is_action(&"ui_accept") or button == JOY_BUTTON_A or code in [KEY_X, KEY_Z]:
			_select_choice(index)
			get_viewport().set_input_as_handled()
			return
		else:
			return
		choices.get_child(posmod(index, choice_actions.size())).grab_focus()
	get_viewport().set_input_as_handled()


func _select_choice(index: int) -> void:
	if index < choice_actions.size():
		var action := choice_actions[index]
		choice_actions.clear()
		action.call()


func _posted_job() -> int:
	return -1 if assignment == Assignment.AVAILABLE else job


func _accept_job(selected: int) -> void:
	if not $MissionBoard.visible or assignment != Assignment.AVAILABLE or selected not in daily_jobs:
		return
	_close_field_menu()
	job = selected
	beach_outing = {}
	den_outing = {}
	mountain_outing = {}
	assignment = Assignment.ACTIVE
	outing = {}
	_save_checkpoint()
	if job == Job.BEACH:
		_guild_message("Head south through Al|der|fall Wood. Clear the beach to draw out the Gi|ant Crab!")
	elif job == Job.BEAR:
		_guild_message("Go east in Al|der|fall Wood. Clear the low|er cave to draw out the bear!")
	elif wolf_job:
		_guild_message("South gate, then east in Al|der|fall Wood. Clear the pack to draw out the al|pha!")
	elif party.is_active(StoryParty.Character.STOICA) or party.is_active(StoryParty.Character.PATRICIA):
		_guild_message("Job ac|cept|ed! South gate, then straight down the trail.")
	else:
		_guild_message("Job ac|cept|ed! I can ask Sto|i|ca in her room or head south with Ku|ro.")


func _take_manga() -> void:
	if party.add_item(&"magical_girl_manga"):
		_save_checkpoint()
		_guild_message("Vol|ume sev|en goes in the bag. I love the part with the cat!")
	else:
		_guild_message("My bag’s full. I’ll come back for it.")


func _meet_stoica() -> void:
	var count := "four" if party.skills_for(StoryParty.Character.PATRICIA) else "three"
	guild_lines.assign([
		{"text": "Sto|i|ca! Ready for our first job as a team?", "voice": Dialogue.BRIGHT},
		{"speaker": "STOICA", "text": "I had to change the form. It on|ly had room for one name."},
		{"text": "You made room for me?"},
		{"speaker": "STOICA", "text": "I made room for %s. Your cat signed in ink." % count},
		{"speaker": "PARTY", "text": "Sto|i|ca joined the par|ty.", "recruit": StoryParty.Character.STOICA},
	])
	_next_guild_line()


func _meet_master() -> void:
	if assignment == Assignment.ACTIVE:
		var hint := "Take the south gate to Al|der|fall. Watch out for the red one!"
		if job == Job.BEAR:
			hint = "Poi|son eats your blocks! Take Gel|a|tin to the low|er cave to cure it."
		elif job == Job.BEACH:
			hint = "Head south through Al|der|fall. Watch your bag when the sea|gulls swoop!"
		elif wolf_job:
			hint = "Head east in Al|der|fall. If a wolf draws blood, use a Ban|dage!"
		guild_lines.assign([{"speaker": "GUILDMASTER", "text": hint}])
		_next_guild_line()
		return
	if assignment == Assignment.REPORT:
		var result := "Make room in your bag for two Gel|a|tin, then come see me."
		var gold: int = Missions.JOBS[job].get("gold", 0)
		if gold:
			party.coins += gold
			var place := "beach" if job == Job.BEACH else "cave"
			result = "The %s is safe! Here’s your %d gold. Sleep for a new job." % [place, gold]
		elif party.add_item(&"gelatin", Missions.GELATIN):
			result = "Two Gel|a|tin! Sell them on the bench by the win|dow, or keep them. Sleep for a new job."
		else:
			guild_lines.assign([{"speaker": "GUILDMASTER", "text": result}])
			_next_guild_line()
			return
		assignment = Assignment.COMPLETE
		$Encounters.text = "SLEEP IN YUI’S BED"
		_save_checkpoint()
		guild_lines.assign([{"speaker": "GUILDMASTER", "text": result}])
		_next_guild_line()
		return
	if assignment == Assignment.COMPLETE:
		guild_lines.assign([{"speaker": "GUILDMASTER", "text": "Your friends are up|stairs. Ask them in their rooms when you’re ready to head out."}])
	elif party.skills_for(StoryParty.Character.PATRICIA):
		guild_lines.assign([
			{"speaker": "GUILDMASTER", "text": "Pa|tri|cia tied a rib|bon round ev|ery lunch I packed this morn|ing."},
			{"speaker": "GUILDMASTER", "text": "Yours is the one with the lit|tle silk ros|es. She made me write that down."},
		])
	elif party.is_active(StoryParty.Character.STOICA):
		guild_lines.assign([
			{"speaker": "GUILDMASTER", "text": "Ha! The whole Beast Di|vi|sion! First time I’ve packed two lunch|es for that lot."},
			{"speaker": "GUILDMASTER", "text": "If ei|ther of you gets hurt, come straight home. I’ll fetch the blast|ed hen my|self!"},
		])
	else:
		guild_lines.assign([
			{"speaker": "GUILDMASTER", "text": "Morn|ing, Yu|i! A hot roll for our new|est mem|ber! Ku|ro’s had two."},
			{"speaker": "GUILDMASTER", "text": "I sent one up to Sto|i|ca in her room. She counts cof|fee as break|fast."},
		])
	_next_guild_line()


func _read_board() -> void:
	if not party.skills_for(StoryParty.Character.STOICA):
		_guild_message("A lost hen… and slimes! I’ll get Sto|i|ca from her room up|stairs.")
		return
	_open_field_menu($MissionBoard)


func _connect_forest() -> void:
	forest.party = party
	forest.reached_enemy.connect(_start_battle)
	forest.reached_rockfall.connect(_at_rocks)
	forest.found_gelatin.connect(_on_found_gelatin)
	forest.returned_to_town.connect(_enter_town)
	forest.reached_mountain.connect(_enter_mountain)
	forest.reached_beach.connect(_enter_beach)
	forest.inspected.connect(_guild_message)


func _switch_field(next: Field) -> void:
	field.exploring = false
	if next != field:
		next.held.assign(field.held)
		field.held.clear()
	field.hide()
	field.process_mode = Node.PROCESS_MODE_DISABLED
	forest.camera.enabled = next == forest
	if beach:
		beach.camera.enabled = next == beach
	if mountain:
		mountain.camera.enabled = next == mountain
		mountain.set_ambience(next == mountain)
	if den:
		den.camera.enabled = next == den
	if town:
		town.camera.enabled = next == town
	$Window/View/Void.visible = next == guild
	if next == guild:
		$Window/View.canvas_transform = Transform2D.IDENTITY
	field = next
	field.show()
	field.process_mode = Node.PROCESS_MODE_INHERIT
	_play_field_music()


func _play_field_music() -> void:
	if field == mountain or field == den:
		forest_music.stop()
		return
	var music := preload("res://assets/audio/music/peaceful_village.ogg")
	if field == forest:
		music = preload("res://assets/audio/music/spirit_forest.ogg")
	if forest_music.stream != music or not forest_music.playing:
		forest_music.stream = music
		forest_music.play()


func _enter_town(saved := {}) -> void:
	var from_wood := field == forest
	if from_wood:
		if assignment != Assignment.ACTIVE or job != Job.BEACH:
			beach_outing = {}
		if beach:
			beach.queue_free()
			beach = null
		outing = forest.snapshot() if assignment == Assignment.ACTIVE and job == Job.SLIMES else {}
		if assignment != Assignment.ACTIVE or job != Job.BEAR:
			den_outing = {}
		if den:
			den.queue_free()
			den = null
		if assignment != Assignment.ACTIVE or not wolf_job:
			mountain_outing = {}
		if mountain:
			mountain.queue_free()
			mountain = null
	if not town:
		town = TownScene.instantiate()
		town.party = party
		town.entered_house.connect(_visit_house)
		town.entered_guild.connect(_return_to_hall)
		town.left_kingdom.connect(_enter_wood)
		town.inspected.connect(_guild_message)
		town.talked_to_bram.connect(_meet_bram)
		town.townsperson_met.connect(_meet_visitor)
		$Window/View.add_child(town)
	var door := Town.GUILD
	if field == guild and guild.room in Guild.TOWN_ROOMS:
		door = Town.HOUSES.find_key(guild.room)
		_show_guild_header()
	_switch_field(town)
	var start := Town.FROM_WOOD if from_wood else door + Vector2i.DOWN
	town.facing = saved.get("facing", Vector2i.UP if from_wood else Vector2i.DOWN)
	town.cat_facing = town.facing
	town.place_party(saved.get("cell", start), saved.get("cat", start + Vector2i.RIGHT), saved.get("followers", []))
	$Title.text = "Southgate"
	_update_objective()
	_explore()
	_save_checkpoint()


func _visit_house(title: String) -> void:
	_switch_field(guild)
	guild.visit_house(title)


func _return_to_hall() -> void:
	_switch_field(guild)
	_show_guild_header()
	party.rest_at_guild()
	party.dismiss_companions()
	guild.market_open = assignment in [Assignment.REPORT, Assignment.COMPLETE]
	guild.return_to_hall()


func _enter_wood(resuming := false) -> void:
	var last_gelatin_day := forest.last_gelatin_day
	forest.queue_free()
	forest = ForestScene.instantiate()
	forest.revisit = true
	forest.on_assignment = assignment == Assignment.ACTIVE and job == Job.SLIMES
	_connect_forest()
	$Window/View.add_child(forest)
	if not outing.is_empty():
		forest.restore(outing)
		if not resuming:
			forest.arrive_from_town()
	# An older assignment snapshot may predate the latest pickup or its save migration.
	forest.last_gelatin_day = last_gelatin_day
	_show_wood()
	if not resuming:
		_save_checkpoint()


func _show_wood() -> void:
	_switch_field(forest)
	$Woodcut/Fir.texture = preload("res://assets/overworld/monsters/slime_green.tres").get_frame_texture(&"idle_down", 0)
	$Title.add_theme_font_size_override("font_size", 36)
	$Title.text = "Alderfall Wood"
	_update_objective()
	_explore()


func _enter_beach(resuming := false) -> void:
	outing = forest.snapshot()
	if not beach:
		beach = BeachScene.instantiate()
		beach.party = party
		beach.reached_enemy.connect(_start_battle)
		beach.returned_to_wood.connect(_return_from_beach)
		$Window/View.add_child(beach)
		if not beach_outing.is_empty():
			beach.restore(beach_outing)
	if not resuming:
		beach.arrive()
	_switch_field(beach)
	$Woodcut/Fir.texture = preload("res://assets/overworld/monsters/sand_crab.tres").get_frame_texture(&"idle_down", 0)
	$Title.add_theme_font_size_override("font_size", 32)
	$Title.text = "Shellbell Beach"
	_update_objective()
	_explore()
	if not resuming:
		_save_checkpoint()


func _return_from_beach() -> void:
	beach_outing = beach.snapshot()
	forest.facing = Vector2i.UP
	forest.cat_facing = forest.facing
	forest.place_party(Vector2i(14, 37), Vector2i(14, 38))
	_show_wood()
	_save_checkpoint()


func _on_mountain_inspected(text: String) -> void:
	_guild_message(text)
	_save_checkpoint()


func _return_from_mountain() -> void:
	mountain_outing = mountain.snapshot()
	forest.facing = Vector2i.LEFT
	forest.cat_facing = forest.facing
	forest.place_party(Vector2i(26, 10), Vector2i(27, 10))
	_show_wood()
	_save_checkpoint()


func _enter_mountain(resuming := false) -> void:
	outing = forest.snapshot()
	if not mountain:
		mountain = MountainScene.instantiate()
		mountain.party = party
		mountain.on_assignment = wolf_job and assignment == Assignment.ACTIVE
		mountain.reached_enemy.connect(_start_battle)
		mountain.returned_to_wood.connect(_return_from_mountain)
		mountain.entered_den.connect(_enter_den)
		mountain.inspected.connect(_on_mountain_inspected)
		$Window/View.add_child(mountain)
		if not mountain_outing.is_empty():
			mountain.restore(mountain_outing)
	if not resuming:
		mountain.arrive_from_wood()
	_show_mountain()
	if not resuming:
		_save_checkpoint()


func _show_mountain() -> void:
	_switch_field(mountain)
	$Woodcut/Fir.texture = preload("res://assets/overworld/monsters/wolf.tres").get_frame_texture(&"idle_down", 0)
	$Title.add_theme_font_size_override("font_size", 25)
	$Title.text = "White Wolf Mountain"
	_update_objective()
	_explore()


func _enter_den(resuming := false) -> void:
	mountain_outing = mountain.snapshot()
	if not den:
		den = DenScene.instantiate()
		den.party = party
		den.on_assignment = job == Job.BEAR and assignment == Assignment.ACTIVE
		den.reached_enemy.connect(_start_battle)
		den.left_den.connect(_leave_den)
		$Window/View.add_child(den)
		if not den_outing.is_empty():
			den.restore(den_outing)
	if not resuming:
		den.arrive()
	_switch_field(den)
	$Woodcut/Fir.texture = preload("res://assets/overworld/monsters/bear.tres").get_frame_texture(&"idle_down", 0)
	$Title.add_theme_font_size_override("font_size", 36)
	$Title.text = "Bear Cave"
	_update_objective()
	_explore()
	_save_checkpoint()


func _leave_den() -> void:
	den_outing = den.snapshot()
	mountain.facing = Vector2i.DOWN
	mountain.cat_facing = mountain.facing
	mountain.place_party(Mountain.DEN_MOUTH + Vector2i.DOWN * 2, Mountain.DEN_MOUTH + Vector2i.DOWN)
	_show_mountain()
	_save_checkpoint()


func _update_objective() -> void:
	if assignment == Assignment.REPORT and (field != beach or job == Job.BEACH):
		$Encounters.text = "REPORT TO GUILDMASTER"
	elif field == beach:
		if beach.boss in beach.enemies:
			$Encounters.text = "DEFEAT THE GIANT CRAB"
		elif beach.enemies.is_empty():
			$Encounters.text = "BEACH CLEAR  /  WOOD NORTH"
		else:
			$Encounters.text = "MONSTERS LEFT  /  %d" % beach.target_count()
	elif field == den:
		if den.boss in den.enemies:
			$Encounters.text = "DEFEAT THE BEAR"
		else:
			$Encounters.text = "MONSTERS LEFT  /  %d" % den.target_count()
	elif field == mountain:
		if job == Job.BEAR and assignment == Assignment.ACTIVE:
			$Encounters.text = "ENTER THE LOWER CAVE"
		elif mountain.boss in mountain.enemies:
			$Encounters.text = "DEFEAT THE ALPHA WOLF"
		else:
			$Encounters.text = "WOLVES LEFT  /  %d" % mountain.target_count()
	elif assignment == Assignment.ACTIVE:
		if job == Job.BEACH and field == forest:
			$Encounters.text = "SHELLBELL BEACH  /  SOUTH"
		elif job != Job.SLIMES and field == forest:
			$Encounters.text = "WHITE WOLF MT.  /  EAST"
		elif field == town:
			$Encounters.text = "ALDERFALL  /  SOUTH GATE"
		elif forest.boss in forest.enemies:
			$Encounters.text = "DEFEAT THE RED SLIME"
		else:
			$Encounters.text = "SLIMES LEFT  /  %d" % forest.target_count()
	else:
		$Encounters.text = "SOUTH GATE  /  ALDERFALL" if field == town else "SLIMES LEFT  /  %d" % forest.target_count()
