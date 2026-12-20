extends "res://game/board/classic.gd"

signal finished(victory: bool)

const KuroCutIn := preload("res://game/story/battle/kuro_cut_in.gd")

var allow_kuro_rescue := false
var transformation: Tween
var party := StoryParty.new()
var enemy_title := "Fern Slime"
var enemy_health := 48
var opening := StoryBattleRound.Opening.NEUTRAL
var enemy_frames := preload("res://assets/battlers/slime_green.tres")
var resume_after_bag := false
var defeat_fade: Tween
var ends_opening := false
var rescue_delay: Tween


func _ready() -> void:
	%Bag.pressed.connect(_open_bag)
	$BagMenu.close_requested.connect(_close_bag)
	$BagMenu.board = board
	$BagMenu.bomb_requested.connect(_on_bomb_requested)
	$BagMenu.item_used.connect(_on_item_used)
	$EnemyName.text = enemy_title
	$Enemy.sprite_frames = enemy_frames
	$Enemy.play(&"idle_down")
	if encounter.panic_bleed:
		$Enemy.scale = Vector2.ONE * 3
		$Title.text = "Mountain encounter"
	$EnemyInspect.accessibility_name = "Inspect %s" % enemy_title
	$Stats.connect_inspector($EnemyInspect, $Stats.ENEMY)
	$Stats.special_requested.connect(_use_special)
	party.roster_changed.connect(_refresh_roster)
	super._ready()


func _create_round() -> ClassicRound:
	var battle := StoryBattleRound.new(enemy_health, encounter, -1, party, opening, allow_kuro_rescue)
	opening = StoryBattleRound.Opening.NEUTRAL
	battle.party_member_hit.connect(_on_party_member_hit)
	battle.ally_awake.connect(_on_ally_awake)
	return battle


func _layout_board() -> void:
	super._layout_board()
	%Bag.position.y = %Hint.position.y
	%Pips.target = enemy_health
	var matches := guide.get_node("Cover/Matches")
	var limit := guide.get_node("Cover/Rows/LimitHint")
	limit.text = "Each rise hits one ally. Slime locks their blocks for 3 rises."
	if encounter.panic_bleed:
		limit.text = "Bleeding costs 1 HP per second for 5s. A Bandage stops it."
		limit.add_theme_font_size_override("font_size", 14)
	matches.get_node("SweepHint").text = "Suited faces and purple suits earn XP."
	guide.get_node("%Goal").text = "Reduce enemy HP to 0.\nCrits deal double damage."


func _set_guide_open(open: bool) -> void:
	super(open)
	if open and encounter.panic_bleed:
		guide.get_node("%RaiseHint").text = "Each rise hits an ally. Each clear drops a block. Its matching ally starts bleeding."


func _new_game() -> void:
	if round_data:
		(round_data as StoryBattleRound).party_member_hit.disconnect(_on_party_member_hit)
		$ScreenShake.stop()
		position = Vector2.ZERO
		$SlashSound.stop()
		$Stats.reset_hit_effects()
		(round_data as StoryBattleRound).dismiss_riku()
		party.recover_from_defeat()
	if defeat_fade:
		defeat_fade.kill()
	overlay.modulate.a = 1.0
	super._new_game()
	_refresh_roster()


func _on_party_member_hit(character: int, hp_lost: int) -> void:
	$Stats.show_hit(character, hp_lost)
	if (round_data as StoryBattleRound).last_hit_bleed:
		$Stats.refresh_health()
		board.queue_redraw()
		_sync_incoming()
	else:
		$SlashSound.play()
	if (round_data as StoryBattleRound).party_defeated:
		# Give the last strike time to land before the defeat card covers the portrait.
		overlay.modulate.a = 0.0
		defeat_fade = create_tween()
		defeat_fade.tween_property(overlay, "modulate:a", 1.0, 0.18).set_delay(0.40)


func _refresh_roster() -> void:
	$Mode.text = "STORY   /   RIKU" if party.kuro_transformed else "STORY   /   YUI"
	if encounter.panic_bleed:
		$Mode.text += "   /   PANIC"
	$Stats.set_round(round_data, enemy_title)
	_show_suit_examples()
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


func _clear_caption(_points: int) -> String:
	var battle := round_data as StoryBattleRound
	var caption := "−%d HP" % battle.last_hit_dealt
	if battle.last_xp > 0:
		var gains := PackedStringArray()
		var levels := PackedStringArray()
		for skill in StorySkills.NAMES:
			var suit: String = StoryBattleRound.SUIT_BY_SKILL[skill]
			if battle.last_xp_by_skill.has(skill):
				gains.append("%s+%d" % [suit, battle.last_xp_by_skill[skill]])
			if battle.last_new_levels.has(skill):
				levels.append("%s Lv. %d" % [suit, battle.last_new_levels[skill]])
		caption += "\n" if gains.size() > 2 else "   "
		caption += "%s XP" % "  ".join(gains)
		if battle.last_level_up:
			caption += "\n%s!" % "  ".join(levels)
	return caption


func _on_clear(points: int, cell: Vector2i) -> void:
	super._on_clear(points, cell)
	var battle := round_data as StoryBattleRound
	if battle.critical_blocks > 0:
		$ScreenShake.stop()
		$ScreenShake.play(&"critical_shake")
	$Stats.show_clear()
	_sync_controls()


func _use_special(character: int) -> void:
	var battle := round_data as StoryBattleRound
	if battle.state != ClassicRound.State.PLAYING or not party.special_ready(character):
		return
	var points := battle.use_special(character)
	if points == 0:
		$Stats/PartyStatus.text = "No %s blocks on the board." % StoryParty.NAMES[character]
		return
	board.start_slide(false)
	@warning_ignore("integer_division")
	var center := Vector2i(battle.settings.grid_x / 2, battle.settings.grid_y / 2)
	_on_clear(points, center)


func _transform(returning: bool, done: Callable) -> void:
	var cut_in := KuroCutIn.new()
	add_child(cut_in)
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	$Enemy.pause()
	transformation = cut_in.play(returning)
	transformation.tween_callback(func() -> void:
		transformation = null
		focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
		$Enemy.play()
		done.call()
	)


func _join_battle() -> void:
	(round_data as StoryBattleRound).finish_rescue()
	$Stats.inspect(StoryParty.Character.RIKU)
	$Stats/PartyStatus.text = "Riku takes over!"
	_sync_controls()


func _sync_controls() -> void:
	super._sync_controls()
	if (round_data as StoryBattleRound).rescue_pending and not transformation:
		_transform(false, _join_battle)
	%Bag.disabled = overlay.visible or guide.visible or $BagMenu.visible
	if overlay.visible and ends_opening:
		# Let the final hit land, without offering a restart or narrating a retreat.
		$Toolbar.hide()
		$Overlay/Note.hide()
		overlay.color = Color.TRANSPARENT
		focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
		if not rescue_delay:
			rescue_delay = create_tween()
			rescue_delay.tween_interval(0.75)
			rescue_delay.tween_callback(_play_again)
		return
	if overlay.visible:
		var battle := round_data as StoryBattleRound
		var won := battle.state == ClassicRound.State.WON
		%ModalTitle.text = "Victory!" if won else "Overwhelmed!"
		if not battle.drops.is_empty():
			var rewards := PackedStringArray()
			for item in battle.drops:
				var label := StoryParty.ITEM_DATABASE[item].display_name
				if battle.drops[item] > 1:
					label += " ×%d" % battle.drops[item]
				rewards.append(label)
			%ModalBody.text = ", ".join(rewards) if rewards.size() > 1 else "%s dropped %s." % [enemy_title, rewards[0]]
		elif won:
			%ModalBody.text = "%s slipped into the undergrowth." % enemy_title
		elif party.kuro_transformed:
			%ModalBody.text = "Riku fell too. The party needs to recover." if battle.party_defeated else "The stack overflowed. Riku retreats."
		elif battle.party_defeated:
			%ModalBody.text = "The party ran out of HP. Kuro leads them to safety to recover."
		else:
			%ModalBody.text = "The stack overflowed. Yui and Kuro step back to catch their breath."
		%ModalBody.text += "\nTotal skill XP earned   +%d" % battle.earned_xp
		%PlayAgain.text = "Return to the mountain" if encounter.panic_bleed else "Return to the forest"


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


func _on_bomb_requested(item: StringName, cell: Vector2i) -> void:
	var battle := round_data as StoryBattleRound
	if not $BagMenu.visible or battle.bomb_targets(item, cell).is_empty():
		return
	_close_bag()
	# A bag opened while manually paused should leave the battle paused.
	if not resume_after_bag:
		_toggle_pause()
	var points := battle.use_bomb(item, cell)
	board.start_slide(false)
	_on_clear(points, cell)
	if not resume_after_bag and battle.state == ClassicRound.State.PLAYING:
		_toggle_pause()


func _on_ally_awake() -> void:
	# Keep the bag's pause through the cut-in, including a prior manual pause.
	if $BagMenu.visible:
		$BagMenu.hide()
	else:
		resume_after_bag = round_data.state == ClassicRound.State.PLAYING
		if resume_after_bag:
			_toggle_pause()
	_transform(true, _close_bag)


func _on_item_used(character: int, healed: int) -> void:
	if $BagMenu.visible:
		_close_bag()
	$Stats.refresh_health()
	if healed:
		$Stats/PartyStatus.text = "%s recovered %d HP." % [StoryParty.NAMES[character], healed]
	else:
		$Stats/PartyStatus.text = "%s stopped bleeding." % StoryParty.NAMES[character]
	board.queue_redraw()
	_sync_incoming()


func _input(event: InputEvent) -> void:
	if transformation:
		get_viewport().set_input_as_handled()
		return
	if $BagMenu.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_close_bag()
			get_viewport().set_input_as_handled()
		return
	super._input(event)


func _play_again() -> void:
	set_process(false)
	$BattleMusic.stop()
	if party.kuro_transformed:
		overlay.hide()
		_transform(true, _return_to_forest)
	else:
		_return_to_forest()


func _return_to_forest() -> void:
	(round_data as StoryBattleRound).dismiss_riku()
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
