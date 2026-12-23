extends RefCounted

const Catalog := preload("res://game/story/battle/enemy_catalog.gd")
const FemmeRound := preload("res://game/story/battle/femme_round.gd")
const Character := StoryParty.Character
const MEMBERS := [Character.YUI, Character.PATRICIA, Character.STOICA]

var opponent := "Fern Slime"
var difficulty := StoryDifficulty.Mode.NORMAL
var rating := 0
var opening := StoryBattleRound.Opening.NEUTRAL
var companions: Array[int] = []
var levels: Dictionary[int, Dictionary] = {}
var rescue := true
var full_specials := false
var stocked := true


func _init() -> void:
	for member in MEMBERS:
		levels[member] = {}
		for skill in StorySkills.NAMES:
			levels[member][skill] = 1


func required(member: int) -> bool:
	return member == Character.YUI or (member == Character.STOICA and opponent == Catalog.FEMME)


func included(member: int) -> bool:
	return required(member) or member in companions


func make_party() -> StoryParty:
	var team := StoryParty.new()
	for member in MEMBERS:
		if not included(member):
			continue
		team.invite(member)
		team.skills_for(member).restore({"levels": levels[member]})
	team.rest_at_guild()
	if not full_specials:
		for member in MEMBERS:
			team.spend_special(member)
	if stocked:
		for item in StoryParty.ITEM_DATABASE:
			if StoryParty.is_consumable(item):
				team.add_item(item, 3)
	return team


func prepare_enemy(enemy: OverworldMonster, team: StoryParty) -> void:
	enemy.species = opponent
	if opponent == Catalog.FEMME:
		FemmeRound.prepare(enemy, team)
