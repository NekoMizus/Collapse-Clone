extends "res://game/board/board.gd"


func _appearance_for(block: int, highlighted: bool) -> Appearance:
	var battle := round_data as StoryBattleRound
	var kind := ClassicRound.block_kind(block)
	if battle.slime_turns(kind) > 0:
		return Appearance.SLIMED
	if battle.member_hp(kind) == 0:
		return Appearance.BLANK_HOVER if highlighted else Appearance.BLANK
	return super._appearance_for(block, highlighted)
