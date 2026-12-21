extends RefCounted

const Dialogue := preload("res://game/story/dialogue/dialogue.gd")
const Job := preload("res://game/story/missions/missions.gd").Job
const Character := StoryParty.Character


static func intro(job: int, boss: OverworldMonster, party: StoryParty) -> Array[Dictionary]:
	var stoica := party.skills_for_clear(Character.STOICA) != null
	var patricia := party.skills_for_clear(Character.PATRICIA) != null
	if not party.skills_for_clear(Character.YUI):
		return _cover_yui(job, boss.title, stoica, patricia)
	match job:
		Job.SLIMES:
			return _ember(boss, stoica, patricia)
		Job.WOLVES:
			return _alpha(boss, stoica, patricia)
		Job.BEAR:
			return _bear(boss, stoica, patricia)
		Job.BEACH:
			return _crab(boss, stoica, patricia)
	return []


static func _yui(text: String, voice := Dialogue.BRIGHT) -> Dictionary:
	return {"speaker": "YUI", "text": text, "voice": voice}


static func _stoica(text: String) -> Dictionary:
	return {"speaker": "STOICA", "text": text}


static func _patricia(text: String) -> Dictionary:
	return {"speaker": "PATRICIA", "text": text}


static func _monster(boss: OverworldMonster, text: String) -> Dictionary:
	return {"speaker": boss.title.to_upper(), "text": text,
			"portrait": boss.sprite_frames.get_frame_texture(&"idle_down", 0)}


static func _ember(boss: OverworldMonster, stoica: bool, patricia: bool) -> Array[Dictionary]:
	if stoica and patricia:
		return [
			_stoica("One bolt of light|ning should do it."),
			_patricia("Stop! There’s a lit|tle frog in|side that slime!"),
			_yui("I see him! Hang on, lit|tle guy! We’ll get you out!"),
			_stoica("The frog is steer|ing."),
		]
	if stoica:
		return [
			_stoica("Stand back. I can boil it off in one spell."),
			_yui("Wait! How far back?", Dialogue.CURIOUS),
			_stoica("South|gate."),
			_yui("Put that down! We’re still IN the woods!"),
		]
	if patricia:
		return [
			_yui("Look, Pa|tri|cia! He’s turned bright red for me!"),
			_patricia("He was red when we got here."),
			_monster(boss, "Ptoo!  (It spits a soggy bouquet at Yui.)"),
			_yui("MY FLOW|ERS! You could’ve just said no!"),
			_patricia("I’d have pressed them in a book. For the re|cord."),
		]
	return [
		_yui("Hey, hot stuff! One bounce for yes, two for no. Date?"),
		_monster(boss, "Boing. Boing."),
		_yui("Oh. Well, thanks for be|ing hon|est…", Dialogue.THOUGHTFUL),
		_monster(boss, "Boing boing boing boing boing."),
		_yui("I CAN COUNT!"),
	]


static func _alpha(boss: OverworldMonster, stoica: bool, patricia: bool) -> Array[Dictionary]:
	if stoica and patricia:
		return [
			_stoica("I have a spell that will si|lence that howl for good."),
			_patricia("You’ll do no such thing! He’s call|ing for his pack."),
			_yui("Can you tell him to take them back up the moun|tain?"),
			_stoica("I did. He sug|gest|ed we go fetch a stick."),
		]
	if stoica:
		return [
			_stoica("Keep him still. One shot through the heart."),
			_yui("Sto|i|ca! We’re here to stop him chas|ing trav|el|ers!"),
			_yui("He gets to keep his heart!", Dialogue.THOUGHTFUL),
			_stoica("You did ask me to steal his heart."),
		]
	if patricia:
		return [
			_yui("What a coat! Can I run my fin|gers through it?"),
			_monster(boss, "Grrrr…  (He snaps at Yui’s hand.)"),
			_patricia("Mind those fin|gers! I was go|ing to hold that hand!"),
			_yui("You were?", Dialogue.CURIOUS),
			_patricia("To check your pulse! Now get be|hind me!"),
		]
	return [
		_yui("Hey, hand|some. Do you howl here of|ten?"),
		_monster(boss, "Awoooo!  (A howl answers from the ridge.)"),
		_yui("Oh! You’re tak|en! Sor|ry!", Dialogue.CURIOUS),
		_monster(boss, "(He kicks snow in her face.)"),
		_yui("I SAID I WAS SOR|RY!"),
	]


static func _bear(boss: OverworldMonster, stoica: bool, patricia: bool) -> Array[Dictionary]:
	if stoica and patricia:
		return [
			_stoica("One me|te|or. I can bring it straight down on him."),
			_patricia("And bur|y ev|ery bat in this cave? Put it back!"),
			_yui("What do you mean, BACK?", Dialogue.CURIOUS),
			_stoica("Look up."),
			_yui("PUT IT BACK!"),
		]
	if stoica:
		return [
			_stoica("Cov|er your ears. One thun|der|clap will drop him."),
			_yui("And the ceil|ing! Look at those cracks!"),
			_stoica("I see them."),
			_yui("Then why are you still count|ing down?!"),
		]
	if patricia:
		return [
			_patricia("He’s hold|ing up one paw. There’s a thorn in it!"),
			_yui("Think he’ll let us pull it out?", Dialogue.CURIOUS),
			_monster(boss, "GRAAAH!  (He swipes with the other paw.)"),
			_patricia("Right. You keep that one bus|y. I’ll get my tweez|ers."),
		]
	return [
		_yui("Big arms, soft fur… How a|bout a bear hug, hand|some?"),
		_monster(boss, "(He scoops up a boulder and hugs it to his chest.)"),
		_yui("You’d rath|er cud|dle a ROCK?", Dialogue.CURIOUS),
		_monster(boss, "(He gives it a little kiss.)"),
		_yui("OH, NOW YOU’RE JUST BE|ING MEAN!"),
	]


static func _crab(boss: OverworldMonster, stoica: bool, patricia: bool) -> Array[Dictionary]:
	if stoica and patricia:
		return [
			_stoica("One spell. How do you like your crab?"),
			_patricia("A|live! Look un|der his shell. He’s shel|ter|ing the lit|tle ones."),
			_yui("Aww! One of them’s wav|ing at us!"),
			_stoica("He’s sig|nal|ing the oth|ers to flank us."),
		]
	if stoica:
		return [
			_stoica("I can fin|ish this with one bolt."),
			_yui("Sto|i|ca, where are your feet?", Dialogue.CURIOUS),
			_stoica("In the wa|ter."),
			_yui("And mine? And Ku|ro’s?"),
			_stoica("I’ll can|cel the light|ning."),
		]
	if patricia:
		return [
			_yui("I drew our names in a heart! Think he’ll like it?"),
			_monster(boss, "(He smooths the sand flat with one claw.)"),
			_yui("HEY! THAT TOOK ME AG|ES!"),
			_patricia("Give me that stick. I’ll show you how to spell my name."),
		]
	return [
		_yui("A moon|lit walk on the beach? Just you and me?"),
		_monster(boss, "Clack!  (He draws a line in the sand.)"),
		_yui("Oh! Is that where we meet?", Dialogue.CURIOUS),
		_monster(boss, "(He points to the far side. Then farther.)"),
		_yui("I’M NOT SWIM|MING HOME!"),
	]


static func _cover_yui(job: int, title: String, stoica: bool, patricia: bool) -> Array[Dictionary]:
	if stoica and patricia:
		return [
			_stoica("I can end this in one spell. Move a|side."),
			_patricia("And leave Yu|i in the blast? You’ll have to go through me first!"),
			_stoica("I’ll use the small one."),
		]
	if patricia:
		return [
			_patricia("Ku|ro, stay with Yu|i. I’ll draw the %s a|way." % title.to_lower()),
			_patricia("I ex|pect you to tell her how dash|ing I looked."),
		]
	if stoica:
		var hazards := {
			Job.SLIMES: "The trees would catch fire.",
			Job.WOLVES: "The snow would come down.",
			Job.BEAR: "The roof would cave in.",
			Job.BEACH: "The sea would con|duct it.",
		}
		return [
			_stoica("One blast would do it. %s" % hazards[job]),
			_stoica("Yu|i would ob|ject. I’ll take the long way."),
		]
	return []
