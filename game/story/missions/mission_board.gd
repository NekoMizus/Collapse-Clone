extends ColorRect

signal accepted(job: int)
signal close_requested

const Missions := preload("res://game/story/missions/missions.gd")
const Card := preload("res://game/story/missions/mission_card.tscn")
const Assignment := Missions.Assignment

@onready var close: Button = $Paper/Close
@onready var cards: HBoxContainer = $Paper/Cards
var offers: Array[int]


func _ready() -> void:
	close.pressed.connect(close_requested.emit)
	for index in Missions.POSTINGS:
		var card := Card.instantiate()
		cards.add_child(card)
		card.accept.pressed.connect(_choose.bind(index))


func open_for(day: int, jobs: Array[int], state: int, current: int) -> void:
	offers = jobs
	$Paper/Day.text = "Day %d" % day
	for index in offers.size():
		cards.get_child(index).display(offers[index], state, current)
	match state:
		Assignment.AVAILABLE:
			$Paper/Hint.text = "Choose one mission. New requests arrive each morning."
		Assignment.ACTIVE:
			$Paper/Hint.text = Missions.JOBS[current].route
		Assignment.REPORT:
			$Paper/Hint.text = "Report to the Guildmaster to collect your reward."
		Assignment.COMPLETE:
			$Paper/Hint.text = "Sleep in Yui’s bed to take a new mission tomorrow."
	show()
	if state == Assignment.AVAILABLE:
		cards.get_child(0).accept.grab_focus()
	else:
		close.grab_focus()


func _choose(index: int) -> void:
	accepted.emit(offers[index])


func handle_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.keycode if event is InputEventKey else KEY_NONE
	var pad: int = event.button_index if event is InputEventJoypadButton else -1
	var focus := get_viewport().gui_get_focus_owner()
	if pad == JOY_BUTTON_B:
		close_requested.emit()
	elif key in [KEY_X, KEY_Z] or pad == JOY_BUTTON_A:
		if focus is Button and is_ancestor_of(focus):
			focus.pressed.emit()
	elif key in [KEY_W, KEY_UP] or pad == JOY_BUTTON_DPAD_UP:
		close.grab_focus()
	elif cards.get_child(0).accept.visible:
		var index := -1 if not focus or focus == close else focus.get_parent().get_index()
		if key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
			index = offers.size() - 1 if index == -1 else posmod(index - 1, offers.size())
		elif key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
			index = (index + 1) % offers.size()
		elif key in [KEY_S, KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN:
			index = maxi(0, index)
		else:
			return
		cards.get_child(index).accept.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()
