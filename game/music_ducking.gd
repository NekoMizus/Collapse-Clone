extends Node

const DUCK_DB := -16.0
const ATTACK_SECONDS := 0.025
const HOLD_SECONDS := 0.25
const RELEASE_SECONDS := 0.35

var effects: Array[AudioStreamPlayer] = []
var hold_left := 0.0
var gain_db := 0.0
@onready var sfx_bus := AudioServer.get_bus_index(&"SFX")
@onready var music_bus := AudioServer.get_bus_index(&"Music")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sample playback after dialogue timers and battle updates have started their cues.
	process_priority = 100
	get_tree().node_added.connect(_track_effect)


func _track_effect(node: Node) -> void:
	if node is AudioStreamPlayer and node.bus == &"SFX":
		effects.append(node)
		node.tree_exiting.connect(effects.erase.bind(node), CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	var release_delta := maxf(0.0, delta - hold_left)
	hold_left = maxf(0.0, hold_left - delta)
	if not AudioServer.is_bus_mute(sfx_bus):
		for player in effects:
			if player.playing and not player.stream_paused:
				hold_left = HOLD_SECONDS
				break

	var target_db := DUCK_DB if hold_left > 0.0 else 0.0
	if gain_db == target_db:
		return
	var fade_step := delta / ATTACK_SECONDS if hold_left > 0.0 else release_delta / RELEASE_SECONDS
	gain_db = move_toward(gain_db, target_db, absf(DUCK_DB) * fade_step)
	AudioServer.set_bus_volume_db(music_bus, gain_db)
