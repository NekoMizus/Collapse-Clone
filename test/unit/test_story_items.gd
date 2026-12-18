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
