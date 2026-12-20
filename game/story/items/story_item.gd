class_name StoryItem
extends Resource

@export var display_name: String
@export var icon: Texture2D
@export var description: String
@export_range(0, 1000) var heal_hp := 1
@export_range(0, 1000) var sale_price := 0
