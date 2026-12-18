extends "res://game/board.gd"

const EMPTY_SHEET := preload("res://assets/blocks/empty_tiles.png")
const SLIMED_SHEET := preload("res://assets/blocks/slimed_faces.png")
var slimed_tiles: Array[AtlasTexture] = []
var empty_tiles: Array[AtlasTexture] = []


func _ready() -> void:
	for row in 2:
		for column in NORMAL.size():
			empty_tiles.append(_tile(EMPTY_SHEET, column, row))
	for column in NORMAL.size():
		slimed_tiles.append(_tile(SLIMED_SHEET, column, 0))
	super._ready()


func _tile(sheet: Texture2D, column: int, row: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = Rect2(column * TILE, row * TILE, TILE, TILE)
	return tile


func block_texture(kind: int, highlighted := false) -> Texture2D:
	var battle := round_data as StoryBattleRound
	if battle.slime_turns(kind) > 0:
		return slimed_tiles[kind - 1]
	if battle.member_hp(kind) > 0:
		return super.block_texture(kind, highlighted)
	var row_offset := NORMAL.size() if highlighted else 0
	return empty_tiles[row_offset + kind - 1]
