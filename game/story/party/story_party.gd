class_name StoryParty
extends RefCounted

signal roster_changed
signal item_consumed
signal status_changed(character: int)

# Character IDs are also the color IDs carried by Classic board cells.
const HP_PER_LEVEL := 10
const SPECIAL_MAX := 100
const SPECIAL_PER_HP_LOST := 3
const STEPS_PER_SPECIAL_POINT := 50
const HiddenItems := preload("res://game/story/items/hidden_items.gd")
const ITEM_DATABASE: Dictionary[StringName, StoryItem] = {
	&"crab_claw": preload("res://game/story/items/definitions/crab_claw.tres"),
	&"bucket_of_sand": preload("res://game/story/items/definitions/bucket_of_sand.tres"),
	&"shell": preload("res://game/story/items/definitions/shell.tres"),
	&"raw_bird_meat": preload("res://game/story/items/definitions/raw_bird_meat.tres"),
	&"feather": preload("res://game/story/items/definitions/feather.tres"),
	&"hot_dog": preload("res://game/story/items/definitions/hot_dog.tres"),
	&"royal_carapace": preload("res://game/story/items/definitions/royal_carapace.tres"),
	&"bat_wings": preload("res://game/story/items/definitions/bat_wings.tres"),
	&"snake_venom": preload("res://game/story/items/definitions/snake_venom.tres"),
	&"snake_hide": preload("res://game/story/items/definitions/snake_hide.tres"),
	&"frog_legs": preload("res://game/story/items/definitions/frog_legs.tres"),
	&"bear_hide": preload("res://game/story/items/definitions/bear_hide.tres"),
	&"bear_claw": preload("res://game/story/items/definitions/bear_claw.tres"),
	&"raw_rabbit_meat": preload("res://game/story/items/definitions/raw_rabbit_meat.tres"),
	&"rabbit_hide": preload("res://game/story/items/definitions/rabbit_hide.tres"),
	&"white_wolf_pelt": preload("res://game/story/items/definitions/white_wolf_pelt.tres"),
	&"frostfang": preload("res://game/story/items/definitions/frostfang.tres"),
	&"alphafang": preload("res://game/story/items/definitions/alphafang.tres"),
	&"silver_whisker": preload("res://game/story/items/definitions/silver_whisker.tres"),
	&"coral_axe": preload("res://game/story/items/definitions/coral_axe.tres"),
	&"tide_shield": preload("res://game/story/items/definitions/tide_shield.tres"),
	&"scale_mail": preload("res://game/story/items/definitions/scale_mail.tres"),
	&"frost_saber": preload("res://game/story/items/definitions/frost_saber.tres"),
	&"mint_salve": preload("res://game/story/items/definitions/mint_salve.tres"),
	&"star_elixir": preload("res://game/story/items/definitions/star_elixir.tres"),
	&"mana_potion": preload("res://game/story/items/definitions/mana_potion.tres"),
	&"bandage": preload("res://game/story/items/definitions/bandage.tres"),
	&"gelatin": preload("res://game/story/items/definitions/gelatin.tres"),
	&"magical_girl_manga": preload("res://game/story/items/definitions/magical_girl_manga.tres"),
	&"red_bomb": preload("res://game/story/items/definitions/red_bomb.tres"),
	&"purple_bomb": preload("res://game/story/items/definitions/purple_bomb.tres"),
	&"blue_bomb": preload("res://game/story/items/definitions/blue_bomb.tres"),
	&"green_bomb": preload("res://game/story/items/definitions/green_bomb.tres"),
	&"black_bomb": preload("res://game/story/items/definitions/black_bomb.tres"),
}
enum Shop { APOTHECARY, BLACKSMITH }
# Each fee pays for one item. Guild bench sale prices are independent.
const RECIPES := {
	Shop.APOTHECARY: {
		&"mint_salve": {"fee": 5, "ingredients": {&"gelatin": 2}},
		&"bandage": {"fee": 5, "ingredients": {&"white_wolf_pelt": 1}},
		&"mana_potion": {"fee": 10, "ingredients": {&"bat_wings": 1, &"feather": 1}},
		&"star_elixir": {"fee": 20, "ingredients": {&"snake_venom": 1, &"silver_whisker": 1}},
	},
	Shop.BLACKSMITH: {
		&"coral_axe": {"fee": 20, "ingredients": {&"crab_claw": 2}},
		&"tide_shield": {"fee": 25, "ingredients": {&"shell": 2, &"crab_claw": 1}},
		&"scale_mail": {"fee": 40, "ingredients": {&"snake_hide": 2, &"bear_hide": 1}},
		&"frost_saber": {"fee": 50, "ingredients": {&"frostfang": 1, &"bear_claw": 1}},
	},
}
# One-based board kinds, followed by ClassicRound.BLACK_KIND.
const DYES := {&"red_bomb": "Red", &"blue_bomb": "Blue", &"green_bomb": "Green", &"purple_bomb": "Purple"}
const BOMBS: Array[StringName] = [&"red_bomb", &"purple_bomb", &"blue_bomb", &"green_bomb", &"black_bomb"]
const Character := ClassicSettings.Favor
const GearSlot := StoryItem.GearSlot
const COMPANIONS := [Character.STOICA, Character.PATRICIA]
const ROSTER: Array[int] = [Character.YUI, Character.PATRICIA, Character.RIKU, Character.STOICA]
const NAMES := {
	Character.YUI: "Yui", Character.PATRICIA: "Patricia",
	Character.RIKU: "Riku", Character.STOICA: "Stoica",
}

const POISON_INTERVAL := 2.0
# Time until each poisoned member loses a block, counted only on active boards.
var poison_timers: Dictionary[int, float] = {}
var _hp: Dictionary[int, int] = {}
var _special: Dictionary[int, int] = {}
var _walk_steps := 0
var _members: Dictionary[int, StorySkills] = {}
var kuro_transformed := false
var _kuro_skills := StorySkills.new()
var _resting: Array[int] = []
var display: Dictionary[StringName, int] = {}
var coins := 0
var day := 1
var replenish: HiddenItems = preload("res://game/story/items/hidden_items.tres").duplicate()
var last_potion_day := 0
var last_bandage_day := 0
var bakery_order: StringName
var bakery_ready_day := 0
var crate_bomb: StringName = BOMBS.pick_random()
var last_crate_day := 0
var crate_empty: bool:
	get:
		return not hidden_item_ready(last_crate_day, replenish.guild_crate)
var _items: Dictionary[StringName, int] = {}
# Worn copies leave the bag, so the bench and other members only see spares.
var _gear: Dictionary[int, Dictionary] = {}


func _init() -> void:
	unlock(Character.YUI)


func unlock(character: int) -> void:
	if NAMES.has(character) and not _members.has(character):
		_create_member(character)
		_hp[character] = member_max_hp(character)
		_special[character] = 0
		roster_changed.emit()


func transform_kuro() -> void:
	if not is_defeated() or _members.has(Character.RIKU):
		return
	kuro_transformed = true
	_members[Character.RIKU] = _kuro_skills
	_kuro_skills.hp_leveled_up.connect(_on_hp_leveled_up.bind(Character.RIKU))
	_hp[Character.RIKU] = member_max_hp(Character.RIKU)
	_special[Character.RIKU] = 0
	roster_changed.emit()


func return_to_cat() -> void:
	if not kuro_transformed:
		return
	kuro_transformed = false
	_kuro_skills.hp_leveled_up.disconnect(_on_hp_leveled_up.bind(Character.RIKU))
	_members.erase(Character.RIKU)
	poison_timers.erase(Character.RIKU)
	_hp.erase(Character.RIKU)
	_special.erase(Character.RIKU)
	roster_changed.emit()


func is_active(character: int) -> bool:
	return _members.has(character) and character not in _resting


func dismiss_companions() -> void:
	# Kuro is Riku’s field form and stays with Yui.
	for character in COMPANIONS:
		if is_active(character):
			_resting.append(character)
	roster_changed.emit()


func invite(character: int) -> void:
	if character in _resting:
		_resting.erase(character)
		roster_changed.emit()
	else:
		unlock(character)


func _create_member(character: int) -> void:
	var skills := StorySkills.new()
	_members[character] = skills
	_gear[character] = {}
	skills.hp_leveled_up.connect(_on_hp_leveled_up.bind(character))


func inflict_poison(character: int) -> void:
	if is_active(character) and member_hp(character) > 0 and not poison_timers.has(character):
		poison_timers[character] = POISON_INTERVAL
		status_changed.emit(character)


func _heal_to(character: int, hp: int) -> void:
	poison_timers.erase(character)
	_hp[character] = hp
	status_changed.emit(character)


func _on_hp_leveled_up(character: int) -> void:
	_heal_to(character, member_max_hp(character))


func skills_for(character: int) -> StorySkills:
	return _members.get(character)


func skills_for_clear(character: int) -> StorySkills:
	# Kuro travels with the party even when Riku has no battle portrait.
	if character == Character.RIKU and not _members.has(character):
		return _kuro_skills
	return skills_for(character) if is_active(character) and member_hp(character) > 0 else null


func total_speed() -> int:
	var speed := 0
	for character: int in _members:
		if is_active(character):
			speed += _members[character].level(&"speed")
	return speed


func lowest_speed() -> int:
	var lowest := _members[Character.YUI].level(&"speed")
	for character: int in _members:
		if is_active(character):
			lowest = mini(lowest, _members[character].level(&"speed"))
	return lowest


func member_hp(character: int) -> int:
	return _hp.get(character, 0)


func member_max_hp(character: int) -> int:
	var skills := skills_for(character)
	return skills.level(&"hp") * HP_PER_LEVEL if skills else 0


func special_charge(character: int) -> int:
	return _special.get(character, 0)


func charge_special(character: int, amount: int) -> void:
	if is_active(character) and amount > 0 and _special[character] < SPECIAL_MAX:
		_special[character] = mini(SPECIAL_MAX, _special[character] + amount)
		status_changed.emit(character)


func special_ready(character: int) -> bool:
	return member_hp(character) > 0 and special_charge(character) == SPECIAL_MAX


func spend_special(character: int) -> bool:
	if not is_active(character) or not special_ready(character):
		return false
	_special[character] = 0
	status_changed.emit(character)
	return true


func record_walk_step() -> void:
	_walk_steps += 1
	if _walk_steps == STEPS_PER_SPECIAL_POINT:
		_walk_steps = 0
		for character: int in _members:
			charge_special(character, 1)


func held_items() -> Array[StringName]:
	return _items.keys()


func item_count(item: StringName) -> int:
	return _items.get(item, 0)


func add_item(item: StringName, quantity := 1) -> bool:
	if quantity <= 0 or not ITEM_DATABASE.has(item):
		return false
	_items[item] = item_count(item) + quantity
	return true


func _remove_item(item: StringName, quantity := 1) -> void:
	_items[item] -= quantity
	if _items[item] == 0:
		_items.erase(item)


static func is_consumable(item: StringName) -> bool:
	var definition := ITEM_DATABASE[item]
	if definition.key_item or definition.gear_slot != GearSlot.NONE:
		return false
	return definition.heal_hp > 0 or definition.restore_special > 0 or item == &"bandage" or item in BOMBS


func steal_consumable(rng: RandomNumberGenerator) -> StringName:
	var choices: Array[StringName] = []
	for item in _items:
		if is_consumable(item):
			choices.append(item)
	if choices.is_empty():
		return &""
	var stolen := choices[rng.randi_range(0, choices.size() - 1)]
	_remove_item(stolen)
	return stolen


func equipped(character: int, slot: GearSlot) -> StringName:
	return _gear[character].get(slot, &"") if _gear.has(character) else &""


func available_gear(slot: GearSlot) -> Array[StringName]:
	var choices: Array[StringName] = []
	if slot in StoryItem.SLOT_NAMES:
		for item in _items:
			if ITEM_DATABASE[item].gear_slot == slot:
				choices.append(item)
	return choices


func change_gear(character: int, slot: GearSlot, item: StringName = &"") -> bool:
	# Riku's temporary battle form has no persistent equipment.
	if not is_active(character) or not _gear.has(character) or slot not in StoryItem.SLOT_NAMES:
		return false
	var previous := equipped(character, slot)
	if item == previous:
		return false
	if item != &"":
		if item_count(item) == 0 or ITEM_DATABASE[item].gear_slot != slot:
			return false
		_remove_item(item)
		_gear[character][slot] = item
	else:
		_gear[character].erase(slot)
	if previous != &"":
		add_item(previous)
	return true


func _slot_bonus(character: int, slot: GearSlot) -> int:
	var item := equipped(character, slot)
	return ITEM_DATABASE[item].gear_bonus if item != &"" else 0


func shield_bonus() -> int:
	# The original party bonus still applies once, even with several shields.
	if item_count(&"royal_carapace") > 0:
		return 1
	for character in _gear:
		if is_active(character) and equipped(character, GearSlot.SHIELD) == &"royal_carapace":
			return 1
	return 0


func gear_bonus(character: int, skill: StringName) -> int:
	match skill:
		&"attack":
			return _slot_bonus(character, GearSlot.WEAPON)
		&"defence":
			return _slot_bonus(character, GearSlot.SHIELD) + _slot_bonus(character, GearSlot.ARMOR) + shield_bonus()
	return 0


func move_to_display(item: StringName) -> bool:
	if item_count(item) == 0 or ITEM_DATABASE[item].key_item:
		return false
	_remove_item(item)
	display[item] = display.get(item, 0) + 1
	return true


func reclaim(item: StringName) -> bool:
	if not display.has(item) or not add_item(item):
		return false
	display[item] -= 1
	if display[item] == 0:
		display.erase(item)
	return true


func display_value() -> int:
	var total := 0
	for item in display:
		total += display[item] * ITEM_DATABASE[item].sale_price
	return total


static func coin_text(amount: int) -> String:
	return "1 coin" if amount == 1 else "%d coins" % amount


func can_craft(shop: Shop, item: StringName) -> bool:
	if not RECIPES.has(shop) or not RECIPES[shop].has(item):
		return false
	var recipe: Dictionary = RECIPES[shop][item]
	if coins < recipe.fee:
		return false
	for ingredient: StringName in recipe.ingredients:
		if item_count(ingredient) < recipe.ingredients[ingredient]:
			return false
	return true


func craft(shop: Shop, item: StringName) -> bool:
	if not can_craft(shop, item) or not add_item(item):
		return false
	var recipe: Dictionary = RECIPES[shop][item]
	coins -= recipe.fee
	for ingredient: StringName in recipe.ingredients:
		_remove_item(ingredient, recipe.ingredients[ingredient])
	return true


func order_jelly(dye: StringName) -> bool:
	if bakery_order != &"" or dye not in DYES or item_count(&"gelatin") == 0:
		return false
	_remove_item(&"gelatin")
	bakery_order = dye
	bakery_ready_day = day + 1
	return true


func collect_jelly() -> bool:
	if bakery_order == &"" or day < bakery_ready_day or not add_item(bakery_order):
		return false
	bakery_order = &""
	bakery_ready_day = 0
	return true


func hidden_item_ready(last_taken: int, interval: int) -> bool:
	return last_taken == 0 or (interval > 0 and day - last_taken >= interval)


func pickup_day(saved: Dictionary, key: String, old_flag: String) -> int:
	# Older saves only recorded whether the item was taken. Start its wait on the saved day.
	return clampi(saved.get(key, day if saved.get(old_flag, false) else 0), 0, day)


func collect_crate_bomb() -> bool:
	if crate_empty or not add_item(crate_bomb):
		return false
	last_crate_day = day
	return true


func spend_bandage() -> bool:
	if not item_count(&"bandage"):
		return false
	_remove_item(&"bandage")
	item_consumed.emit()
	return true


func spend_bomb(item: StringName) -> bool:
	if item not in BOMBS or item_count(item) == 0:
		return false
	_remove_item(item)
	item_consumed.emit()
	return true


func sleep() -> int:
	var earnings := display_value()
	coins += earnings
	display.clear()
	day += 1
	if not crate_empty:
		var choices := BOMBS.duplicate()
		choices.erase(crate_bomb)
		crate_bomb = choices.pick_random()
	rest_at_guild()
	return earnings


# HP and special charge are capped independently for mixed remedies.
func item_recovery(item: StringName, character: int) -> Vector2i:
	if item_count(item) == 0 or not is_active(character) or ITEM_DATABASE[item].gear_slot != GearSlot.NONE:
		return Vector2i.ZERO
	var definition := ITEM_DATABASE[item]
	return Vector2i(
		mini(definition.heal_hp, member_max_hp(character) - member_hp(character)),
		mini(definition.restore_special, SPECIAL_MAX - special_charge(character))
	)


func use_item(item: StringName, character: int) -> int:
	var gain := item_recovery(item, character)
	if gain == Vector2i.ZERO:
		return 0
	_remove_item(item)
	item_consumed.emit()
	if gain.x > 0:
		_heal_to(character, member_hp(character) + gain.x)
	if gain.y > 0:
		charge_special(character, gain.y)
	# Single-stat items return their actual gain. HP takes priority for elixirs.
	return gain.x if gain.x > 0 else gain.y


func take_damage(character: int, amount: int) -> int:
	if not is_active(character):
		return 0
	var lost := clampi(amount, 0, member_hp(character))
	if lost > 0:
		_hp[character] -= lost
		_special[character] = mini(SPECIAL_MAX, special_charge(character) + SPECIAL_PER_HP_LOST * lost)
		status_changed.emit(character)
	return lost


func is_defeated() -> bool:
	for character: int in _members:
		if is_active(character) and member_hp(character) > 0:
			return false
	return true


func rest_at_guild() -> void:
	for character: int in _members:
		var maximum := member_max_hp(character)
		if member_hp(character) == maximum and special_charge(character) == SPECIAL_MAX:
			continue
		_special[character] = SPECIAL_MAX
		_heal_to(character, maximum)


func recover_from_defeat() -> void:
	if is_defeated():
		for character: int in _hp:
			_heal_to(character, member_max_hp(character))


func snapshot() -> Dictionary:
	var members := {}
	for character: int in _members:
		if kuro_transformed and character == Character.RIKU:
			continue
		members[character] = {
			"hp": member_hp(character), "skills": _members[character].snapshot(),
			"special": special_charge(character), "active": is_active(character),
			"gear": _gear[character].duplicate(),
		}
		if poison_timers.has(character):
			members[character]["poison"] = poison_timers[character]
	return {
		"kuro_skills": _kuro_skills.snapshot(),
		"members": members, "items": _items.duplicate(), "walk_steps": _walk_steps,
		"display": display.duplicate(), "coins": coins, "day": day, "last_bandage_day": last_bandage_day,
		"last_potion_day": last_potion_day,
		"bakery_order": bakery_order, "bakery_ready_day": bakery_ready_day,
		"crate_bomb": crate_bomb, "last_crate_day": last_crate_day,
	}


func restore(saved: Dictionary) -> void:
	for character: int in _members:
		_members[character].hp_leveled_up.disconnect(_on_hp_leveled_up.bind(character))
	_members.clear()
	_gear.clear()
	kuro_transformed = false
	_kuro_skills.restore(saved.get("kuro_skills", {}))
	_resting.clear()
	display.clear()
	day = maxi(1, saved.get("day", 1))
	last_potion_day = clampi(saved.get("last_potion_day", 0), 0, day)
	last_bandage_day = clampi(saved.get("last_bandage_day", 0), 0, day)
	bakery_order = saved.get("bakery_order", &"")
	if bakery_order not in DYES:
		bakery_order = &""
	bakery_ready_day = saved.get("bakery_ready_day", 0)
	crate_bomb = saved.get("crate_bomb", crate_bomb)
	if crate_bomb not in BOMBS:
		crate_bomb = BOMBS.pick_random()
	last_crate_day = pickup_day(saved, "last_crate_day", "crate_empty")
	coins = maxi(0, saved.get("coins", 0))
	poison_timers.clear()
	_hp.clear()
	_special.clear()
	_walk_steps = clampi(saved.get("walk_steps", 0), 0, STEPS_PER_SPECIAL_POINT - 1)
	_items.clear()
	var members: Dictionary = saved.get("members", {})
	for character in ROSTER:
		if character == Character.YUI or members.has(character):
			var member: Dictionary = members.get(character, {})
			if character in COMPANIONS and not member.get("active", true):
				_resting.append(character)
			_create_member(character)
			_members[character].restore(member.get("skills", {}))
			var gear: Variant = member.get("gear")
			if gear is Dictionary:
				for slot in StoryItem.SLOT_NAMES:
					var item: Variant = gear.get(slot)
					if not (item is StringName or item is String):
						continue
					if ITEM_DATABASE.has(item) and ITEM_DATABASE[item].gear_slot == slot:
						_gear[character][slot] = item
			var max_hp := member_max_hp(character)
			_hp[character] = clampi(member.get("hp", max_hp), 0, max_hp)
			if member.has("poison"):
				poison_timers[character] = clampf(member.poison, 0.0, POISON_INTERVAL)
			_special[character] = clampi(member.get("special", 0), 0, SPECIAL_MAX)
	for item: StringName in ITEM_DATABASE:
		var quantity: int = saved.get("display", {}).get(item, 0)
		add_item(item, saved.get("items", {}).get(item, 0))
		if quantity > 0:
			if ITEM_DATABASE[item].key_item:
				# An item may have become a key item since it was listed.
				add_item(item, quantity)
			else:
				display[item] = quantity
	roster_changed.emit()
