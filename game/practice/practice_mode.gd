extends Control

signal return_requested
signal fighting_changed(active: bool)

const Setup := preload("res://game/practice/practice_setup.gd")
const Catalog := Setup.Catalog
const UI := preload("res://game/practice/practice_ui.gd")
const Battle := preload("res://game/practice/practice_battle.tscn")
const PracticeBattle := preload("res://game/practice/practice_battle.gd")
const ALL := "All"

@onready var picker := $Page/Picker
@onready var preview := $Page/Picker/Preview
@onready var panel := $Page/Setup
@onready var setup: Setup = panel.setup

var battle: PracticeBattle
var cards: Dictionary[String, Button] = {}
var regions: Dictionary[String, Button] = {}
var candidates: Array[String] = []
var enemy := OverworldMonster.new()


func _ready() -> void:
	$Page.home = false
	add_child(enemy)
	enemy.hide()
	set_process(false)
	UI.style($Page/Back, UI.LILAC)
	UI.style(picker.get_node("Random"), UI.MINT)
	UI.style(picker.get_node("Configure"), UI.LILAC)
	UI.style(panel.get_node("Done"), UI.LILAC)
	for button in [$Page/Picker/Battle, $Page/Setup/Battle]:
		UI.style(button, UI.PINK, 21)
		button.add_theme_font_override("font", $Page/Title.get_theme_font("font"))
		button.pressed.connect(_start)
	$Page/Back.pressed.connect(_back)
	$Page/Picker/Random.pressed.connect(_random_enemy)
	$Page/Picker/Configure.pressed.connect(_show_setup)
	$Page/Setup/Done.pressed.connect(_show_picker)
	preview.add_theme_stylebox_override("panel", UI.Choice.paper(Color("#fff9f3"), UI.Choice.BORDERS[0], 20))
	for label in [$Page/Title, $Page/Hint, $Page/Picker/Preview/Name, $Page/Picker/Preview/Stats,
			$Page/Picker/Preview/Ability, $Page/Picker/Preview/Party, $Page/Picker/Preview/Region]:
		label.add_theme_color_override("font_color", UI.INK)
	_add_region(ALL)
	for title in Catalog.FOES:
		var foe: Dictionary = Catalog.FOES[title]
		if not regions.has(foe.region):
			_add_region(foe.region)
		var caption: String = ("♛  " if foe.get("boss", false) else "") + title
		var card := UI.button(%Enemies, caption, UI.LILAC, _select.bind(title), 14)
		card.toggle_mode = true
		card.custom_minimum_size.y = 60
		card.icon = foe.frames.get_frame_texture(&"idle_down", 0)
		card.expand_icon = true
		card.add_theme_constant_override("icon_max_width", 44)
		card.add_theme_constant_override("h_separation", 14)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.focus_neighbor_right = card.get_path_to($Page/Picker/Battle)
		card.focus_entered.connect(_select.bind(title))
		cards[title] = card
	_filter(ALL)
	cards[setup.opponent].grab_focus()


func _add_region(region: String) -> void:
	var tab := UI.button($Page/Picker/Regions, region, UI.MINT, _filter.bind(region))
	tab.toggle_mode = true
	regions[region] = tab


func _filter(region: String) -> void:
	for key in regions:
		regions[key].set_pressed_no_signal(key == region)
	candidates.clear()
	for title in cards:
		var include: bool = region == ALL or Catalog.FOES[title].region == region
		cards[title].visible = include
		if include:
			candidates.append(title)
	_select(setup.opponent if setup.opponent in candidates else candidates[0])
	$Page/Picker/Scroll.ensure_control_visible.call_deferred(cards[setup.opponent])


func _random_enemy() -> void:
	var pool := candidates.duplicate()
	if pool.size() > 1:
		pool.erase(setup.opponent)
	var title: String = pool.pick_random()
	_select(title)
	$Page/Picker/Scroll.ensure_control_visible(cards[title])


func _select(title: String) -> void:
	if title == setup.opponent and enemy.species == title:
		cards[title].set_pressed_no_signal(true)
		return
	cards[setup.opponent].set_pressed_no_signal(false)
	setup.opponent = title
	cards[title].set_pressed_no_signal(true)
	_preview()


func _preview() -> void:
	var title := setup.opponent
	var team := setup.make_party()
	setup.prepare_enemy(enemy, team)
	var tuning := StoryDifficulty.new(setup.difficulty, team, setup.rating)
	var rules := enemy.encounter
	var hp := tuning.apply(rules.duplicate(true), enemy.health)
	var foe: Dictionary = Catalog.FOES[title]
	var style := String(ClassicSettings.BattleMode.keys()[rules.battle_mode]).capitalize()
	if title == Catalog.FEMME:
		style = "Changes every 5 rises"
	preview.get_node("Name").text = title
	preview.get_node("Region").text = "%s%s   •   %s" % [foe.region, " boss" if foe.get("boss", false) else "", style]
	var portrait := $Page/Picker/Preview/Portrait as AnimatedSprite2D
	portrait.sprite_frames = enemy.battler
	portrait.play(&"idle_down")
	var width := enemy.battler.get_frame_texture(&"idle_down", 0).get_width()
	portrait.scale = Vector2.ONE * maxf(1.0, floorf(112.0 / width))
	preview.get_node("Stats").text = "%d HP     ATK %d     DEF %d     SPD %d" % [hp,
			tuning.enemy_level(rules, &"attack"), tuning.enemy_level(rules, &"defence"), tuning.enemy_level(rules, &"speed")]
	preview.get_node("Ability").text = Catalog.HINTS[rules.ability]
	var names := PackedStringArray()
	for member in Setup.MEMBERS:
		if setup.included(member):
			names.append(StoryParty.NAMES[member])
	preview.get_node("Party").text = "%s\n%s   •   %s" % [
			" + ".join(names), StoryDifficulty.NAMES[setup.difficulty], panel.OPENINGS[setup.opening]]


func _show_picker() -> void:
	_end_battle()
	$Page/Title.text = "Battle mode"
	$Page/Hint.text = "Practice only  •  Your saves stay unchanged."
	panel.hide()
	picker.show()
	cards[setup.opponent].grab_focus()
	_preview()
	$Page/Picker/Scroll.ensure_control_visible(cards[setup.opponent])


func _show_setup() -> void:
	_end_battle()
	$Page/Title.text = "Battle setup"
	$Page/Hint.text = "%s   •   %s" % [setup.opponent, "Stoica joins automatically."
			if setup.opponent == Catalog.FEMME else "Presets set all four skills for everyone in the party."]
	picker.hide()
	panel.show()
	panel.refresh()
	$Page/Setup/Presets.get_child(0).grab_focus()


func _start() -> void:
	$Select.play()
	$Page.hide()
	$Paper.hide()
	fighting_changed.emit(true)
	_launch(panel.selected_seed())


func _launch(roll: int) -> void:
	battle = Battle.instantiate()
	battle.party = setup.make_party()
	setup.prepare_enemy(enemy, battle.party)
	battle.configure_opponent(enemy)
	battle.difficulty = StoryDifficulty.new(setup.difficulty, battle.party, setup.rating)
	battle.opening = setup.opening
	battle.allow_kuro_rescue = setup.rescue
	battle.random_seed = roll
	battle.rematch_requested.connect(_rematch)
	battle.choose_requested.connect(_show_picker)
	battle.setup_requested.connect(_show_setup)
	add_child(battle)
	set_process(true)


func _process(delta: float) -> void:
	# Strategy boards stop processing while they wait for a move.
	if battle.round_data.state == ClassicRound.State.PLAYING:
		battle.duration += delta


func _rematch() -> void:
	var roll := battle.random_seed
	_discard()
	_launch(roll)


func _discard() -> void:
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	battle.hide()
	battle.queue_free()
	battle = null
	set_process(false)


func _end_battle() -> void:
	if not battle:
		return
	if setup.difficulty == StoryDifficulty.Mode.ADAPTIVE:
		setup.rating = battle.difficulty.next_rating(battle.round_data)
	_discard()
	fighting_changed.emit(false)
	$Paper.show()
	$Page.show()


func _back() -> void:
	if panel.visible:
		_show_picker()
	else:
		return_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not battle and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
