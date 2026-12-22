extends GutTest

const ACCENTS := {
	"cat": "e88f98", "patricia": "f83808", "riku": "686868", "stoica": "5048f8", "yui": "f39bae"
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


func test_slime_cycles_have_three_grounded_poses_per_direction() -> void:
	_assert_slime_cycles("res://assets/overworld/monsters", 16,
			[&"idle_down", &"idle_up", &"idle_left", &"idle_right"])


func test_battlers_have_one_down_facing_cycle_with_three_grounded_poses() -> void:
	_assert_slime_cycles("res://assets/battlers", 56, [&"idle_down"])


func _assert_slime_cycles(folder: String, size: int, clips: Array[StringName]) -> void:
	var accents := {"green": "38b818", "blue": "5048f8", "red": "f83808"}
	var cell := Vector2i(size, size)
	for shade: String in accents:
		var path := folder.path_join("slime_" + shade)
		var sheet_path := path + "_bounce.png"
		var encoded := FileAccess.get_file_as_bytes(sheet_path)
		assert_eq(encoded[24], 2, shade + " PNG bit depth")
		assert_eq(encoded[25], 3, shade + " PNG indexed color type")
		var sheet := Image.new()
		assert_eq(sheet.load_png_from_buffer(encoded), OK)
		assert_eq(sheet.get_size(), Vector2i(3, clips.size()) * size)
		var still := Image.new()
		assert_eq(still.load_png_from_buffer(FileAccess.get_file_as_bytes(path + ".png")), OK)
		assert_eq(still.get_size(), cell)
		assert_eq(sheet.get_region(Rect2i(Vector2i.ZERO, cell)).get_data(), still.get_data())
		var frames := load(path + ".tres") as SpriteFrames
		assert_not_null(frames)
		assert_eq(frames.get_animation_names().size(), clips.size())
		for row in clips.size():
			var clip := clips[row]
			assert_true(frames.get_animation_loop(clip))
			assert_eq(frames.get_frame_count(clip), 3)
			var poses := []
			for column in 3:
				var tile := frames.get_frame_texture(clip, column) as AtlasTexture
				var region := Rect2i(Vector2i(column, row) * size, cell)
				assert_eq(tile.atlas.resource_path, sheet_path)
				assert_eq(tile.region, Rect2(region))
				var pose := sheet.get_region(region)
				var center := floori(size * 0.5)
				for x in [center - 1, center]:
					assert_eq(pose.get_pixel(x, size - 1).a, 1.0, "%s %s ground contact" % [shade, clip])
				var used := {}
				for y in size:
					for x in size:
						used[pose.get_pixel(x, y).to_html()] = true
				assert_eq(used, {"00000000": true, "000000ff": true, "f89850ff": true,
						accents[shade] + "ff": true})
				var pixels := pose.get_data()
				assert_false(poses.has(pixels), "%s %s pose %d repeats" % [shade, clip, column])
				poses.append(pixels)
