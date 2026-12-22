extends RefCounted

# Job numbers are stored in story saves.
enum Job { SLIMES, WOLVES, BEAR, BEACH }
enum Assignment { AVAILABLE, ACTIVE, REPORT, COMPLETE }

const POSTINGS := 3
const GOLD := 500
const GELATIN := 2
const RABBIT := {"name": "Wood Rabbit", "count": 3, "optional": true,
	"icon": preload("res://assets/overworld/monsters/rabbit.tres")}
const JOBS := {
	Job.SLIMES: {
		"location": "Alderfall Wood", "style": "Classic", "difficulty": "Easy",
		"landscape": preload("res://assets/ui/missions/wood.png"), "sky": Color("#daf3e5"),
		"route": "Take the south gate to Alderfall Wood and clear the slimes.",
		"boss": "Ember Slime", "icon": preload("res://assets/overworld/monsters/slime_red.tres"),
		"enemies": [
			{"name": "Fern Slime", "count": 3, "icon": preload("res://assets/overworld/monsters/slime_green.tres")},
			{"name": "Dew Slime", "count": 3, "icon": preload("res://assets/overworld/monsters/slime_blue.tres")},
			RABBIT,
			{"name": "Red Fox", "count": 1, "optional": true, "icon": preload("res://assets/overworld/monsters/fox_red.tres")},
		],
	},
	Job.WOLVES: {
		"location": "White Wolf Mountain", "style": "Panic", "difficulty": "Medium",
		"landscape": preload("res://assets/ui/missions/mountain.png"), "sky": Color("#dfefff"),
		"route": "Follow the east trail in Alderfall Wood and clear the pack.",
		"boss": "Alpha Wolf", "icon": preload("res://assets/overworld/monsters/alpha.tres"),
		"enemies": [
			{"name": "White Wolf", "count": 7, "icon": preload("res://assets/overworld/monsters/wolf.tres")},
			RABBIT,
			{"name": "Snow Fox", "count": 1, "optional": true, "icon": preload("res://assets/overworld/monsters/fox_snow.tres")},
		],
	},
	Job.BEAR: {
		"location": "Bear Cave", "style": "Panic", "difficulty": "Hard", "gold": GOLD,
		"landscape": preload("res://assets/ui/missions/cave.png"), "sky": Color("#e9ddfa"),
		"route": "Head east in Alderfall Wood. Clear the lower cave on White Wolf Mountain.",
		"boss": "Bear", "icon": preload("res://assets/overworld/monsters/bear.tres"),
		"enemies": [
			{"name": "Cave Bat", "count": 2, "icon": preload("res://assets/overworld/monsters/bat.tres")},
			{"name": "Cave Snake", "count": 2, "icon": preload("res://assets/overworld/monsters/snake.tres")},
			{"name": "Cave Frog", "count": 1, "style": "Classic", "icon": preload("res://assets/overworld/monsters/frog.tres")},
		],
	},
	Job.BEACH: {
		"location": "Shellbell Beach", "style": "Strategy", "difficulty": "Hard", "gold": GOLD,
		"landscape": preload("res://assets/ui/missions/beach.png"), "sky": Color("#ffe7bd"),
		"route": "Follow the south trail through Alderfall Wood and clear the beach.",
		"boss": "Giant Crab", "icon": preload("res://assets/overworld/monsters/giant_crab.tres"),
		"enemies": [
			{"name": "Sand Crab", "count": 2, "icon": preload("res://assets/overworld/monsters/sand_crab.tres")},
			{"name": "Hermit Crab", "count": 2, "icon": preload("res://assets/overworld/monsters/hermit_crab.tres")},
			{"name": "Seagull", "count": 2, "style": "Panic", "pose": &"idle_left",
				"icon": preload("res://assets/overworld/monsters/seagull.tres")},
			{"name": "Sandcastle Mimic", "count": 1, "icon": preload("res://assets/overworld/monsters/sandcastle_mimic.tres")},
		],
	},
}


static func draw(previous: Array, keep: int) -> Array[int]:
	var pool := JOBS.keys()
	pool.shuffle()
	var offers: Array[int] = []
	if keep in pool:
		offers.append(keep)
	# Always include a fresh location when the pool allows it.
	for id in pool:
		if id != keep and id not in previous:
			offers.append(id)
			break
	for id in pool:
		if id not in offers:
			offers.append(id)
		if offers.size() == POSTINGS:
			break
	offers.shuffle()
	return offers


static func restore(saved: Variant, keep: int) -> Array[int]:
	var offers: Array[int] = []
	if saved is Array:
		for id in saved:
			if id is int and id in JOBS and id not in offers:
				offers.append(id)
	if offers.size() != POSTINGS or (keep in JOBS and keep not in offers):
		return draw([], keep)
	return offers
