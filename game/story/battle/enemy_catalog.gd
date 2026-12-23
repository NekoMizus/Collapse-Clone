extends RefCounted

# One entry per selectable opponent, including variants sharing the same rules.
const FEMME := "Femme Futile"
const CRAB_HP := 18
const FOES := {
	"Fern Slime": {
		"region": "Forest", "hp": 48,
		"frames": preload("res://assets/battlers/slime_green.tres"),
		"rules": preload("res://game/story/battle/encounters/slime_encounter.tres"),
	},
	"Dew Slime": {
		"region": "Forest", "hp": 60,
		"frames": preload("res://assets/battlers/slime_blue.tres"),
		"rules": preload("res://game/story/battle/encounters/dew_encounter.tres"),
	},
	"Wood Rabbit": {
		"region": "Forest", "hp": 24,
		"frames": preload("res://assets/battlers/rabbit.tres"),
		"rules": preload("res://game/story/battle/encounters/rabbit_encounter.tres"),
	},
	"Red Fox": {
		"region": "Forest", "hp": 32,
		"frames": preload("res://assets/battlers/fox_red.tres"),
		"rules": preload("res://game/story/battle/encounters/fox_encounter.tres"),
	},
	"Ember Slime": {
		"region": "Forest", "hp": 72, "boss": true,
		"frames": preload("res://assets/battlers/slime_red.tres"),
		"rules": preload("res://game/story/battle/encounters/ember_encounter.tres"),
	},
	"White Wolf": {
		"region": "Mountain", "hp": 48,
		"frames": preload("res://assets/battlers/wolf.tres"),
		"rules": preload("res://game/story/battle/encounters/wolf_encounter.tres"),
	},
	"Snow Fox": {
		"region": "Mountain", "hp": 32,
		"frames": preload("res://assets/battlers/fox_snow.tres"),
		"rules": preload("res://game/story/battle/encounters/fox_encounter.tres"),
	},
	"Alpha Wolf": {
		"region": "Mountain", "hp": 72, "boss": true,
		"frames": preload("res://assets/battlers/alpha.tres"),
		"rules": preload("res://game/story/battle/encounters/alpha_encounter.tres"),
	},
	"Cave Bat": {
		"region": "Cave", "hp": 36,
		"frames": preload("res://assets/overworld/monsters/bat.tres"),
		"rules": preload("res://game/story/battle/encounters/bat_encounter.tres"),
	},
	"Cave Snake": {
		"region": "Cave", "hp": 48,
		"frames": preload("res://assets/overworld/monsters/snake.tres"),
		"rules": preload("res://game/story/battle/encounters/snake_encounter.tres"),
	},
	"Cave Frog": {
		"region": "Cave", "hp": 36,
		"frames": preload("res://assets/overworld/monsters/frog.tres"),
		"rules": preload("res://game/story/battle/encounters/frog_encounter.tres"),
	},
	"Bear": {
		"region": "Cave", "hp": 96, "boss": true,
		"frames": preload("res://assets/overworld/monsters/bear.tres"),
		"rules": preload("res://game/story/battle/encounters/bear_encounter.tres"),
	},
	"Sand Crab": {
		"region": "Beach", "hp": CRAB_HP,
		"frames": preload("res://assets/battlers/sand_crab.tres"),
		"rules": preload("res://game/story/battle/encounters/sand_crab_encounter.tres"),
	},
	"Hermit Crab": {
		"region": "Beach", "hp": CRAB_HP,
		"frames": preload("res://assets/battlers/hermit_crab.tres"),
		"rules": preload("res://game/story/battle/encounters/hermit_crab_encounter.tres"),
	},
	"Seagull": {
		"region": "Beach", "hp": 40,
		"frames": preload("res://assets/battlers/seagull.tres"),
		"rules": preload("res://game/story/battle/encounters/seagull_encounter.tres"),
	},
	"Sandcastle Mimic": {
		"region": "Beach", "hp": 54,
		"frames": preload("res://assets/battlers/sandcastle_mimic.tres"),
		"rules": preload("res://game/story/battle/encounters/sandcastle_mimic_encounter.tres"),
	},
	"Giant Crab": {
		"region": "Beach", "hp": 42, "boss": true,
		"frames": preload("res://assets/battlers/giant_crab.tres"),
		"rules": preload("res://game/story/battle/encounters/giant_crab_encounter.tres"),
	},
	FEMME: {
		# FemmeRound.prepare computes her HP and rules from the starting party.
		"region": "Special", "boss": true,
		"frames": preload("res://assets/battlers/succubus_nurse.tres"),
	},
}

const Ability := ClassicSettings.Ability
const HINTS := {
	Ability.SLIME: "Each rise hits one ally. Slime locks their blocks for 3 rises.",
	Ability.BLEED: "Bleeding costs 1 HP per second for 5s. A Bandage stops it.",
	Ability.FLEE: "Each rise, the enemy hits an ally or flees (1 in 5).",
	Ability.SPLIT: "Each rise, the bat splits its hit between two allies.",
	Ability.POISON: "Poison (1 in 5) eats a block every 2s. Heal to cure it.",
	Ability.REGENERATE: "The frog heals 2 HP after every hit it survives.",
	Ability.DOUBLE_STRIKE: "The bear hits twice as hard on 1 in 5 attacks.",
	Ability.TIME: "Strategy adds two damaging rows. Other switches freeze attacks for 3s while rows rise.",
	Ability.PINCH: "Each rise destroys the hit ally’s largest group, even a pair.",
	Ability.SHELL_GUARD: "After a hit, the hermit doubles defence for your next attack.",
	Ability.STEAL: "Each rise, the gull has a 1 in 5 chance to steal a consumable.",
	Ability.SANDCASTLE: "A sandcastle hides all blocks for 3 rises. Matches still work.",
	Ability.SUMMON_CRAB: "Each hit summons a crab. Defeat it to reach the boss again.",
}
