extends Node2D

const Guild := preload("res://game/story/overworld/southgate/guild.gd")
const STOICA := StoryParty.Character.STOICA

@onready var guild: Guild = get_parent()


func _ready() -> void:
	# Stage the scene without moving the saved party or its follower trail.
	guild.player.hide()
	guild.cat.hide()
	_hide_followers()
	guild.party.roster_changed.connect(_hide_followers)


func _hide_followers() -> void:
	for actor in guild.followers:
		actor.hide()


func _actor(frames: SpriteFrames, feet: Vector2) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.offset.y = -8
	actor.position = feet
	add_child(actor)
	actor.play(&"idle_right")
	return actor


func leave() -> void:
	guild.party.roster_changed.disconnect(_hide_followers)
	guild.player.show()
	guild.cat.show()
	for actor in guild.followers:
		actor.show()
	queue_free()
