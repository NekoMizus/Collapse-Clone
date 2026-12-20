extends AudioStreamPlayer

# The camera covers the whole room, so measure from the party instead.
@export var near_db := -14.0
@export var far_db := -24.0
@export var near_distance := 24.0
@export var far_distance := 144.0
@export var fade_seconds := 0.4

var source: Vector2
var listener: Node2D


func _ready() -> void:
	set_process(false)


func fade_in_at(point: Vector2, actor: Node2D) -> void:
	source = point
	listener = actor
	if not playing:
		volume_db = -80.0
		play()
	set_process(true)


func fade_out() -> void:
	listener = null


func _process(delta: float) -> void:
	var target := 0.0
	if is_instance_valid(listener):
		var distance := source.distance_to(listener.position)
		var weight := smoothstep(near_distance, far_distance, distance)
		target = db_to_linear(lerpf(near_db, far_db, weight))
	var level := move_toward(volume_linear, target, db_to_linear(near_db) * delta / fade_seconds)
	if level == 0.0:
		stop()
		set_process(false)
	else:
		volume_linear = level
