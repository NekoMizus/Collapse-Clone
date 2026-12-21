extends "res://game/story/overworld/encounter_field.gd"

signal returned_to_wood

const ENTRY := Vector2i(17, 0)


func _ready() -> void:
	map = $Shore
	player = $Shore/Yui
	cat = $Shore/Kuro
	camera = $Shore/Yui/Camera
	ground = $Shore/Sand
	# The beach always has a local boss, independent of the current Guild job.
	on_assignment = true
	boss = $Shore/GiantCrab
	boss_spawn = ground.local_to_map(boss.position - Vector2(0, 8))
	alternate_spawn = Vector2i(21, 5)
	_block_tiles($Shore/Water)
	_block_tiles($Shore/Dunes)
	_block_tiles($Shore/Palms)
	blocked[ground.local_to_map($Shore/Parasol.position - Vector2(0, 8))] = true
	for crab in [$Shore/SandCrab, $Shore/HermitCrab, $Shore/SandCrab2, $Shore/HermitCrab2]:
		crab.health = StoryBattleRound.CRAB_HP
	setup_encounters()
	arrive()


func arrive() -> void:
	facing = Vector2i.DOWN
	cat_facing = facing
	place_party(ENTRY + facing * 2, ENTRY + facing)


func _on_blocked(at: Vector2i) -> void:
	if at.y < 0 and absi(at.x - ENTRY.x) <= 1:
		returned_to_wood.emit()


func _inspect(at: Vector2i) -> void:
	_on_blocked(at)
