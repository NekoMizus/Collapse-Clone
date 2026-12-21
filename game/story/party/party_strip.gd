extends HBoxContainer

signal inspect_requested(character: int)
signal card_input(event: InputEvent, character: int)

const Card := preload("res://game/story/party/party_card.tscn")
const BoardView := preload("res://game/board/board.gd")

var party: StoryParty
var cards: Dictionary[int, Panel] = {}


func setup(data: StoryParty) -> void:
	party = data
	party.roster_changed.connect(refresh)
	party.status_changed.connect(_update_card)
	refresh()


func refresh() -> void:
	var index := 0
	for character in StoryParty.ROSTER:
		if not party.is_active(character):
			if cards.has(character):
				cards[character].free()
				cards.erase(character)
			continue
		if not cards.has(character):
			var card: Panel = Card.instantiate()
			card.name = StoryParty.NAMES[character]
			var inspect: Button = card.get_node("Inspect")
			# Keyboard activation uses pressed. Pointer input shares the map swipe threshold.
			inspect.pressed.connect(inspect_requested.emit.bind(character))
			inspect.gui_input.connect(card_input.emit.bind(character))
			card.get_node("Portrait").texture = BoardView.NORMAL[character - 1]
			card.get_node("Meter").max_value = StoryParty.SPECIAL_MAX
			add_child(card)
			move_child(card, index)
			cards[character] = card
		_update_card(character)
		index += 1


func _update_card(character: int) -> void:
	if not cards.has(character):
		return
	var card := cards[character]
	var hp := party.member_hp(character)
	var maximum := party.member_max_hp(character)
	var charge := party.special_charge(character)
	card.get_node("Health").text = "%d/%d" % [hp, maximum]
	card.get_node("Meter").value = charge
	card.get_node("Special").text = "Ready" if party.special_ready(character) else "Special"
	var poisoned := party.poison_timers.has(character)
	if poisoned:
		card.get_node("Special").text = "Poison"
	card.get_node("Inspect").tooltip_text = "Poisoned • Heal to cure" if poisoned else "View %s’s stats and gear" % card.name
	card.modulate = Color.WHITE if hp > 0 else Color("#bcb3bb")
	card.get_node("Inspect").accessibility_name = "View stats and gear for %s, %d of %d HP, special attack %d%%" % [
			card.name, hp, maximum, charge]
	if poisoned:
		card.get_node("Inspect").accessibility_name += ", poisoned"
