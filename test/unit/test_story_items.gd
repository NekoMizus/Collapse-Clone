extends GutTest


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


func test_stock_sells_once_even_across_saves() -> void:
	var party := StoryParty.new()
	party.add_item(&"gelatin", 2)
	assert_true(party.move_to_display(&"gelatin"))
	assert_true(party.move_to_display(&"gelatin"))
	assert_false(party.move_to_display(&"gelatin"))
	party.restore(party.snapshot())
	assert_eq(party.sleep(), 10)
	party.restore(party.snapshot())
	assert_false(party.reclaim(&"gelatin"))
	assert_eq(party.sleep(), 0)
	assert_eq(party.coins, 10)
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
