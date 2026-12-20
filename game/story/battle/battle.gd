extends "res://game/board/classic.gd"

signal finished(victory: bool)

const Ability := ClassicSettings.Ability
const KuroCutIn := preload("res://game/story/battle/kuro_cut_in.gd")
const FemmeRound := preload("res://game/story/battle/femme_round.gd")

var clock: FemmeRound
var allow_kuro_rescue := false
var transformation: Tween
var party := StoryParty.new()
var encounter_title := "Forest encounter"
var enemy_title := "Fern Slime"
var enemy_health := 48
var opening := StoryBattleRound.Opening.NEUTRAL
var enemy_frames := preload("res://assets/battlers/slime_green.tres")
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
	$EnemyName.text = enemy_title
	$Enemy.sprite_frames = enemy_frames
	$Enemy.play(&"idle_down")
	match enemy_frames.get_frame_texture(&"idle_down", 0).get_width():
		16: $Enemy.scale = Vector2.ONE * 5
		32: $Enemy.scale = Vector2.ONE * 3
	$Title.text = encounter_title
	$EnemyInspect.accessibility_name = "Inspect %s" % enemy_title
	$Stats.connect_inspector($EnemyInspect, $Stats.ENEMY)
	$Stats.special_requested.connect(_use_special)
	party.roster_changed.connect(_refresh_roster)
	super._ready()
	if round_data.rise_on_clear and party.poison_timers.is_empty():
		set_process(false)


func _create_round() -> ClassicRound:
	var battle: StoryBattleRound
	if encounter.ability == Ability.TIME:
		clock = FemmeRound.new(enemy_health, encounter, -1, party, opening, allow_kuro_rescue)
		battle = clock
	else:
		battle = StoryBattleRound.new(enemy_health, encounter, -1, party, opening, allow_kuro_rescue)
	opening = StoryBattleRound.Opening.NEUTRAL
	battle.party_member_hit.connect(_on_party_member_hit)
	battle.poison_removed_block.connect(_on_poison_removed_block)
	battle.ally_awake.connect(_on_ally_awake)
	return battle


func _layout_board() -> void:
	super._layout_board()
	%Bag.position.y = %Hint.position.y
	%Pips.target = enemy_health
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
			limit.text = "Each rise, the rabbit hits an ally or flees (1 in 5)."
		Ability.SPLIT:
			limit.text = "Each rise, the bat splits its hit between two allies."
		Ability.POISON:
			limit.text = "Poison (1 in 5) eats a block every 2s. Heal to cure it."
		Ability.REGENERATE:
			limit.text = "The frog heals 2 HP after every hit it survives."
		Ability.DOUBLE_STRIKE:
			limit.text = "The bear hits twice as hard on 1 in 5 attacks."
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
	$Stats.set_round(round_data, enemy_title)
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


func _sync_hud() -> void:
	super._sync_hud()
	var battle := round_data as StoryBattleRound
	%Bumps.text = "%d / %d" % [battle.health, battle.max_health]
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
	super._on_clear(points, cell)
	# The last Strategy clear already switched to Panic before the signal.
	if clock and clock.drop_on_clear and clock.stopped > 0.0:
		_after_bump()
	var battle := round_data as StoryBattleRound
	if battle.critical_blocks > 0:
		$ScreenShake.stop()
		$ScreenShake.play(&"critical_shake")
	$Stats.show_clear()
	_sync_controls()


func _use_special(character: int) -> void:
	if clock and clock.locked:
		return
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
		_transform(false, _join_battle)
	%Bag.disabled = overlay.visible or guide.visible or $BagMenu.visible
	$Toolbar.visible = not overlay.visible
	if overlay.visible:
		focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
		$Overlay.show_results(round_data, ends_opening)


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
	if transformation or (defeat_fade and defeat_fade.is_running()):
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
		_transform(true, _return_to_forest)
	else:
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
