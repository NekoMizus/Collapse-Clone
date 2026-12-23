class_name ArcadeStyle
extends Resource

@export var id: StringName
@export var title: String
@export var scene: PackedScene
@export var base_rules: ClassicSettings
@export var rise_on_clear := false
@export var flip_gravity := false
@export var drop_on_clear := false
@export var two_sided := false
@export_range(1, 999) var level_count := 12
@export var extra_rows_per_level := 2
@export var extra_speed_per_level := 1.0

var is_puzzle: bool:
	get:
		return id == &"puzzle"


func rules_for(level: int) -> ClassicSettings:
	var rules := base_rules.duplicate() as ClassicSettings
	if is_puzzle:
		rules.grid_x = ClassicSettings.DEFAULT_GRID_X
		rules.grid_y = ClassicSettings.DEFAULT_GRID_Y
		rules.hint_multiplier *= 10.0
		return rules
	if level == 1:
		# The guided boards use a fixed layout, independent of custom level sizes.
		rules.grid_x = ClassicSettings.DEFAULT_GRID_X
		rules.grid_y = ClassicSettings.DEFAULT_GRID_Y
		rules.rows = 4 if rise_on_clear else 1
		if flip_gravity:
			# Practice one push from the new edge before leaving the tutorial.
			rules.rows = ClassicRound.TURNS_PER_FLIP + 1
		return rules
	var steps := clampi(level, 1, level_count) - 1
	rules.rows += steps * extra_rows_per_level
	rules.rise_speed += steps * extra_speed_per_level
	return rules
