extends Control

signal special_requested(character: int)

const BoardView := preload("res://game/board.gd")
const Portrait := preload("res://game/story/battle_portrait.tscn")
const ENEMY := 0

var battle: StoryBattleRound
var opponent_name: String
var inspected := StoryParty.Character.YUI
var portraits: Dictionary[int, BattlePortrait] = {}
var levels: Dictionary[StringName, Label] = {}
var progress: Dictionary[StringName, Label] = {}
var progress_heading: Label


func _ready() -> void:
	_column("Skill", 116, HORIZONTAL_ALIGNMENT_LEFT, true)
	_column("Level", 60, HORIZONTAL_ALIGNMENT_CENTER, true)
	progress_heading = _column("Experience", 129, HORIZONTAL_ALIGNMENT_RIGHT, true)
	for skill in StorySkills.NAMES:
		var name_text := "HP" if skill == &"hp" else String(skill).capitalize()
		_column("%s  %s" % [StoryBattleRound.SUIT_BY_SKILL[skill], name_text], 116, HORIZONTAL_ALIGNMENT_LEFT)
		levels[skill] = _column("", 60, HORIZONTAL_ALIGNMENT_CENTER)
		progress[skill] = _column("", 129, HORIZONTAL_ALIGNMENT_RIGHT)


func _column(caption: String, width: int, align: HorizontalAlignment, heading := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(width, 23 if heading else 29)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13 if heading else 17)
	label.add_theme_color_override("font_color", Color("#806d76") if heading else Color("#584352"))
	$Sheet/Columns.add_child(label)
	return label


func connect_inspector(button: Button, subject: int) -> void:
	button.mouse_entered.connect(inspect.bind(subject))
	button.focus_entered.connect(inspect.bind(subject))
	button.pressed.connect(inspect.bind(subject))


func set_round(data: StoryBattleRound, enemy_name: String) -> void:
	battle = data
	opponent_name = enemy_name
	refresh_health()


func _add_portrait(character: int) -> void:
	var button: BattlePortrait = Portrait.instantiate()
	button.name = StoryParty.NAMES[character]
	button.get_node("Center/Face").texture = BoardView.NORMAL[character - 1]
	$Roster.add_child(button)
	connect_inspector(button, character)
	button.pressed.connect(special_requested.emit.bind(character))
	portraits[character] = button


func show_hit(character: int, hp_lost: int) -> void:
	portraits[character].show_hit(hp_lost, battle.enemy_critical)


func reset_hit_effects() -> void:
	for portrait: BattlePortrait in portraits.values():
		portrait.reset_hit()


func _refresh_portraits() -> void:
	for character in StoryParty.ROSTER:
		if not battle.party.skills_for(character):
			continue
		if not portraits.has(character):
			_add_portrait(character)
		var hp := battle.member_hp(character)
		var button := portraits[character]
		button.get_node("Hearts").text = "♥ %d" % hp
		var charge := battle.party.special_charge(character)
		var ready_to_attack := battle.party.special_ready(character)
		button.get_node("Center/Flame").visible = ready_to_attack
		button.accessibility_name = "%s, %d hit points, special attack %d%%" % [button.name, hp, charge]
		button.tooltip_text = "%s · Special attack %d%%" % [button.name, charge]
		if ready_to_attack:
			button.accessibility_name += ", press to use special attack"
			button.tooltip_text += "\nPress to clear all %s blocks." % button.name
		var turns := battle.slime_turns(character)
		var condition: Label = button.get_node("Condition")
		condition.visible = turns > 0
		button.custom_minimum_size = Vector2(62, 82) if turns > 0 else Vector2(54, 65)
		if turns > 0:
			condition.text = "Slimed · %d" % turns
			button.accessibility_name += ", slimed for %d more row rises" % turns
		button.modulate = Color.WHITE if hp > 0 else Color("#bcb3bb")
	inspect(inspected)


func refresh_health() -> void:
	_refresh_portraits()
	$PartyStatus.text = ""
	if battle.last_escape_failed:
		$PartyStatus.text = "Escape failed. %s lost 1 HP." % StoryParty.NAMES[battle.last_target]
	elif battle.last_target != StoryParty.Character.NEUTRAL:
		$PartyStatus.text = "%s hits %s for %d." % [
				opponent_name, StoryParty.NAMES[battle.last_target], battle.last_hit_received]
		if battle.enemy_critical:
			$PartyStatus.text += " Critical!"
	elif battle.last_clear_size == 0:
		match battle.opening:
			StoryBattleRound.Opening.PLAYER_FIRST:
				$PartyStatus.text = "Yui strikes first. %s loses 1 HP." % opponent_name
			StoryBattleRound.Opening.AMBUSH:
				$PartyStatus.text = "Ambushed! Each conscious ally loses 1 HP."


func show_clear() -> void:
	_refresh_portraits()
	if battle.member_hp(battle.last_cleared_kind) > 0:
		$PartyStatus.text = "%s hits %s for %d." % [
				StoryParty.NAMES[battle.last_cleared_kind], opponent_name, battle.last_hit_dealt]
	else:
		$PartyStatus.text = "Plain blocks deal %d damage." % battle.last_hit_dealt
	if battle.critical_blocks > 0:
		$PartyStatus.text += " (%d %s)" % [battle.critical_blocks,
				"crit" if battle.critical_blocks == 1 else "crits"]


func inspect(subject: int) -> void:
	if not battle:
		return
	var is_enemy := subject == ENEMY
	var skills := battle.party.skills_for(subject)
	if not is_enemy and not skills:
		return
	inspected = subject
	for character: int in portraits:
		portraits[character].set_pressed_no_signal(character == subject)
	$Sheet/Subject.text = opponent_name if is_enemy else StoryParty.NAMES[subject]
	$Sheet/Special.visible = not is_enemy
	if is_enemy:
		$Sheet/Role.text = "OPPONENT"
	else:
		$Sheet/Role.text = "PARTY MEMBER"
		$Sheet/Special/Meter.value = battle.party.special_charge(subject)
		$Sheet/Special/Caption.text = "Special · Press portrait" if battle.party.special_ready(subject) else "Special attack"
	progress_heading.text = "XP per block" if is_enemy else "Experience"
	for skill in StorySkills.NAMES:
		if is_enemy:
			var enemy_level := battle.enemy_level(skill)
			levels[skill].text = str(enemy_level)
			progress[skill].text = "× %d" % enemy_level
		else:
			levels[skill].text = str(skills.level(skill))
			progress[skill].text = "%d / %d" % [skills.experience(skill), skills.next_level_cost(skill)]
