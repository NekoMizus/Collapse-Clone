extends "res://game/board/board.gd"

const SANDCASTLE := preload("res://assets/blocks/sandcastle.png")


func block_texture(block: int, highlighted := false) -> Texture2D:
	if (round_data as StoryBattleRound).sand_turns > 0:
		return SANDCASTLE
	return super(block, highlighted)


func _draw() -> void:
	super()
	if round_data and (round_data as StoryBattleRound).sand_turns > 0:
		for index in hovered:
			draw_rect(Rect2(_position_for(index), Vector2.ONE * TILE).grow(-1), HINT_INNER, false, 2)


func _appearance_for(block: int, highlighted: bool) -> Appearance:
	var battle := round_data as StoryBattleRound
	var kind := ClassicRound.block_kind(block)
	if battle.slime_turns(kind) > 0:
		return Appearance.SLIMED
	if battle.member_hp(kind) == 0:
		return Appearance.BLANK_HOVER if highlighted else Appearance.BLANK
	return super._appearance_for(block, highlighted)
