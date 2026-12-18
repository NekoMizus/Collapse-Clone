extends "res://game/board.gd"

const EMPTY_SHEET := preload("res://assets/blocks/empty_tiles.png")
const SLIMED_SHEET := preload("res://assets/blocks/slimed_faces.png")
const SUIT_SHEET := preload("res://assets/blocks/suit_blocks.png")

# Each atlas row describes the same four suits in the same four colors.
enum Appearance { BLANK, BLANK_HOVER, FACE, FACE_HOVER, SLIMED }
var tiles: Array[Array] = [[], [], [], [], []]


func _ready() -> void:
	for column in NORMAL.size():
		tiles[Appearance.BLANK].append(_tile(EMPTY_SHEET, column, 0))
		tiles[Appearance.BLANK_HOVER].append(_tile(EMPTY_SHEET, column, 1))
		tiles[Appearance.FACE].append(NORMAL[column])
		tiles[Appearance.FACE_HOVER].append(HOVER[column])
		tiles[Appearance.SLIMED].append(_tile(SLIMED_SHEET, column, 0))
	for row in tiles.size():
		@warning_ignore("integer_division")
		for column in SUIT_SHEET.get_width() / TILE:
			tiles[row].append(_tile(SUIT_SHEET, column, row))
	super._ready()


func _tile(sheet: Texture2D, column: int, row: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = sheet
	tile.region = Rect2(column * TILE, row * TILE, TILE, TILE)
	return tile


func block_texture(block: int, highlighted := false) -> Texture2D:
	var battle := round_data as StoryBattleRound
	var kind := StoryBattleRound.block_kind(block)
	var appearance := Appearance.FACE_HOVER if highlighted else Appearance.FACE
	if battle.slime_turns(kind) > 0:
		appearance = Appearance.SLIMED
	elif battle.member_hp(kind) == 0:
		appearance = Appearance.BLANK_HOVER if highlighted else Appearance.BLANK
	var column := StoryBattleRound.shape_of(block) * NORMAL.size() + kind - 1
	return tiles[appearance][column]
