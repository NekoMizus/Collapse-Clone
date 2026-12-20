class_name StoryItem
extends Resource

@export var display_name: String
@export var icon: Texture2D
@export var description: String
@export_range(0, 1000) var heal_hp := 1
@export_range(0, 100) var restore_special := 0

@export_group("Guild Bench")
## Key items stay in the bag regardless of their sale price.
@export var key_item := false
## Coins paid overnight for each copy on display.
@export_range(1, 1000, 1, "or_greater", "suffix:coins") var sale_price := 5
