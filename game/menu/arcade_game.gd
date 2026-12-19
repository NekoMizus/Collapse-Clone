extends "res://game/main.gd"

signal return_requested
signal level_cleared

var style: ArcadeStyle
var level := 1


func _ready() -> void:
	encounter = style.rules_for(level)
	$Mode.text = "%s   /   LEVEL %02d" % [style.title.to_upper(), level]
	%Escape.tooltip_text = "Return to level select"
	%Escape.accessibility_name = %Escape.tooltip_text
	super._ready()
	set_process(not style.rise_on_clear)
	_show_suit_examples(true)


func _create_round() -> ClassicRound:
	var game := ClassicRound.new(-1, encounter, ClassicRound.BlockSet.SUITS_WITH_BLANKS)
	game.rise_on_clear = style.rise_on_clear
	game.drop_on_clear = style.drop_on_clear
	return game


func _after_bump() -> void:
	super._after_bump()
	if round_data.state == ClassicRound.State.WON:
		level_cleared.emit()


func _sync_controls() -> void:
	super._sync_controls()
	if round_data.state == ClassicRound.State.WON:
		%PlayAgain.text = "Return to levels"
	elif round_data.state == ClassicRound.State.LOST:
		%PlayAgain.text = "Retry level"


func _play_again() -> void:
	if round_data.state == ClassicRound.State.WON:
		_leave_game()
	else:
		_new_game()


func _leave_game() -> void:
	return_requested.emit()
