class_name ArcadeStyle
extends Resource

@export var id: StringName
@export var title: String
@export var scene: PackedScene
@export var base_rules: ClassicSettings
@export var rise_on_clear := false
@export var drop_on_clear := false
@export_range(1, 999) var level_count := 12
@export var extra_rows_per_level := 2
@export var extra_speed_per_level := 1.0


func rules_for(level: int) -> ClassicSettings:
	var rules := base_rules.duplicate() as ClassicSettings
	var steps := clampi(level, 1, level_count) - 1
	rules.rows += steps * extra_rows_per_level
	rules.rise_speed += steps * extra_speed_per_level
	return rules
