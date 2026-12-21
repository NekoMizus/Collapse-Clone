extends Panel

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
	$Columns.add_child(label)
	return label


func show_member(party: StoryParty, character: int, in_battle := false) -> void:
	var skills := party.skills_for(character)
	$Subject.text = StoryParty.NAMES[character]
	$Subject.add_theme_font_size_override("font_size", 23)
	$Role.text = "PARTY MEMBER" if in_battle else "♥ %d/%d HP" % [
			party.member_hp(character), party.member_max_hp(character)]
	$Special.show()
	$Special/Meter.value = party.special_charge(character)
	$Special/Caption.text = "Special attack"
	if party.special_ready(character):
		$Special/Caption.text = "Special · Press portrait" if in_battle else "Special · Ready"
	progress_heading.text = "Experience"
	for skill in StorySkills.NAMES:
		levels[skill].text = str(skills.level(skill))
		var bonus := party.gear_bonus(character, skill)
		if bonus:
			levels[skill].text += " +%d" % bonus
		progress[skill].text = "%d / %d" % [skills.experience(skill), skills.next_level_cost(skill)]


func show_enemy(battle: StoryBattleRound, opponent_name: String) -> void:
	$Subject.text = opponent_name
	$Subject.add_theme_font_size_override("font_size", 18 if opponent_name.length() > 13 else 23)
	$Role.text = "OPPONENT"
	$Special.hide()
	progress_heading.text = "XP per block"
	for skill in StorySkills.NAMES:
		var enemy_level := battle.enemy_level(skill)
		levels[skill].text = str(enemy_level)
		if skill == &"defence":
			levels[skill].text = str(battle.enemy_defence())
		progress[skill].text = "× %d" % battle.xp_per_block(skill)
