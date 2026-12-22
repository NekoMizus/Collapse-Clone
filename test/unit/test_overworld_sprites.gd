extends GutTest

const ACCENTS := {
	"cat": "e88f98", "patricia": "f83808", "riku": "686868", "stoica": "5048f8", "yui": "f39bae"
}
const MONSTERS := {
	"slime_green": "38b818", "slime_blue": "5048f8", "slime_red": "f83808",
	"rabbit": "f8f8f8", "wolf": "fffefd", "alpha": "fffefd",
	"fox_red": "e34425", "fox_snow": "fff9f5", "seagull": "fffdf1",
	"sand_crab": "ed454d", "hermit_crab": "ad8ce4", "giant_crab": "d63058",
	"sandcastle_mimic": "ffe29a",
}


func test_native_sheets_and_godot_animations_match() -> void:
	for actor: String in ACCENTS:
		var path := "res://assets/overworld/party/" + actor
		var encoded := FileAccess.get_file_as_bytes(path + ".png")
		assert_eq(encoded[24], 2, actor + " PNG bit depth")
		assert_eq(encoded[25], 3, actor + " PNG indexed color type")
		var image := Image.new()
		assert_eq(image.load_png_from_buffer(encoded), OK)
		assert_eq(image.get_size(), Vector2i(48, 64))
		var frames := load(path + ".tres") as SpriteFrames
		assert_not_null(frames)
		for row in 4:
			var direction: String = ["down", "up", "left", "right"][row]
			var idle := "idle_" + direction
			var walk := "walk_" + direction
			assert_eq(frames.get_frame_count(idle), 1)
			assert_eq(frames.get_frame_count(walk), 4)
			assert_true(frames.get_animation_loop(walk))
			assert_eq(frames.get_animation_speed(walk), 6.25)
			assert_eq(frames.get_frame_texture(idle, 0), frames.get_frame_texture(walk, 0))
			for step in 4:
				var tile := frames.get_frame_texture(walk, step) as AtlasTexture
				var column: int = [0, 1, 0, 2][step]
				assert_eq(tile.atlas.resource_path, path + ".png")
				assert_eq(tile.region, Rect2(column * 16, row * 16, 16, 16))
			var palette := {"00000000": true, "000001ff": true, ACCENTS[actor] + "ff": true}
			# Kuro's eyes and bell are hidden when he faces away.
			if actor != "cat" or direction != "up":
				palette["f89850ff"] = true
			for column in 3:
				var pose := image.get_region(Rect2i(column * 16, row * 16, 16, 16))
				var label := "%s %s pose %d" % [actor, direction, column]
				assert_eq(pose.get_used_rect().end.y, 16, label + " ground contact")
				var used := {}
				for y in 16:
					for x in 16:
						used[pose.get_pixel(x, y).to_html()] = true
				assert_eq(used, palette, label)


func test_monster_idles_and_walks_share_two_grounded_poses_per_direction() -> void:
	for actor: String in MONSTERS:
		_assert_monster_sheet(actor, "res://assets/overworld/monsters/", 16, ["down", "up", "left", "right"])


func test_battlers_use_two_full_size_poses() -> void:
	for actor: String in MONSTERS:
		_assert_monster_sheet(actor, "res://assets/battlers/", 56, ["down"])


func _assert_monster_sheet(actor: String, folder: String, size: int, directions: Array[String]) -> void:
	var path := folder + actor
	var encoded := FileAccess.get_file_as_bytes(path + ".png")
	assert_eq(encoded[24], 2, actor + " PNG bit depth")
	assert_eq(encoded[25], 3, actor + " PNG indexed color type")
	var sheet := Image.new()
	assert_eq(sheet.load_png_from_buffer(encoded), OK)
	assert_eq(sheet.get_size(), Vector2i(2, directions.size()) * size)
	var ink := "000000ff" if actor.begins_with("slime_") else "000001ff"
	var palette := {"00000000": true, ink: true, "f89850ff": true, MONSTERS[actor] + "ff": true}
	var frames := load(path + ".tres") as SpriteFrames
	assert_eq(frames.get_animation_names().size(), 8 if size == 16 else 1)
	for row in directions.size():
		var idle := "idle_" + directions[row]
		var walk := "walk_" + directions[row]
		_assert_cycle(frames, idle, [320, 240] if size == 16 else [640, 320])
		if size == 16:
			_assert_cycle(frames, walk, [160, 160])
		var poses := []
		for column in 2:
			var label := "%s %s pose %d" % [actor, idle, column]
			var tile := frames.get_frame_texture(idle, column) as AtlasTexture
			var region := Rect2i(column * size, row * size, size, size)
			assert_eq(tile.atlas.resource_path, path + ".png", label)
			assert_eq(tile.region, Rect2(region), label)
			var pose := sheet.get_region(region)
			if size == 16:
				assert_same(frames.get_frame_texture(walk, column), tile, label)
				assert_eq(pose.get_used_rect().end.y, size, label + " ground contact")
			var used := {}
			for y in size:
				for x in size:
					used[pose.get_pixel(x, y).to_html()] = true
			assert_eq(used, palette, label)
			assert_false(poses.has(pose.get_data()), label + " repeats")
			poses.append(pose.get_data())


func _assert_cycle(frames: SpriteFrames, clip: String, durations_ms: Array) -> void:
	assert_true(frames.get_animation_loop(clip), clip)
	assert_eq(frames.get_frame_count(clip), 2, clip)
	for i in 2:
		var seconds := frames.get_frame_duration(clip, i) / frames.get_animation_speed(clip)
		assert_eq(roundi(seconds * 1000), durations_ms[i], clip)
