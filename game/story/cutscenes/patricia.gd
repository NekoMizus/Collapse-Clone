extends "res://game/story/cutscenes/hall_event.gd"

const Dialogue := preload("res://game/story/dialogue/dialogue.gd")
const PATRICIA := StoryParty.Character.PATRICIA
const CARPET := Vector2(132, 94)
const YUI := Vector2(108, 94)
const BESIDE_YUI := YUI + Vector2(16, 0)

var yui: AnimatedSprite2D
var patricia: AnimatedSprite2D
var ribbon := Sprite2D.new()
var motion: Tween


func _ready() -> void:
	super()
	guild.resident.play(&"idle_left")
	_actor(guild.cat.sprite_frames, Vector2(66, 78))
	_actor(guild.COMPANIONS[STOICA], Vector2(85, 78))
	yui = _actor(guild.player.sprite_frames, YUI)
	patricia = _actor(guild.COMPANIONS[PATRICIA], Vector2(CARPET.x, 162))
	ribbon.texture = preload("res://assets/overworld/southgate/patricia.png")
	ribbon.hframes = 2
	ribbon.frame = 1
	ribbon.hide()
	add_child(ribbon)
	patricia.play(&"walk_up")
	motion = create_tween()
	motion.tween_property(patricia, "position", CARPET, 0.85)
	motion.tween_callback(patricia.play.bind(&"idle_right"))


func intro() -> Array[Dictionary]:
	return [
		{"speaker": "PATRICIA", "text": "Good morn|ing, Guild|mas|ter. La|dies. You may ad|dress me as La|dy Pa|tri|cia."},
		{"text": "A real no|ble! I’m Yu|i, she’s Sto|i|ca, and this lit|tle gen|tle|man is Ku|ro!",
			"voice": Dialogue.BRIGHT, "action": _greet},
		{"speaker": "PATRICIA", "text": "Charmed. In fu|ture, a curt|sy will suf|fice."},
		{"speaker": "GUILDMASTER", "text": "Your folks say you’re here to learn the val|ue of a coin."},
		{"speaker": "PATRICIA", "text": "Moth|er and Fa|ther are mak|ing me join the Guild ov|er a few silk rib|bons."},
		{"speaker": "PATRICIA", "text": "I saved a for|tune! For ev|ery doz|en I bought, they gave me one free."},
		{"speaker": "STOICA", "text": "How man|y free rib|bons did you get?"},
		{"speaker": "PATRICIA", "text": "… Thir|ty.", "action": patricia.play.bind(&"idle_up")},
		{"speaker": "GUILDMASTER", "text": "Right. Beast Di|vi|sion. Your room’s the one with the crown, left of Yu|i’s.",
			"action": patricia.play.bind(&"idle_right")},
		{"speaker": "PATRICIA", "text": "Yu|i, hold still. Who|ev|er tied your hair ought to be sacked.", "action": _approach},
		{"text": "That’d be me!"},
		{"speaker": "PATRICIA", "text": "There. I knew that red would look love|ly on you.", "action": _tie_ribbon},
		{"text": "A pres|ent al|read|y? Pa|tri|cia, are you court|ing me?", "voice": Dialogue.BRIGHT},
		{"speaker": "PATRICIA", "text": "C-Court|ing a com|mon|er? Don’t be ab|surd! It was one of the free ones.",
			"action": _turn_away},
		{"speaker": "STOICA", "text": "The free ones are cot|ton."},
		{"speaker": "PATRICIA", "text": "Well, I could hard|ly give Yu|i cot|ton!", "action": patricia.play.bind(&"idle_left")},
		{"speaker": "PARTY", "text": "Pa|tri|cia joined the par|ty.", "recruit": PATRICIA},
	]


func _greet() -> void:
	# Fast dialogue advances can cut the walk short.
	motion.kill()
	patricia.position = CARPET
	patricia.play(&"idle_left")
	var hop := create_tween()
	hop.tween_property(yui, "position:y", YUI.y - 4, 0.10)
	hop.tween_property(yui, "position:y", YUI.y, 0.12)


func _approach() -> void:
	patricia.play(&"walk_left")
	motion = create_tween()
	motion.tween_property(patricia, "position", BESIDE_YUI, 0.22)
	motion.tween_callback(patricia.play.bind(&"idle_left"))


func _tie_ribbon() -> void:
	motion.kill()
	patricia.position = BESIDE_YUI
	patricia.play(&"idle_left")
	ribbon.position = BESIDE_YUI - Vector2(6, 9)
	ribbon.show()
	motion = create_tween()
	motion.tween_property(ribbon, "position", YUI + Vector2(6, -22), 0.2)
	motion.tween_property(ribbon, "position", YUI + Vector2(-4, -15), 0.18)


func _turn_away() -> void:
	patricia.play(&"idle_right")
	var hop := create_tween()
	hop.tween_property(patricia, "position", BESIDE_YUI + Vector2(4, -4), 0.08)
	hop.tween_property(patricia, "position", CARPET, 0.1)


func leave() -> void:
	guild.resident.play(&"idle_down")
	super()
