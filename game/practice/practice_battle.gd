extends "res://game/story/battle/battle.gd"

signal rematch_requested
signal setup_requested
signal choose_requested

var duration := 0.0
var items_used := 0


func _ready() -> void:
	encounter_title = "Battle mode"
	party.item_consumed.connect(func(): items_used += 1)
	%Escape.accessibility_name = "Exit Battle"
	%Restart.accessibility_name = "Rematch"
	%Restart.tooltip_text = "Rematch with the same seed"
	var summary := $Overlay/Note/Summary
	$Overlay/ContinueAnywhere.hide()
	summary.get_node("Experience").hide()
	summary.get_node("Loot").hide()
	%PlayAgain.text = "Rematch"
	for caption in ["Change Setup", "Choose Enemy"]:
		var action := %PlayAgain.duplicate() as Button
		action.name = caption.replace(" ", "")
		action.text = caption
		action.unique_name_in_owner = false
		summary.add_child(action)
		action.pressed.connect(setup_requested.emit if caption == "Change Setup" else choose_requested.emit)
	super()


func _update_style() -> void:
	super()
	$Mode.text = $Mode.text.replace("STORY", "PRACTICE")


func _sync_controls() -> void:
	super()
	# Even the sealed Guild encounter can be left in practice.
	%Escape.disabled = guide.visible
	%Escape.tooltip_text = "Exit Battle"


func _show_results() -> void:
	var battle := round_data as StoryBattleRound
	match battle.state:
		ClassicRound.State.WON: %ModalTitle.text = "Victory!"
		ClassicRound.State.LOST: %ModalTitle.text = "Defeat"
		ClassicRound.State.FLED: %ModalTitle.text = "Enemy fled"
	%ModalBody.show()
	%ModalBody.text = ("%s   •   %.1f seconds\n\nDamage dealt   %d       Damage taken   %d\n" +
			"Items used   %d       Seed   %d") % [
			enemy_title, duration, battle.damage_dealt, battle.hp_lost, items_used, random_seed]


func _new_game() -> void:
	if round_data:
		rematch_requested.emit()
	else:
		super()


func _play_again() -> void:
	rematch_requested.emit()


func _leave_game() -> void:
	choose_requested.emit()
