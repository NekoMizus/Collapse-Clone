extends "res://game/main.gd"

signal finished(victory: bool)

var party := StoryParty.new()
var enemy_title := "Fern Slime"
var enemy_health := 48
var opening := StoryBattleRound.Opening.NEUTRAL
var enemy_frames := preload("res://assets/battlers/slime_green.tres")
var resume_after_bag := false
var defeat_fade: Tween


func _ready() -> void:
	%Bag.pressed.connect(_open_bag)
	$BagMenu.close_requested.connect(_close_bag)
	$BagMenu.item_used.connect(_on_item_used)
	$EnemyName.text = enemy_title
	$Enemy.sprite_frames = enemy_frames
	$Enemy.play(&"idle_down")
	$EnemyInspect.accessibility_name = "Inspect %s" % enemy_title
	$Stats.connect_inspector($EnemyInspect, $Stats.ENEMY)
	party.roster_changed.connect(_refresh_roster)
	super._ready()


func _create_round() -> ClassicRound:
	var battle := StoryBattleRound.new(enemy_health, encounter, -1, party, opening)
	opening = StoryBattleRound.Opening.NEUTRAL
	battle.party_member_hit.connect(_on_party_member_hit)
	return battle


func _layout_board() -> void:
	super._layout_board()
	%Bag.position.y = %Hint.position.y
	%Pips.target = enemy_health
	var matches := guide.get_node("Cover/Matches")
	matches.get_node("MatchHint").text = "Match 3 or more blocks of one color, joined along their edges."
	guide.get_node("Cover/Rows/LimitHint").text = "Each rise hits one ally. Slime locks their blocks for 3 rises."
	matches.get_node("Block").text = "Each block"
	matches.get_node("SweepHint").text = "Only face blocks earn skill XP."
	guide.get_node("%Goal").text = "Each critical block doubles its damage. Reduce enemy HP to 0."


func _new_game() -> void:
	if round_data:
		(round_data as StoryBattleRound).party_member_hit.disconnect(_on_party_member_hit)
		$ScreenShake.stop()
		position = Vector2.ZERO
		$SlashSound.stop()
		$Stats.reset_hit_effects()
		party.recover_from_defeat()
	if defeat_fade:
		defeat_fade.kill()
	overlay.modulate.a = 1.0
	super._new_game()
	_refresh_roster()


func _on_party_member_hit(character: int, hp_lost: int) -> void:
	$Stats.show_hit(character, hp_lost)
	$SlashSound.play()
	if (round_data as StoryBattleRound).party_defeated:
		# Give the last strike time to land before the defeat card covers the portrait.
		overlay.modulate.a = 0.0
		defeat_fade = create_tween()
		defeat_fade.tween_property(overlay, "modulate:a", 1.0, 0.18).set_delay(0.40)


func _refresh_roster() -> void:
	$Stats.set_round(round_data, enemy_title)
	guide.get_node("Cover/Matches/Face2").texture = board.block_texture(StoryParty.Character.STOICA)
	board.queue_redraw()
	_sync_incoming()


func _sync_hud() -> void:
	super._sync_hud()
	var battle := round_data as StoryBattleRound
	%Bumps.text = "%d / %d" % [battle.health, battle.max_health]
	%Pips.completed = battle.health


func _after_bump() -> void:
	super._after_bump()
	$Stats.refresh_health()


func _on_clear(points: int, cell: Vector2i) -> void:
	super._on_clear(points, cell)
	var battle := round_data as StoryBattleRound
	if battle.critical_blocks > 0:
		$ScreenShake.stop()
		$ScreenShake.play(&"critical_shake")
	$Stats.show_clear()
	pop.text = "−%d ♥" % battle.last_hit_dealt
	if battle.last_xp > 0:
		var skill := StoryBattleRound.SQUARE_SKILL
		var details := party.skills_for(battle.last_cleared_kind)
		pop.text += "   +%d %s XP" % [battle.last_xp, String(skill).capitalize()]
		if battle.last_level_up:
			pop.text += " · Lv. %d!" % details.level(skill)
		$Stats.inspect($Stats.inspected)
	_sync_controls()


func _sync_controls() -> void:
	super._sync_controls()
	%Bag.disabled = overlay.visible or guide.visible or $BagMenu.visible
	if overlay.visible:
		var battle := round_data as StoryBattleRound
		var won := battle.state == ClassicRound.State.WON
		%ModalTitle.text = "Victory!" if won else "Overwhelmed!"
		if battle.dropped_item != &"":
			%ModalBody.text = "%s dropped %s." % [enemy_title, StoryParty.ITEM_DATABASE[battle.dropped_item].display_name]
		elif won:
			%ModalBody.text = "%s slipped into the undergrowth." % enemy_title
		elif battle.party_defeated:
			%ModalBody.text = "The party ran out of HP. Kuro leads them to safety to recover."
		else:
			%ModalBody.text = "The stack overflowed. Yui and Kuro step back to catch their breath."
		%ModalBody.text += "\n%s XP earned   +%d" % [
				String(StoryBattleRound.SQUARE_SKILL).capitalize(), battle.earned_xp]
		%PlayAgain.text = "Return to the forest"


func _open_bag() -> void:
	if %Bag.disabled:
		return
	resume_after_bag = round_data.state == ClassicRound.State.PLAYING
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	$BagMenu.open_for(party)
	$Enemy.pause()
	if resume_after_bag:
		_toggle_pause()
	else:
		_sync_controls()


func _close_bag() -> void:
	$BagMenu.hide()
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	$Enemy.play()
	if resume_after_bag:
		_toggle_pause()
	else:
		_sync_controls()
	%Bag.grab_focus()


func _on_item_used(character: int, healed: int) -> void:
	_close_bag()
	$Stats.refresh_health()
	$Stats/PartyStatus.text = "%s recovered %d HP." % [StoryParty.NAMES[character], healed]
	board.queue_redraw()
	_sync_incoming()


func _input(event: InputEvent) -> void:
	if $BagMenu.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_close_bag()
			get_viewport().set_input_as_handled()
		return
	super._input(event)


func _play_again() -> void:
	set_process(false)
	$BattleMusic.stop()
	party.recover_from_defeat()
	finished.emit(round_data.state == ClassicRound.State.WON)


func _leave_game() -> void:
	var battle := round_data as StoryBattleRound
	if battle.state in [ClassicRound.State.WON, ClassicRound.State.LOST] or battle.try_escape():
		_play_again()
		return
	$Stats.refresh_health()
	board.refresh_hover()
	board.queue_redraw()
	_sync_incoming()
	_sync_controls()
