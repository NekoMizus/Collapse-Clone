extends "res://game/board/classic.gd"

signal finished(victory: bool)
signal cut_in_finished

const Ability := ClassicSettings.Ability
const BattleCutIn := preload("res://game/story/battle/battle_cut_in.gd")
const KuroCutIn := preload("res://game/story/battle/kuro_cut_in.gd")
const SPECIAL_CUT_INS := {
	StoryParty.Character.YUI: preload("res://game/story/battle/yui_cut_in.gd"),
	StoryParty.Character.STOICA: preload("res://game/story/battle/stoica_cut_in.gd"),
}
const FemmeRound := preload("res://game/story/battle/femme_round.gd")
const BattleBoard := preload("res://game/story/battle/battle_board.gd")

var clock: FemmeRound
var allow_kuro_rescue := false
var transformation: Tween
var party := StoryParty.new()
var difficulty := StoryDifficulty.new()
var encounter_title := "Forest encounter"
var enemy_title := "Fern Slime"
var enemy_health := 48
var opening := StoryBattleRound.Opening.NEUTRAL
var enemy_frames := preload("res://assets/battlers/slime_green.tres")
var active_title: String
var resume_after_bag := false
var defeat_fade: Tween
var ends_opening := false


func _ready() -> void:
	$Overlay/ContinueAnywhere.pressed.connect(_play_again)
	%Bag.pressed.connect(_open_bag)
	$BagMenu.close_requested.connect(_close_bag)
	$BagMenu.board = board
	$BagMenu.bomb_requested.connect(_on_bomb_requested)
	$BagMenu.item_used.connect(_on_item_used)
	$Title.text = encounter_title
	$Stats.connect_inspector($EnemyInspect, $Stats.ENEMY)
	$Stats.special_requested.connect(_use_special)
	party.roster_changed.connect(_refresh_roster)
	super._ready()
	if round_data.rise_on_clear and party.poison_timers.is_empty():
		set_process(false)


func _create_round() -> ClassicRound:
	var battle: StoryBattleRound
	if encounter.ability == Ability.TIME:
		clock = FemmeRound.new(enemy_health, encounter, -1, party, opening, allow_kuro_rescue, difficulty)
		battle = clock
	else:
		battle = StoryBattleRound.new(enemy_health, encounter, -1, party, opening, allow_kuro_rescue, difficulty)
	opening = StoryBattleRound.Opening.NEUTRAL
	battle.party_member_hit.connect(_on_party_member_hit)
	battle.poison_removed_block.connect(_on_poison_removed_block)
	battle.ally_awake.connect(_on_ally_awake)
	return battle


func finish_intro(first_hit: StoryBattleRound.Opening) -> void:
	# Keep the boss on screen through the last line, even if a first hit summons a guard.
	if first_hit != StoryBattleRound.Opening.NEUTRAL:
		(round_data as StoryBattleRound).apply_opening(first_hit)
		_sync_hud()
		$Stats.refresh_health()
		_sync_controls()


func _layout_board() -> void:
	super._layout_board()
	%Bag.position.y = %Hint.position.y
	var matches := guide.get_node("Cover/Matches")
	var limit := guide.get_node("Cover/Rows/LimitHint")
	limit.add_theme_font_size_override("font_size", 14)
	match encounter.ability:
		Ability.TIME:
			matches.get_node("SweepHint").text = "5 rises each • Classic → Strategy → Panic"
			guide.get_node("%Goal").text = "Defeat Femme Futile."
			limit.text = "Strategy adds two damaging rows. Other switches freeze attacks for 3s while rows rise."
			return
		Ability.BLEED:
			limit.text = "Bleeding costs 1 HP per second for 5s. A Bandage stops it."
		Ability.FLEE:
			limit.text = "Each rise, the enemy hits an ally or flees (1 in 5)."
		Ability.SPLIT:
			limit.text = "Each rise, the bat splits its hit between two allies."
		Ability.POISON:
			limit.text = "Poison (1 in 5) eats a block every 2s. Heal to cure it."
		Ability.REGENERATE:
			limit.text = "The frog heals 2 HP after every hit it survives."
		Ability.DOUBLE_STRIKE:
			limit.text = "The bear hits twice as hard on 1 in 5 attacks."
		Ability.PINCH:
			limit.text = "Each rise destroys the hit ally’s largest group, even a pair."
		Ability.SHELL_GUARD:
			limit.text = "After a hit, the hermit doubles defence for your next attack."
		Ability.STEAL:
			limit.text = "Each rise, the gull has a 1 in 5 chance to steal a consumable."
		Ability.SANDCASTLE:
			limit.text = "A sandcastle hides all blocks for 3 rises. Matches still work."
		Ability.SUMMON_CRAB:
			limit.text = "Each hit summons a crab. Defeat it to reach the boss again."
		_:
			limit.text = "Each rise hits one ally. Slime locks their blocks for 3 rises."
	matches.get_node("SweepHint").text = "Suited faces and purple suits earn XP."
	guide.get_node("%Goal").text = "Reduce enemy HP to 0.\nCrits deal double damage."


func _set_guide_open(open: bool) -> void:
	super(open)
	if open and encounter.ability == Ability.BLEED:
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


func _on_poison_removed_block(character: int) -> void:
	board.start_slide(false)
	_sync_hint_button()
	$Stats/PartyStatus.text = "Poison • %s lost a block. No XP." % StoryParty.NAMES[character]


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
	_update_style()
	$Stats.set_round(round_data, active_title)
	if clock:
		for portrait: Button in $Stats.portraits.values():
			portrait.add_theme_stylebox_override("disabled", portrait.get_theme_stylebox("normal"))
			portrait.disabled = clock.locked
	_show_suit_examples()
	board.queue_redraw()
	_sync_incoming()


func _update_style() -> void:
	$Mode.text = "STORY   /   RIKU" if party.kuro_transformed else "STORY   /   YUI"
	if round_data.drop_on_clear:
		$Mode.text += "   /   PANIC"
	elif round_data.rise_on_clear:
		$Mode.text += "   /   STRATEGY"
	else:
		$Mode.text += "   /   CLASSIC"
	if clock:
		$Mode.text += "  •  %d / %d RISES" % [clock.bumps % FemmeRound.RISES, FemmeRound.RISES]
		match clock.settings.battle_mode:
			ClassicSettings.BattleMode.CLASSIC:
				$Ticket/EnemyRole.text = "NEXT   •   STRATEGY  +2 ROWS"
			ClassicSettings.BattleMode.STRATEGY:
				$Ticket/EnemyRole.text = "NEXT   •   PANIC  ·  TIME STOP"
			ClassicSettings.BattleMode.PANIC:
				$Ticket/EnemyRole.text = "NEXT   •   CLASSIC  ·  TIME STOP"


func _process(delta: float) -> void:
	if not clock or not clock.locked:
		super(delta)
		return
	var tenths := ceili(clock.stopped * 10)
	super(delta)
	if not clock.locked:
		board.refresh_hover()
		board.queue_redraw()
		_sync_controls()
	elif tenths != ceili(clock.stopped * 10):
		_update_clock()


func _update_clock() -> void:
	var casting := clock.locked and not clock.is_finished()
	if casting and not $TimeCast.visible:
		$ClockSound.pitch_scale = 1.5 if clock.skip_left else 0.8
		$ClockSound.play()
	$TimeCast.visible = casting
	if not $TimeCast.visible:
		return
	if clock.skip_left:
		$TimeCast/Spell.text = "Fast forward   »   +%d" % clock.skip_left
		$TimeCast/Hint.text = "Two rows, two hits"
	else:
		$TimeCast/Spell.text = "Time stop   •   %.1f s" % (ceili(clock.stopped * 10) / 10.0)
		$TimeCast/Hint.text = "Attacks frozen • Rows rise"


func _raise_row() -> void:
	if not clock or not clock.locked:
		super()


func _sync_incoming() -> void:
	super()
	var column := (round_data as StoryBattleRound).sandcastle_column
	if column >= 0:
		next_faces[column].texture = BattleBoard.SANDCASTLE


func _show_enemy(title: String, frames: SpriteFrames) -> void:
	if active_title == title and $Enemy.sprite_frames == frames:
		return
	active_title = title
	$Stats.opponent_name = title
	$EnemyName.text = title
	$EnemyName.add_theme_font_size_override("font_size", 21 if title.length() > 15 else 24)
	$EnemyInspect.accessibility_name = "Inspect %s" % title
	$Enemy.sprite_frames = frames
	$Enemy.play(&"idle_down")
	match frames.get_frame_texture(&"idle_down", 0).get_width():
		16: $Enemy.scale = Vector2.ONE * 5
		32: $Enemy.scale = Vector2.ONE * 3
		56: $Enemy.scale = Vector2.ONE * 2


func _sync_hud() -> void:
	super._sync_hud()
	var battle := round_data as StoryBattleRound
	if battle.boss_health:
		if battle.settings.ability == Ability.PINCH:
			_show_enemy("Sand Crab", preload("res://assets/battlers/sand_crab.tres"))
		else:
			_show_enemy("Hermit Crab", preload("res://assets/battlers/hermit_crab.tres"))
		$Ticket/EnemyRole.text = "GIANT CRAB  •  %d HP" % battle.boss_health
	else:
		_show_enemy(enemy_title, enemy_frames)
		if not clock:
			$Ticket/EnemyRole.text = "OPPONENT"
	if battle.guarded:
		$Ticket/EnemyRole.text += "  •  2× DEF"
	elif battle.sand_turns:
		$Ticket/EnemyRole.text = "SANDCASTLE  •  %d %s LEFT" % [
			battle.sand_turns, "RISE" if battle.sand_turns == 1 else "RISES"]
	elif battle.sandcastle_column >= 0:
		$Ticket/EnemyRole.text = "SANDCASTLE NEXT RISE"
	%Bumps.text = "%d / %d" % [battle.health, battle.max_health]
	%Pips.target = battle.max_health
	%Pips.completed = battle.health


func _after_bump() -> void:
	super._after_bump()
	if clock:
		_update_style()
	$Stats.refresh_health()


func _clear_caption(_points: int) -> String:
	var battle := round_data as StoryBattleRound
	var caption := "−%d HP" % battle.last_hit_dealt
	if battle.last_healed:
		caption += "  +%d HP" % battle.last_healed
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
	var struck := active_title
	super._on_clear(points, cell)
	# The last Strategy clear already switched to Panic before the signal.
	if clock and clock.drop_on_clear and clock.stopped > 0.0:
		_after_bump()
	var battle := round_data as StoryBattleRound
	if battle.critical_blocks > 0:
		$ScreenShake.stop()
		$ScreenShake.play(&"critical_shake")
	$Stats.show_clear(struck)
	_sync_controls()


func _use_special(character: int) -> void:
	if transformation or (clock and clock.locked) or round_data.state != ClassicRound.State.PLAYING:
		return
	if not party.is_active(character) or not party.special_ready(character):
		return
	var battle := round_data as StoryBattleRound
	if SPECIAL_CUT_INS.has(character) and battle.has_special_target(character):
		# Resolve the clear afterwards so even a victory or Strategy counter waits.
		battle.toggle_pause()
		await _play_cut_in(SPECIAL_CUT_INS[character].new())
		battle.toggle_pause()
		$Stats.portraits[character].grab_focus()
	var points := battle.use_special(character)
	if points == 0:
		$Stats/PartyStatus.text = "No %s blocks on the board." % StoryParty.NAMES[character]
		return
	board.start_slide(false)
	@warning_ignore("integer_division")
	var center := Vector2i(battle.settings.grid_x / 2, battle.settings.grid_y / 2)
	_on_clear(points, center)


func _play_cut_in(cut_in: BattleCutIn) -> void:
	add_child(cut_in)
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	$Enemy.pause()
	transformation = cut_in.play()
	transformation.finished.connect(cut_in_finished.emit, CONNECT_ONE_SHOT)
	await cut_in_finished
	transformation = null
	cut_in.sound.stop()
	cut_in.hide()
	cut_in.queue_free()
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	$Enemy.play()


func _join_battle() -> void:
	await _play_cut_in(KuroCutIn.new(false))
	(round_data as StoryBattleRound).finish_rescue()
	$Stats.inspect(StoryParty.Character.RIKU)
	$Stats/PartyStatus.text = "Riku takes over!"
	_sync_controls()


func _sync_controls() -> void:
	super._sync_controls()
	if clock:
		%Escape.disabled = true
		%Escape.tooltip_text = "The Guild doors are sealed during this battle."
		if clock.locked != $TimeCast.visible:
			for portrait: Button in $Stats.portraits.values():
				portrait.disabled = clock.locked
		if clock.locked:
			%Raise.disabled = true
			%TrayButton.disabled = true
		_update_clock()
	if (round_data as StoryBattleRound).rescue_pending and not transformation:
		_join_battle()
	%Bag.disabled = overlay.visible or guide.visible or $BagMenu.visible
	$Toolbar.visible = not overlay.visible
	if overlay.visible:
		focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
		$Overlay.show_results(round_data, ends_opening, active_title)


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
	await _play_cut_in(KuroCutIn.new(true))
	_close_bag()


func _on_item_used(message: String) -> void:
	if $BagMenu.visible:
		_close_bag()
	$Stats.refresh_health()
	$Stats/PartyStatus.text = message
	board.queue_redraw()
	_sync_incoming()


func _input(event: InputEvent) -> void:
	if transformation:
		get_viewport().set_input_as_handled()
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			# Cancel pending sound cues and resume the same battle action as normal playback.
			transformation.kill()
			cut_in_finished.emit()
		return
	if defeat_fade and defeat_fade.is_running():
		get_viewport().set_input_as_handled()
		return
	if overlay.visible:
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
		await _play_cut_in(KuroCutIn.new(true))
	_return_to_forest()


func _return_to_forest() -> void:
	(round_data as StoryBattleRound).dismiss_riku()
	party.recover_from_defeat()
	finished.emit(round_data.state == ClassicRound.State.WON)


func _leave_game() -> void:
	var battle := round_data as StoryBattleRound
	if battle.is_finished() or battle.try_escape():
		_play_again()
		return
	$Stats.refresh_health()
	board.refresh_hover()
	board.queue_redraw()
	_sync_incoming()
	_sync_controls()
