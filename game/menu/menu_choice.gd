extends Button

enum Motif { STORY, ARCADE, SETTINGS, SLOT, DIFFICULTY }
const BOOK := preload("res://assets/ui/icons/book.png")
const INK := Color("#71566a")
const FILLS := [Color("#fae5e8"), Color("#e0eee4"), Color("#eae5f3")]
const BORDERS := [Color("#cc9aa9"), Color("#99b8a6"), Color("#b0a2c1")]
const STAMPS := [Color("#f4c3d0"), Color("#baddc8"), Color("#d5c9e7")]

var motif := Motif.STORY
var accent := 0
var slot_number := 1
var stamp: StyleBoxFlat
var style_card := false
var monster: Texture2D


static func paper(fill: Color, edge: Color, radius := 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	return box


func configure(heading: String, detail: String, icon_type: Motif, color_index: int) -> void:
	motif = icon_type
	accent = color_index
	stamp = paper(STAMPS[accent], BORDERS[accent], 10)
	$Heading.text = heading
	$Detail.text = detail
	accessibility_name = heading + ". " + detail
	var normal := paper(FILLS[accent], BORDERS[accent])
	normal.shadow_color = Color("#bba5ad66")
	normal.shadow_size = 1
	normal.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override(&"normal", normal)
	add_theme_stylebox_override(&"hover", paper(FILLS[accent].lightened(0.28), INK))
	var pressed_style := paper(STAMPS[accent], INK)
	add_theme_stylebox_override(&"pressed", pressed_style)
	add_theme_stylebox_override(&"hover_pressed", pressed_style)
	var focus := paper(Color.TRANSPARENT, INK, 12)
	focus.set_expand_margin_all(2)
	add_theme_stylebox_override(&"focus", focus)
	queue_redraw()


func set_monster(frames: SpriteFrames) -> void:
	monster = frames.get_frame_texture(&"idle_down", 0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	use_compact_layout()


func use_compact_layout() -> void:
	custom_minimum_size.y = 64
	$Heading.add_theme_font_size_override("font_size", 21)
	$Heading.offset_top = 3
	$Heading.offset_bottom = 34
	$Detail.add_theme_font_size_override("font_size", 15)
	$Detail.offset_top = 32
	$Detail.offset_bottom = 56


func use_style_layout() -> void:
	style_card = true
	custom_minimum_size = Vector2(224, 108)
	$Heading.add_theme_font_size_override("font_size", 21)
	$Heading.offset_top = 9
	$Heading.offset_bottom = 39
	$Detail.offset_top = 42
	$Detail.offset_bottom = 98
	$Detail.add_theme_constant_override("line_spacing", 6)
	for label: Label in [$Heading, $Detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.offset_left = 8
		label.offset_right = -8


func _draw() -> void:
	if not stamp:
		return
	var center := Vector2(30, 25) if style_card else Vector2(48, size.y * 0.5)
	if not style_card:
		draw_style_box(stamp, Rect2(center - Vector2(25, 25), Vector2(50, 50)))
	match motif:
		Motif.STORY:
			draw_texture_rect(BOOK, Rect2(center - Vector2(17, 17), Vector2(34, 34)), false)
		Motif.ARCADE:
			_block(center + Vector2(-7, -13), Color("#efb0be"))
			_block(center + Vector2(-14, 0), Color("#f5cf8c"))
			_block(center + Vector2(0, 0), Color("#aed3d2"))
		Motif.SETTINGS:
			for i in 3:
				var y := center.y - 9 + 9 * i
				var x: float = center.x + [-6, 5, -2][i]
				draw_rect(Rect2(center.x - 13, y - 1, 26, 3), INK)
				draw_rect(Rect2(x - 3, y - 4, 7, 9), INK)
				draw_rect(Rect2(x - 1, y - 2, 3, 4), Color("#fff2dc"))
		Motif.SLOT:
			draw_string(get_theme_default_font(), center + Vector2(-20, 7), "%02d" % slot_number,
					HORIZONTAL_ALIGNMENT_CENTER, 40, 21, INK)
		Motif.DIFFICULTY:
			draw_texture_rect(monster, Rect2(center - Vector2(16, 16), Vector2(32, 32)), false)
	var tip := Vector2(size.x - 27, center.y)
	draw_polyline(PackedVector2Array([tip - Vector2(5, 6), tip + Vector2(1, 0), tip - Vector2(5, -6)]), INK, 2.5, true)


func _block(at: Vector2, fill: Color) -> void:
	draw_rect(Rect2(at, Vector2(14, 14)), INK)
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(10, 10)), fill)
	draw_rect(Rect2(at + Vector2(3, 3), Vector2(6, 2)), Color("#fff3e5"))
