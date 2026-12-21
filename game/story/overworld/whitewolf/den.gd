extends "res://game/story/overworld/encounter_field.gd"

signal left_den

const EXIT := Vector2i(12, 20)


func _ready() -> void:
	map = $Den
	player = $Den/Yui
	cat = $Den/Kuro
	camera = $Den/Yui/Camera
	ground = $Den/Floor
	boss = $Den/Bear
	alternate_spawn = Vector2i(16, 3)
	boss_spawn = ground.local_to_map(boss.position - Vector2(0, 8))
	_block_tiles($Den/Walls)
	_block_tiles($Den/Crystals)
	setup_encounters()
	arrive()


func arrive() -> void:
	facing = Vector2i.UP
	cat_facing = facing
	place_party(EXIT + facing * 2, EXIT + facing)


func _on_blocked(at: Vector2i) -> void:
	if at == EXIT:
		left_den.emit()


func _inspect(at: Vector2i) -> void:
	_on_blocked(at)
