class_name BattlePortrait
extends Button

var _shake_multiplier := 1.0
var shake_offset: float:
	set(value):
		shake_offset = value
		$Center/Face.offset.x = value * _shake_multiplier


func show_hit(hp_lost: int, critical: bool) -> void:
	_shake_multiplier = 2.0 if critical else 1.0
	$Center/Hit/Damage.text = "−%d" % hp_lost
	$Reaction.stop()
	$Reaction.play(&"hit")
	$Reaction.advance(0)


func reset_hit() -> void:
	if $Reaction.is_playing():
		$Reaction.advance($Reaction.current_animation_length)
