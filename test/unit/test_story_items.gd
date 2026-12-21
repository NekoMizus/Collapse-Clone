extends GutTest

const GearSlot := StoryItem.GearSlot


func test_gear_moves_one_copy_and_rejects_unavailable_or_wrong_items() -> void:
	var party := StoryParty.new()
	var yui := StoryParty.Character.YUI
	var stoica := StoryParty.Character.STOICA
	party.add_item(&"crab_claw", 2)
	party.add_item(&"bear_claw")
	party.add_item(&"gelatin")
	party.add_item(&"shell")
	assert_false(party.change_gear(stoica, GearSlot.WEAPON, &"bear_claw"))
	party.invite(stoica)
	assert_true(party.change_gear(stoica, GearSlot.WEAPON, &"crab_claw"))
	assert_eq(party.item_count(&"crab_claw"), 1)
	assert_true(party.move_to_display(&"bear_claw"))
	assert_eq(party.available_gear(GearSlot.WEAPON), [&"crab_claw"])
	assert_false(party.change_gear(stoica, GearSlot.WEAPON, &"bear_claw"))
	assert_false(party.change_gear(stoica, GearSlot.WEAPON, &"gelatin"))
	assert_false(party.change_gear(stoica, GearSlot.WEAPON, &"shell"))
	assert_false(party.change_gear(stoica, GearSlot.NONE, &"gelatin"))
	assert_eq(party.equipped(stoica, GearSlot.WEAPON), &"crab_claw")
	assert_true(party.change_gear(yui, GearSlot.WEAPON, &"crab_claw"))
	assert_true(party.available_gear(GearSlot.WEAPON).is_empty())
	assert_false(party.move_to_display(&"crab_claw"))
	assert_true(party.reclaim(&"bear_claw"))
	assert_true(party.change_gear(stoica, GearSlot.WEAPON, &"bear_claw"))
	assert_eq(party.item_count(&"crab_claw"), 1)
	assert_eq(party.item_count(&"bear_claw"), 0)
	assert_false(party.change_gear(yui, GearSlot.WEAPON, &"bear_claw"))
	assert_true(party.change_gear(stoica, GearSlot.WEAPON))
	assert_false(party.change_gear(stoica, GearSlot.WEAPON))
	assert_eq(party.item_count(&"bear_claw"), 1)
	assert_eq(party.equipped(yui, GearSlot.WEAPON), &"crab_claw")


func test_gear_survives_rest_and_reload_without_copying_or_leaking_between_saves() -> void:
	var party := StoryParty.new()
	var stoica := StoryParty.Character.STOICA
	party.invite(stoica)
	party.add_item(&"bear_hide")
	party.change_gear(stoica, GearSlot.ARMOR, &"bear_hide")
	party.dismiss_companions()
	var saved := party.snapshot()
	party.invite(stoica)
	party.change_gear(stoica, GearSlot.ARMOR)
	party.restore(saved)
	assert_false(party.is_active(stoica))
	assert_eq(party.item_count(&"bear_hide"), 0)
	party.invite(stoica)
	assert_eq(party.equipped(stoica, GearSlot.ARMOR), &"bear_hide")
	assert_eq(party.gear_bonus(stoica, &"defence"), 2)
	saved.members[stoica].gear = {GearSlot.WEAPON: &"shell", GearSlot.ARMOR: &"missing", GearSlot.SHIELD: 4}
	party.restore(saved)
	assert_eq(party.gear_bonus(stoica, &"defence"), 0)
	assert_eq(party.equipped(stoica, GearSlot.WEAPON), &"")
	party.restore({"items": {&"shell": 1}})
	assert_eq(party.equipped(StoryParty.Character.YUI, GearSlot.SHIELD), &"")
	assert_eq(party.available_gear(GearSlot.SHIELD), [&"shell"])


func test_gelatin_stacks_caps_healing_and_consumes_only_on_success() -> void:
	var party := StoryParty.new()
	var yui := StoryParty.Character.YUI
	var gelatin := &"gelatin"
	assert_eq(party.item_count(gelatin), 0)
	assert_true(party.add_item(gelatin))
	assert_true(party.add_item(gelatin, 2))
	assert_eq(party.held_items().size(), 1)
	assert_eq(party.item_count(gelatin), 3)
	assert_eq(party.use_item(gelatin, yui), 0)
	assert_eq(party.use_item(gelatin, StoryParty.Character.RIKU), 0)
	assert_false(party.add_item(&"missing"))
	assert_false(party.add_item(gelatin, -1))
	assert_eq(party.item_count(gelatin), 3)
	party.take_damage(yui, 4)
	assert_eq(party.use_item(gelatin, yui), 3)
	assert_eq(party.member_hp(yui), 9)
	assert_eq(party.use_item(gelatin, yui), 1)
	assert_eq(party.member_hp(yui), 10)
	assert_eq(party.item_count(gelatin), 1)


func test_healing_and_save_data_respect_each_recruits_hp_level() -> void:
	var party := StoryParty.new()
	var yui := StoryParty.Character.YUI
	var riku := StoryParty.Character.RIKU
	party.unlock(riku)
	party.skills_for(riku).earn(&"hp", 30)
	party.take_damage(riku, 20)
	party.add_item(&"gelatin")
	assert_eq(party.use_item(&"gelatin", riku), 3)

	var saved := party.snapshot()
	saved.members[yui].hp = 99
	party.restore(saved)
	assert_eq(party.member_hp(yui), 10)
	assert_eq(party.member_hp(riku), 13)

	party.take_damage(yui, 10)
	party.take_damage(riku, 13)
	party.recover_from_defeat()
	assert_eq(party.member_hp(yui), 10)
	assert_eq(party.member_hp(riku), 30)


func test_guild_bench_accepts_every_item_except_the_manga() -> void:
	var party := StoryParty.new()
	var total := 0
	for item in StoryParty.ITEM_DATABASE:
		assert_true(party.add_item(item))
		if item == &"magical_girl_manga":
			assert_false(party.move_to_display(item))
			continue
		var price := StoryParty.ITEM_DATABASE[item].sale_price
		assert_gt(price, 0, item)
		assert_true(party.move_to_display(item), item)
		assert_eq(party.item_count(item), 0, item)
		total += price
	party.restore(party.snapshot())
	assert_eq(party.display_value(), total)
	assert_eq(party.sleep(), total)
	assert_eq(party.coins, total)
	assert_eq(party.item_count(&"magical_girl_manga"), 1)


func test_loading_returns_a_previously_listed_key_item_to_the_bag() -> void:
	var party := StoryParty.new()
	party.restore({"display": {&"magical_girl_manga": 1}})
	assert_true(party.display.is_empty())
	assert_eq(party.sleep(), 0)
	assert_eq(party.item_count(&"magical_girl_manga"), 1)


func test_stock_sells_once_even_across_saves() -> void:
	var party := StoryParty.new()
	var total := 2 * StoryParty.ITEM_DATABASE[&"gelatin"].sale_price
	party.add_item(&"gelatin", 2)
	assert_true(party.move_to_display(&"gelatin"))
	assert_true(party.move_to_display(&"gelatin"))
	assert_false(party.move_to_display(&"gelatin"))
	party.restore(party.snapshot())
	assert_eq(party.sleep(), total)
	party.restore(party.snapshot())
	assert_false(party.reclaim(&"gelatin"))
	assert_eq(party.sleep(), 0)
	assert_eq(party.coins, total)
	assert_eq(party.day, 3)


func test_crate_waits_for_its_replenish_interval_before_rolling_a_different_bomb() -> void:
	var party := StoryParty.new()
	party.replenish.guild_crate = 2
	var first := party.crate_bomb
	assert_true(party.collect_crate_bomb())
	party.sleep()
	party.restore(party.snapshot())
	assert_false(party.collect_crate_bomb())
	assert_eq(party.crate_bomb, first)
	party.sleep()
	assert_ne(party.crate_bomb, first)
	assert_true(party.collect_crate_bomb())
	party.sleep()
	assert_false(party.collect_crate_bomb())


func test_jelly_orders_require_one_gelatin_and_keep_the_selected_color() -> void:
	var customer := StoryParty.new()
	assert_false(customer.order_jelly(&"red_bomb"))
	customer.add_item(&"gelatin", 4)
	assert_false(customer.order_jelly(&"black_bomb"))
	for dye: StringName in StoryParty.DYES:
		assert_true(customer.order_jelly(dye))
		assert_false(customer.order_jelly(dye))
		assert_false(customer.collect_jelly())
		customer.sleep()
		customer.sleep()
		assert_true(customer.collect_jelly())
		assert_false(customer.collect_jelly())
		assert_eq(customer.item_count(dye), 1)
	assert_eq(customer.item_count(&"gelatin"), 0)


func test_mana_potion_caps_charge_and_preserves_unused_doses() -> void:
	var party := StoryParty.new()
	var yui := StoryParty.Character.YUI
	var potion := &"mana_potion"
	party.add_item(potion, 2)
	party.charge_special(yui, 90)
	assert_eq(party.use_item(potion, StoryParty.Character.RIKU), 0)
	assert_eq(party.use_item(potion, yui), 10)
	assert_true(party.special_ready(yui))
	assert_eq(party.use_item(potion, yui), 0)
	assert_eq(party.item_count(potion), 1)
