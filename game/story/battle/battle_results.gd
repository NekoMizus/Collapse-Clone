extends ColorRect


func show_results(battle: StoryBattleRound, ends_opening: bool, opponent: String) -> void:
	var won := battle.state == ClassicRound.State.WON
	%ModalTitle.text = "Victory!" if won else "Overwhelmed!"
	var fled := battle.state == ClassicRound.State.FLED
	if fled:
		%ModalTitle.text = "%s fled!" % opponent.trim_prefix("Wood ")
	# The opening Ember fight leads into Stoica's rescue instead of a retreat.
	%ModalBody.visible = not won and not fled and not ends_opening
	if %ModalBody.visible:
		if battle.party.kuro_transformed:
			%ModalBody.text = "Riku fell too. The party needs to recover." if battle.party_defeated else "The stack overflowed. Riku retreats."
		elif battle.party_defeated:
			%ModalBody.text = "The party ran out of HP. Kuro leads them to safety to recover."
		else:
			%ModalBody.text = "The stack overflowed. Yui and Kuro step back to catch their breath."

	for child in %Skills.get_children() + %Items.get_children():
		child.free()
	%TotalXP.text = "+%d XP" % battle.earned_xp
	%Skills.visible = battle.earned_xp > 0
	if %Skills.visible:
		_show_skills(battle)
	_show_items(battle.drops)
	if battle.gold:
		%NoItems.visible = true
		%NoItems.text = "+%d gold" % battle.gold
	else:
		%NoItems.text = "None"


func _show_items(drops: Dictionary[StringName, int]) -> void:
	%NoItems.visible = drops.is_empty()
	%Items.visible = not drops.is_empty()
	for item in drops:
		var definition := StoryParty.ITEM_DATABASE[item]
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture = definition.icon
		%Items.add_child(icon)
		var label := _label(definition.display_name)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		%Items.add_child(label)
		%Items.add_child(_label("×%d" % drops[item]))


func _show_skills(battle: StoryBattleRound) -> void:
	var member_heading := _label("Member", true)
	member_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	%Skills.add_child(member_heading)
	for skill in StorySkills.NAMES:
		var title := "HP" if skill == &"hp" else String(skill).capitalize()
		%Skills.add_child(_label("%s %s" % [StoryBattleRound.SUIT_BY_SKILL[skill], title], true))
	for member in StoryParty.ROSTER:
		if not battle.earned_xp_by_member.has(member):
			continue
		var member_name: String = StoryParty.NAMES[member]
		if member == StoryParty.Character.RIKU and not battle.party.skills_for(member):
			member_name = "Kuro"
		%Skills.add_child(_label(member_name))
		for skill in StorySkills.NAMES:
			var xp: int = battle.earned_xp_by_member[member].get(skill, 0)
			var value := _label("+%d" % xp if xp else "–")
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			%Skills.add_child(value)


func _label(caption: String, heading := false) -> Label:
	var label := Label.new()
	label.text = caption
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14 if heading else 17)
	label.add_theme_color_override("font_color", Color("#53685a") if heading else Color("#584352"))
	if heading:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
