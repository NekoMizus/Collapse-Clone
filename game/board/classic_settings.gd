class_name ClassicSettings
extends Resource

enum BattleMode { CLASSIC, PANIC, STRATEGY }
enum Ability {
	SLIME, BLEED, FLEE, SPLIT, POISON, REGENERATE, DOUBLE_STRIKE, TIME,
	PINCH, SHELL_GUARD, STEAL, SANDCASTLE, SUMMON_CRAB,
}
enum Favor { NEUTRAL, PATRICIA, RIKU, STOICA, YUI }

const DEFAULT_GRID_X := 12
const DEFAULT_GRID_Y := 16
const DEFAULT_ROWS := 20
const DEFAULT_RISE_SPEED := 7.5

## Rows per minute at the start of the round.
@export_range(0.1, 600.0, 0.1, "suffix:rows/min") var rise_speed := DEFAULT_RISE_SPEED:
	set(value):
		rise_speed = clampf(value, 0.1, 600.0)
## Extra rows per minute after each five successful raises, including manual raises.
@export_range(0.0, 600.0, 0.1, "suffix:rows/min") var rise_increase := 0.0:
	set(value):
		rise_increase = clampf(value, 0.0, 600.0)
## Successful row raises required to win.
@export_range(1, 9999) var rows := DEFAULT_ROWS:
	set(value):
		rows = clampi(value, 1, 9999)
## A favored character has twice the draw weight of each other character.
@export var favor := Favor.NEUTRAL:
	set(value):
		favor = value if Favor.values().has(value) else Favor.NEUTRAL
## Allow room for the initial three-block match and an empty row above the opening stack.
@export_range(3, 32) var grid_x := DEFAULT_GRID_X:
	set(value):
		grid_x = clampi(value, 3, 32)
@export_range(4, 32) var grid_y := DEFAULT_GRID_Y:
	set(value):
		grid_y = clampi(value, 4, 32)
## Fraction of the hinted clear's reward charged in points, including any sweep bonus.
@export_range(0.0, 10.0, 0.01, "or_greater") var hint_multiplier := 0.5:
	set(value):
		hint_multiplier = maxf(value, 0.0)

## RPG encounter stats keyed by stat name. Standalone Classic leaves this empty.
@export var enemy_stats: Dictionary[StringName, int] = {}
## Board movement and enemy effects are independent in Story battles.
@export var battle_mode := BattleMode.CLASSIC
@export var ability := Ability.SLIME
## Extra rolls are independent of the primary drop. Quantities default to one.
@export var extra_drop_percent: Dictionary[StringName, int] = {}
@export var max_drop_quantity: Dictionary[StringName, int] = {}
## Item rolled when the enemy is defeated in a Story battle.
@export var drop_item: StringName
@export_range(0, 100, 1, "suffix:%") var drop_chance_percent := 0


func enemy_level(skill: StringName) -> int:
	return maxi(1, enemy_stats.get(skill, 1))
