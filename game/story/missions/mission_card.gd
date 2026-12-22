extends Panel

const Missions := preload("res://game/story/missions/missions.gd")
const RULE := Color("#e1c8c5")
const STATUS := ["", "In progress", "Ready to report", "Completed"]

@onready var accept: Button = $Accept
@onready var paper: StyleBoxFlat = get_theme_stylebox("panel")
@onready var normal_border := paper.border_color
var posted_id := -1


func _ready() -> void:
	accept.focus_entered.connect(_highlight)
	accept.focus_exited.connect(_highlight)
	accept.mouse_entered.connect(accept.grab_focus)


func _highlight() -> void:
	paper.border_color = Color("#a65a78") if accept.has_focus() or $Status.visible else normal_border


func _draw() -> void:
	for y in [172, 225]:
		draw_line(Vector2(18, y), Vector2(234, y), RULE)
	draw_line(Vector2(126, 180), Vector2(126, 217), RULE)
	draw_dashed_line(Vector2(18, 357), Vector2(234, 357), RULE, 1, 4)


func display(id: int, state: int, current: int) -> void:
	if posted_id != id:
		posted_id = id
		_fill_notice(Missions.JOBS[id])
	accept.visible = state == Missions.Assignment.AVAILABLE
	$Status.visible = not accept.visible and id == current
	$Status.text = STATUS[state]
	modulate = Color.WHITE if accept.visible or id == current else Color(1, 1, 1, 0.62)
	_highlight()


func _fill_notice(mission: Dictionary) -> void:
	$Sky.color = mission.sky
	$Sky/Landscape.texture = mission.landscape
	$Sky/Icon.texture = mission.icon.get_frame_texture(&"idle_down", 0)
	$Location.text = mission.location
	$Goal.text = "Defeat the %s" % mission.boss
	$Style.text = mission.style
	$Difficulty.text = mission.difficulty
	for row in $Roster.get_children():
		row.free()
	for enemy in mission.enemies:
		_add_enemy(enemy)
	$Reward.text = "%d gold" % mission.gold if mission.has("gold") else "%d Gelatin" % Missions.GELATIN
	accept.accessibility_name = "Accept mission in %s" % mission.location
	accept.accessibility_description = "%s. %s. %s. Reward of %s." % [$Goal.text, mission.style, mission.difficulty, $Reward.text]


func _add_enemy(enemy: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = enemy.icon.get_frame_texture(enemy.get("pose", &"idle_down"), 0)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var title := Label.new()
	title.text = enemy.name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	if enemy.has("style") or enemy.has("optional"):
		var note := Label.new()
		note.theme_type_variation = &"Caption"
		note.text = enemy.get("style", "Optional")
		row.add_child(note)
	var count := Label.new()
	count.text = "×%d" % enemy.count
	row.add_child(count)
	$Roster.add_child(row)
