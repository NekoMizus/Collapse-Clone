extends Panel

const STOICA := preload("res://assets/audio/dialogue/stoica_babble.wav")
const PATRICIA := preload("res://assets/audio/dialogue/patricia_babble.wav")
const MASTER := preload("res://assets/audio/dialogue/guildmaster_babble.wav")
const CURIOUS := preload("res://assets/audio/dialogue/yui_babble_curious.wav")
const BRIGHT := preload("res://assets/audio/dialogue/yui_babble_bright.wav")
const THOUGHTFUL := preload("res://assets/audio/dialogue/yui_babble_thoughtful.wav")
const MEOW := preload("res://assets/audio/dialogue/kuro_meow.ogg")
# Onsets in the original 16-bit mono recordings. Each slice includes its quiet tail.
const ONSETS_MS := {
	STOICA: [0, 92, 184],
	PATRICIA: [0, 96, 182, 304],
	MASTER: [0, 106, 194, 284],
	CURIOUS: [0, 87, 247, 319, 416],
	BRIGHT: [0, 68, 162, 301, 377],
	THOUGHTFUL: [0, 119, 234, 346, 409],
}

@onready var line_label: Label = $Line
@onready var voice: AudioStreamPlayer = $Voice
@onready var timer: Timer = $SyllableTimer
var voices: Dictionary[AudioStreamWAV, Array] = {}
var sounds: Array[AudioStreamWAV] = []
var syllables := PackedStringArray()
var next_syllable := 0
var has_choice := false


func _ready() -> void:
	timer.timeout.connect(_reveal_syllable)
	hidden.connect(_stop_playback)


func _slice_voice(recording: AudioStreamWAV, starts: Array) -> Array[AudioStreamWAV]:
	var clips: Array[AudioStreamWAV] = []
	var pcm := recording.data
	var offsets := PackedInt32Array()
	for ms: int in starts:
		offsets.append(2 * roundi(ms * recording.mix_rate / 1000.0))
	offsets.append(pcm.size())
	for i in starts.size():
		var clip := AudioStreamWAV.new()
		clip.mix_rate = recording.mix_rate
		clip.format = recording.format
		clip.data = pcm.slice(offsets[i], offsets[i + 1])
		clips.append(clip)
	return clips


func show_line(marked_text: String, recording: AudioStream = null, show_choices := false) -> void:
	_stop_playback()
	has_choice = show_choices
	$Choices.hide()
	$Next.show()
	# Spaces start new words. A bar marks a syllable break inside a word.
	syllables = marked_text.replace(" ", "| ").split("|", false)
	line_label.text = "".join(syllables)
	line_label.visible_characters = 0
	var wav := recording as AudioStreamWAV
	if ONSETS_MS.has(wav):
		if not voices.has(wav):
			voices[wav] = _slice_voice(wav, ONSETS_MS[wav])
		sounds = voices[wav]
	else:
		sounds = []
		# Play a whole vocalization once while the words continue to appear.
		if recording and not syllables.is_empty():
			voice.stream = recording
			voice.play()
	next_syllable = 0
	show()
	if syllables.is_empty():
		_end_line()
	else:
		$Next.text = "Show line"
		_reveal_syllable()


func _reveal_syllable() -> void:
	var syllable := syllables[next_syllable]
	line_label.visible_characters += syllable.length()
	var duration := 0.11
	if not sounds.is_empty():
		voice.stream = sounds[next_syllable % sounds.size()]
		voice.play()
		duration = voice.stream.get_length()
	next_syllable += 1
	if next_syllable == syllables.size():
		_end_line()
		return
	var gap := 0.022
	if syllable.ends_with("…"):
		gap = 0.23
	elif syllable.right(1) in [".", "?", "!"]:
		gap = 0.16
	elif syllable.ends_with(","):
		gap = 0.085
	timer.start(duration + gap)


func finish_line() -> bool:
	if next_syllable >= syllables.size():
		return false
	_stop_playback()
	next_syllable = syllables.size()
	line_label.visible_characters = -1
	_end_line()
	return true


func _end_line() -> void:
	$Next.text = "Enter"
	if has_choice:
		$Next.hide()
		$Choices.show()
		$Choices/Take.grab_focus()


func _stop_playback() -> void:
	timer.stop()
	voice.stop()
