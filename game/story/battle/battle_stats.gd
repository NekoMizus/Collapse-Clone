extends Control

signal special_requested(character: int)

const BoardView := preload("res://game/board/board.gd")
const Portrait := preload("res://game/story/battle/battle_portrait.tscn")
const ENEMY := 0

var battle: StoryBattleRound
var opponent_name: String
var inspected := StoryParty.Character.YUI
var portraits: Dictionary[int, BattlePortrait] = {}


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
		if not battle.party.is_active(character):
			if portraits.has(character):
				portraits[character].queue_free()
				portraits.erase(character)
			if inspected == character:
				inspected = StoryParty.Character.YUI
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
		var bleeding := battle.bleed_ticks(character)
		var turns := maxi(bleeding, battle.slime_turns(character))
		var condition: Label = button.get_node("Condition")
		var poisoned := battle.party.poison_timers.has(character)
		condition.visible = turns > 0 or poisoned
		button.custom_minimum_size = Vector2(62, 82) if condition.visible else Vector2(54, 65)
		condition.remove_theme_color_override("font_color")
		if bleeding:
			condition.text = "Bleed · %d" % bleeding
			condition.add_theme_color_override("font_color", Color("#aa3150"))
			button.accessibility_name += ", bleeding for %d more HP" % bleeding
			button.tooltip_text += "\nBleeding · −1 HP per second"
		elif turns > 0:
			condition.text = "Slimed · %d" % turns
			button.accessibility_name += ", slimed for %d more row rises" % turns
		if poisoned:
			condition.text = "Poison" if turns == 0 else condition.text + "\nPoison"
			if turns == 0:
				condition.add_theme_color_override("font_color", Color("#813d99"))
			else:
				button.custom_minimum_size.y = 94
			button.accessibility_name += ", poisoned"
			button.tooltip_text += "\nPoison destroys a block every 2 seconds. Heal to cure."
		button.modulate = Color.WHITE if hp > 0 else Color("#bcb3bb")
	inspect(inspected)


func refresh_health() -> void:
	_refresh_portraits()
	$PartyStatus.text = ""
	if battle.last_escape_failed:
		$PartyStatus.text = "Escape failed. %s lost 1 HP." % StoryParty.NAMES[battle.last_target]
	elif battle.last_hit_bleed:
		$PartyStatus.text = "%s lost 1 HP to bleeding." % StoryParty.NAMES[battle.last_target]
	elif battle.stolen_item:
		$PartyStatus.text = "Gull stole %s!" % StoryParty.ITEM_DATABASE[battle.stolen_item].display_name
	elif battle.pinched:
		_show_pinch()
	elif battle.split_target != StoryParty.Character.NEUTRAL:
		$PartyStatus.text = "%s −%d HP • %s −%d HP" % [
				StoryParty.NAMES[battle.last_target], battle.last_hit_received,
				StoryParty.NAMES[battle.split_target], battle.split_damage]
	elif battle.last_target != StoryParty.Character.NEUTRAL:
		$PartyStatus.text = "%s hits %s for %d." % [
				opponent_name, StoryParty.NAMES[battle.last_target], battle.last_hit_received]
		if battle.enemy_critical:
			$PartyStatus.text += " Critical!"
	elif battle.last_healed:
		$PartyStatus.text = "%s healed %d HP after the hit." % [opponent_name, battle.last_healed]
	elif battle.last_clear_size == 0:
		match battle.opening:
			StoryBattleRound.Opening.PLAYER_FIRST:
				if battle.boss_health:
					$PartyStatus.text = "Giant Crab −1 HP! A guard steps in."
				else:
					$PartyStatus.text = "Yui strikes first. %s loses 1 HP." % opponent_name
			StoryBattleRound.Opening.AMBUSH:
				$PartyStatus.text = "Ambushed! Each conscious ally loses 1 HP."


func _show_pinch() -> void:
	$PartyStatus.text = "%s lost %d HP and %d blocks!" % [
			StoryParty.NAMES[battle.last_target], battle.last_hit_received, battle.pinched]


func show_clear(struck: String) -> void:
	_refresh_portraits()
	if struck != opponent_name:
		$PartyStatus.text = "%s steps in!" % opponent_name if battle.boss_health else "Giant Crab returns!"
		return
	if battle.pinched:
		_show_pinch()
		return
	if battle.last_cleared_kind == ClassicRound.BLACK_KIND:
		$PartyStatus.text = "Black bomb deals %d damage." % battle.last_hit_dealt
	elif battle.member_hp(battle.last_cleared_kind) > 0:
		$PartyStatus.text = "%s hits %s for %d." % [
				StoryParty.NAMES[battle.last_cleared_kind], struck, battle.last_hit_dealt]
	else:
		$PartyStatus.text = "Plain blocks deal %d damage." % battle.last_hit_dealt
	if battle.last_healed:
		$PartyStatus.text = "%s −%d HP, healed %d." % [opponent_name, battle.last_hit_dealt, battle.last_healed]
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
	if is_enemy:
		$Sheet.show_enemy(battle, opponent_name)
	else:
		$Sheet.show_member(battle.party, subject, true)
