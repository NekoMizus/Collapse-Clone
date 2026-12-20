extends Node

signal save_failed(message: String)

const SLOT_COUNT := 3
const AUDIO_BUSES := {&"Master": &"Master", &"Music": &"MusicVolume", &"SFX": &"SFX"}

var save_path := "user://parade.save"
var data: Dictionary = {}
var dirty := false
var _volume_timer := Timer.new()


func _ready() -> void:
	if FileAccess.file_exists(save_path):
		var file := FileAccess.open(save_path, FileAccess.READ)
		var saved: Variant = file.get_var(false) if file else null
		if saved is Dictionary:
			data = saved
		else:
			push_warning("Could not read the Pocket Parade save file.")
	for bus: StringName in AUDIO_BUSES:
		_apply_volume(bus)
	_volume_timer.one_shot = true
	_volume_timer.wait_time = 0.4
	add_child(_volume_timer)
	_volume_timer.timeout.connect(flush)


func story_slot(slot: int) -> Dictionary:
	return data.get("story_%d" % slot, {})


func save_story(slot: int, checkpoint: Dictionary) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		return false
	if story_slot(slot) != checkpoint:
		data["story_%d" % slot] = checkpoint
		dirty = true
	return flush()


func delete_story(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		return false
	var remaining := data.duplicate()
	if not remaining.erase("story_%d" % slot):
		return true
	if not _write_profile(remaining):
		save_failed.emit("Couldn't delete the story in slot %d. Please try again." % slot)
		return false
	data = remaining
	dirty = false
	return true


func delete_all_save_data() -> bool:
	# Remove any interrupted write before removing the live profile.
	for path: String in [save_path + ".tmp", save_path]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			save_failed.emit("Couldn't delete all save data. Please try again.")
			return false
	_volume_timer.stop()
	data.clear()
	dirty = false
	for bus: StringName in AUDIO_BUSES:
		_apply_volume(bus)
	return true


func levels_cleared(style_id: StringName) -> int:
	return maxi(0, data.get("arcade", {}).get(style_id, 0))


func record_clear(style_id: StringName, level: int) -> void:
	if level != levels_cleared(style_id) + 1:
		return
	if not data.has("arcade"):
		data.arcade = {}
	data.arcade[style_id] = level
	dirty = true
	flush()


func volume(bus: StringName) -> int:
	return clampi(data.get("volume", {}).get(bus, 100), 0, 100)


func set_volume(bus: StringName, percent: int) -> void:
	if not AUDIO_BUSES.has(bus) or volume(bus) == percent:
		return
	if not data.has("volume"):
		data.volume = {}
	data.volume[bus] = clampi(percent, 0, 100)
	_apply_volume(bus)
	dirty = true
	_volume_timer.start()


func _apply_volume(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(AUDIO_BUSES[bus])
	var percent := volume(bus)
	AudioServer.set_bus_mute(index, percent == 0)
	AudioServer.set_bus_volume_linear(index, percent / 100.0)


func flush() -> bool:
	if not dirty:
		return true
	if _write_profile(data):
		dirty = false
		return true
	save_failed.emit("Couldn't save to this device. Your progress is still available while the game is open.")
	return false


func _write_profile(contents: Dictionary) -> bool:
	# Replace the previous checkpoint only after the complete new file reaches disk.
	var temp_path := save_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file and file.store_var(contents, false):
		file.flush()
		var written := file.get_error() == OK
		file.close()
		return written and DirAccess.rename_absolute(temp_path, save_path) == OK
	return false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		flush()


func _exit_tree() -> void:
	flush()
