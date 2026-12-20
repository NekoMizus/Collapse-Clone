extends Node2D

const Guild := preload("res://game/story/overworld/southgate/guild.gd")
const FemmeRound := preload("res://game/story/battle/femme_round.gd")
const STOICA := StoryParty.Character.STOICA
const MARK := Vector2(144, 92)
const CLOCK := Vector2(116, 80)

var nurse := OverworldMonster.new()
var stoica: AnimatedSprite2D
var older := Sprite2D.new()
var syringe := Sprite2D.new()
var sound := AudioStreamPlayer.new()
var motion: Tween
var ticks := 0.0
var resolved := false


func _actor(frames: SpriteFrames, feet: Vector2) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.offset.y = -8
	actor.position = feet
	add_child(actor)
	actor.play(&"idle_right")
	return actor


func _ready() -> void:
	var guild := get_parent() as Guild
	# Stage the scene without moving the saved party or its follower trail.
	guild.player.hide()
	guild.cat.hide()
	for actor in guild.followers:
		actor.hide()
	_actor(guild.player.sprite_frames, Vector2(101, 79))
	_actor(guild.cat.sprite_frames, Vector2(83, 77))
	stoica = _actor(preload("res://assets/overworld/party/stoica.tres"), CLOCK + Vector2(0, 12))
	stoica.show_behind_parent = true
	older.show_behind_parent = true
	older.texture = preload("res://assets/overworld/southgate/stoica_older.png")
	older.position = CLOCK
	older.hide()
	add_child(older)
	nurse.title = "Femme Futile"
	nurse.battler = preload("res://assets/battlers/succubus_nurse.tres")
	nurse.sprite_frames = preload("res://assets/overworld/monsters/succubus_nurse.tres")
	nurse.offset.y = -8
	nurse.position = Vector2(136, 168)
	add_child(nurse)
	syringe.texture = preload("res://assets/overworld/southgate/time_syringe.png")
	syringe.position = Vector2(134, 84)
	syringe.hide()
	add_child(syringe)
	sound.bus = &"SFX"
	sound.volume_db = -16
	sound.stream = preload("res://assets/audio/battle/stoica_cast.wav")
	add_child(sound)


func _femme(text: String) -> Dictionary:
	return {"speaker": "FEMME FUTILE", "text": text,
			"portrait": nurse.sprite_frames.get_frame_texture(&"idle_down", 0)}


func intro(rematch: bool) -> Array[Dictionary]:
	if rematch:
		_arrive()
		_set_age(true)
		return [
			_femme("Back for a second opinion?"),
			{"speaker": "STOICA", "text": "Five ris|es per style. Watch her clock. I’ll take the blue blocks."},
		]
	nurse.play(&"walk_up")
	motion = create_tween()
	motion.tween_property(nurse, "position", Vector2(136, 96), 0.8)
	motion.tween_property(nurse, "position", MARK, 0.10)
	motion.tween_callback(_arrive)
	return [
		_femme("Make way for Nurse Femme Futile! I’m here to cure waiting."),
		_femme("I love being a sexy woman. Why should any girl have to wait to grow up?"),
		{"text": "Sto|i|ca, look out! That suc|cu|bus has a sy|ringe!", "action": _draw_syringe},
		_femme("Estrogen, darling. And a time spell to give you ten birthdays in a tick!"),
		{"text": "She jabbed you! Sto|i|ca, you’re get|ting tall|er!", "action": _inject},
		{"speaker": "STOICA", "text": "I was al|read|y over a thou|sand. Now my knees can pre|dict rain."},
		_femme("See how easy that was? I can do the whole kingdom by lunch!"),
		{"text": "Those years be|long to them! Give Sto|i|ca hers back!"},
		{"speaker": "STOICA", "text": "I’ll fight with you. She shifts time ev|ery five ris|es."},
	]


func _arrive() -> void:
	nurse.position = MARK
	nurse.play(&"idle_left")


func _draw_syringe() -> void:
	motion.kill()
	_arrive()
	syringe.show()


func _inject() -> void:
	motion = create_tween()
	motion.tween_property(syringe, "position:x", 128.0, 0.14)
	motion.tween_callback(sound.play)
	motion.tween_property(syringe, "position:x", 135.0, 0.1)
	motion.tween_callback(syringe.hide)
	_turn_clock(true)


func _set_age(aged: bool) -> void:
	older.visible = aged
	stoica.visible = not aged


func _turn_clock(forward: bool) -> void:
	motion.tween_method(_tick, 0.0, 0.5, 0.38)
	motion.tween_callback(_set_age.bind(forward))
	motion.tween_method(_tick, 0.5, 1.0, 0.38)


func _tick(progress: float) -> void:
	ticks = progress
	queue_redraw()


func _draw() -> void:
	if ticks <= 0.0 or ticks >= 1.0:
		return
	var radius := 16.0 + roundf(sin(PI * ticks) * 4)
	for hour in 12:
		var point := CLOCK + (Vector2.UP.rotated(TAU * hour / 12.0) * radius).round()
		draw_rect(Rect2(point - Vector2.ONE, Vector2(3, 3)), Color("431730"))
		draw_rect(Rect2(point, Vector2.ONE), Color("ffeba0"))
	for hand: float in [1.0, 3.0]:
		var angle := TAU * ticks * hand * (1 if nurse.visible else -1)
		var tip := Vector2.UP.rotated(angle) * (radius - (9 if hand == 1 else 4))
		draw_line(CLOCK, CLOCK + tip.round(), Color("6e2040"), 2.0)
		draw_line(CLOCK, CLOCK + tip.round(), Color("fff5c9"))


func configure_battle(battle: Control, party: StoryParty) -> void:
	var team := StoryParty.new()
	team.restore(party.snapshot())
	team.invite(STOICA)
	team.rest_at_guild()
	FemmeRound.prepare(nurse, team)
	battle.party = team
	battle.encounter_title = "Stolen time"
	var music := battle.get_node("BattleMusic") as AudioStreamPlayer
	music.stream = load("res://assets/audio/music/urban_boss_battle.ogg")
	music.volume_db = -27


func outcome(victory: bool, team: StoryParty, party: StoryParty) -> Array[Dictionary]:
	resolved = true
	# Keep XP and bag changes, but respect the player's earlier invitation.
	var saved := team.snapshot()
	if party.skills_for(STOICA):
		saved.members[STOICA].active = party.is_active(STOICA)
	else:
		saved.members.erase(STOICA)
	party.restore(saved)
	party.rest_at_guild()
	if motion:
		motion.kill()
	_set_age(true)
	syringe.hide()
	if not victory:
		return [
			_femme("Time’s up! I’ll see you here again, darlings."),
			{"speaker": "STOICA", "text": "We can try a|gain. Re|turn to the hall by the end of day sev|en."},
		]
	nurse.hide()
	sound.play()
	motion = create_tween()
	_turn_clock(false)
	return [
		{"text": "Her clock’s run|ning back|wards! Sto|i|ca, you’re back!"},
		{"speaker": "STOICA", "text": "I’ll be charg|ing her a late fee. Ten years, com|pound|ed dai|ly."},
	]


func leave() -> void:
	var guild := get_parent() as Guild
	guild.player.show()
	guild.cat.show()
	for actor in guild.followers:
		actor.show()
	queue_free()
