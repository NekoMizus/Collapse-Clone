extends ColorRect

signal bomb_requested(item: StringName, cell: Vector2i)
signal display_changed
signal gear_changed
signal close_requested
signal item_used(message: String)

const Slot := preload("res://game/story/items/bag_slot.tscn")
const BoardView := preload("res://game/board/board.gd")
const GearSlot := StoryItem.GearSlot

var board: BoardView
var aiming := false
var backdrop_alpha: float
var at_bench := false
var gear_slot := GearSlot.NONE
var gear_member: int
var party: StoryParty
var items: Array[StringName] = []
var selected: StringName
var targets: Dictionary[int, Button] = {}


func _ready() -> void:
	$Card/Gear/Equip.pressed.connect(_change_gear.bind(false))
	$Card/Gear/Unequip.pressed.connect(_change_gear.bind(true))
	$Card/Sale/List.pressed.connect(_transfer.bind(true))
	$Card/Sale/Reclaim.pressed.connect(_transfer.bind(false))
	$Card/Bomb.pressed.connect(_use_bomb)
	$Card/Bomb.set_drag_forwarding(_drag_bomb.bind(-1), Callable(), Callable())
	%ItemIcon.set_drag_forwarding(_drag_bomb.bind(-1), Callable(), Callable())
	%Close.pressed.connect(close_requested.emit)
	for character in StoryParty.ROSTER:
		var button := Button.new()
		button.icon = BoardView.NORMAL[character - 1]
		button.custom_minimum_size.y = 40
		button.theme_type_variation = &"ItemSlot"
		button.pressed.connect(_use_on.bind(character))
		%Targets.add_child(button)
		targets[character] = button


func open_for(story_party: StoryParty, selling := false) -> void:
	gear_slot = GearSlot.NONE
	$Card/Gear.hide()
	at_bench = selling
	$Card/Title.text = "Bench" if at_bench else "Bag"
	%Close.text = "Close"
	%Recovery.text = StoryParty.coin_text(story_party.coins) if story_party.coins else ""
	_open(story_party)


func open_gear(story_party: StoryParty, character: int, slot: GearSlot) -> void:
	at_bench = false
	gear_member = character
	gear_slot = slot
	$Card/Title.text = "Gear"
	%Close.text = "Back"
	%Recovery.text = "%s    •    %s" % [StoryParty.NAMES[character], StoryItem.SLOT_NAMES[slot]]
	var worn := story_party.equipped(character, slot)
	$Card/Gear.show()
	$Card/Gear/Current.text = "Empty"
	$Card/Gear/Unequip.visible = worn != &""
	if worn != &"":
		var gear := StoryParty.ITEM_DATABASE[worn]
		$Card/Gear/Current.text = "%s   •   %s" % [gear.display_name, gear.bonus_text()]
	_open(story_party)


func _open(story_party: StoryParty) -> void:
	$Card/Sale.hide()
	party = story_party
	selected = &""
	show()
	_refresh()


func _change_gear(remove: bool) -> void:
	if not visible or gear_slot == GearSlot.NONE:
		return
	if party.change_gear(gear_member, gear_slot, &"" if remove else selected):
		gear_changed.emit()
		close_requested.emit()


func _fit_slots() -> void:
	var minimum := 2 if gear_slot != GearSlot.NONE else 5
	var rows := maxi(minimum, ceili(float(items.size()) / %Slots.columns))
	var count: int = rows * %Slots.columns
	while %Slots.get_child_count() > count:
		%Slots.get_child(-1).free()
	for index in range(%Slots.get_child_count(), count):
		var slot: Button = Slot.instantiate()
		slot.set_drag_forwarding(_drag_bomb.bind(index), Callable(), Callable())
		slot.pressed.connect(_select_slot.bind(index))
		%Slots.add_child(slot)
	$Card.offset_top = (-159 if gear_slot != GearSlot.NONE else -186) - (rows - minimum) * 27
	$Card.offset_bottom = -$Card.offset_top


func _refresh(preferred_target: Button = null) -> void:
	$Card/Bomb.hide()
	items = party.available_gear(gear_slot) if gear_slot != GearSlot.NONE else party.held_items()
	$Card/Gear/Equip.visible = not items.is_empty()
	if at_bench:
		for item in party.display:
			if item not in items:
				items.append(item)
		%Recovery.text = "%s    •    Tonight +%d" % [StoryParty.coin_text(party.coins), party.display_value()]
	_fit_slots()
	for index in %Slots.get_child_count():
		var slot: Button = %Slots.get_child(index)
		slot.disabled = index >= items.size()
		slot.focus_mode = FOCUS_NONE if slot.disabled else FOCUS_ALL
		slot.mouse_default_cursor_shape = CURSOR_ARROW if slot.disabled else CURSOR_POINTING_HAND
		slot.set_pressed_no_signal(false)
		if slot.disabled:
			slot.get_node("Icon").texture = null
			slot.get_node("Count").text = ""
			slot.accessibility_name = "Empty slot"
			slot.tooltip_text = ""
		else:
			var item := StoryParty.ITEM_DATABASE[items[index]]
			var count := party.item_count(items[index])
			slot.get_node("Icon").texture = item.icon
			slot.get_node("Count").text = "×%d" % count
			slot.accessibility_name = "%s, quantity %d" % [item.display_name, count]
			slot.tooltip_text = item.display_name
	if items.is_empty():
		selected = &""
		%ItemIcon.texture = null
		%ItemName.text = ""
		%Effect.text = "Your bag is empty."
		if gear_slot != GearSlot.NONE:
			%Effect.text = "No spares in your bag. You can find gear in battle rewards."
		%UseOn.hide()
		%Targets.hide()
		if $Card/Gear/Unequip.is_visible_in_tree():
			$Card/Gear/Unequip.grab_focus()
		else:
			%Close.grab_focus()
	else:
		var index := items.find(selected)
		_select_slot(maxi(0, index))
		if index >= 0 and preferred_target and not preferred_target.disabled:
			preferred_target.grab_focus()
		else:
			%Slots.get_child(maxi(0, index)).grab_focus()


func _select_slot(index: int) -> void:
	selected = items[index]
	var item := StoryParty.ITEM_DATABASE[selected]
	for i in items.size():
		%Slots.get_child(i).set_pressed_no_signal(i == index)
	%ItemIcon.texture = item.icon
	%ItemName.text = item.display_name
	var font: Font = %ItemName.get_theme_font("font")
	if font.get_string_size(item.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 182:
		%ItemName.add_theme_font_size_override("font_size", 16)
	else:
		%ItemName.add_theme_font_size_override("font_size", 22)
	$Card/Bomb.hide()
	if at_bench:
		%UseOn.hide()
		%Targets.hide()
		$Card/Sale.show()
		var count := party.item_count(selected)
		var listed: int = party.display.get(selected, 0)
		%Effect.text = "Key item • Not for sale" if item.key_item else "%s each" % StoryParty.coin_text(item.sale_price)
		$Card/Sale/Stock.text = "Bag  %d     •     On display  %d" % [count, listed]
		$Card/Sale/List.disabled = count == 0 or item.key_item
		$Card/Sale/Reclaim.disabled = listed == 0
		return
	if item.gear_slot != GearSlot.NONE:
		%UseOn.hide()
		%Targets.hide()
		%Effect.text = "%s  •  %s\n%s" % [StoryItem.SLOT_NAMES[item.gear_slot], item.bonus_text(), item.description]
		if gear_slot != GearSlot.NONE:
			var same := selected == party.equipped(gear_member, gear_slot)
			$Card/Gear/Equip.disabled = same
			$Card/Gear/Equip.text = "Already equipped" if same else "Equip"
		else:
			%Effect.text += "\n\nTap a character’s card outside battle to equip."
		return
	var bandage := selected == &"bandage" and board != null
	var special := item.restore_special > 0
	if item.heal_hp == 0 and not special and not bandage:
		%Effect.text = item.description
		if board and selected in StoryParty.BOMBS:
			var black := selected == &"black_bomb"
			var battle := board.round_data as StoryBattleRound
			$Card/Bomb.show()
			$Card/Bomb.text = "Aim bomb" if black else "Use bomb"
			$Card/Bomb.disabled = not black and battle.bomb_targets(selected, Vector2i.ZERO).is_empty()
			if black:
				var width := battle.black_bomb_radius * 2 + 1
				%Effect.text = "Drag onto the board to blast a %d×%d area." % [width, width]
			elif $Card/Bomb.disabled:
				%Effect.text = "No matching blocks can be cleared."
		%UseOn.hide()
		%Targets.hide()
		return
	%Effect.text = item.effect_text()
	var mixed := special and item.heal_hp > 0
	var can_use := false
	for character in StoryParty.ROSTER:
		var button := targets[character]
		button.visible = party.is_active(character)
		if button.visible:
			var hp := party.member_hp(character)
			var charge := party.special_charge(character)
			var stat := "%d%%" % charge if special else "♥ %d" % hp
			var status := "special attack " + stat if special else "%d HP" % hp
			if mixed:
				stat = "♥ %d   %d%%" % [hp, charge]
				status = "%d HP, special attack %d%%" % [hp, charge]
			button.text = "%s   %s" % [StoryParty.NAMES[character], stat]
			if bandage:
				button.disabled = (board.round_data as StoryBattleRound).bleed_ticks(character) == 0
			else:
				button.disabled = party.item_recovery(selected, character) == Vector2i.ZERO
			button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
			button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
			button.accessibility_name = "Use %s on %s, %s" % [item.display_name, StoryParty.NAMES[character], status]
			can_use = can_use or not button.disabled
	%UseOn.text = "Use on" if can_use else ("No bleeding" if bandage else "Party at full HP")
	if special and not can_use:
		%UseOn.text = "HP and special bars full" if mixed else "Special bars full"
	%UseOn.show()
	%Targets.show()


func _use_on(character: int) -> void:
	if visible:
		if selected == &"bandage" and board:
			if (board.round_data as StoryBattleRound).use_bandage(character):
				item_used.emit("%s stopped bleeding." % StoryParty.NAMES[character])
			return
		var gain := party.item_recovery(selected, character)
		if party.use_item(selected, character) > 0:
			var message := "%s recovered %d HP." % [StoryParty.NAMES[character], gain.x]
			if gain.x and gain.y:
				message = "%s • +%d HP, +%d%% special" % [StoryParty.NAMES[character], gain.x, gain.y]
			elif gain.y:
				message = "%s • Special +%d%%" % [StoryParty.NAMES[character], gain.y]
			item_used.emit(message)
			if visible:
				_refresh(targets[character])
				%Recovery.text = message


func _transfer(listing: bool) -> void:
	if not at_bench or not visible:
		return
	var moved := party.move_to_display(selected) if listing else party.reclaim(selected)
	if moved:
		display_changed.emit()
		_refresh($Card/Sale/List if listing else $Card/Sale/Reclaim)


func _use_bomb() -> void:
	if selected == &"black_bomb":
		force_drag(selected, _begin_aim())
	else:
		bomb_requested.emit(selected, Vector2i(board.size / (2 * BoardView.TILE)))


func _drag_bomb(_at: Vector2, index: int) -> Variant:
	if not board or index >= items.size():
		return null
	var item := selected if index < 0 else items[index]
	if item != &"black_bomb":
		return null
	set_drag_preview(_begin_aim())
	return item


func _begin_aim() -> Control:
	aiming = true
	$Card.hide()
	backdrop_alpha = color.a
	color.a = 0.1
	board.slide_time = 0
	board.hovered.clear()
	board.queue_redraw()
	var preview := Control.new()
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	preview.add_child(icon)
	icon.texture = StoryParty.ITEM_DATABASE[&"black_bomb"].icon
	icon.size = Vector2.ONE * BoardView.TILE
	icon.position = -icon.size * 0.5
	icon.modulate.a = 0.8
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return preview


func _board_cell(at: Vector2) -> Vector2i:
	var local := board.get_global_transform().affine_inverse() * (get_global_transform() * at)
	return Vector2i((local / BoardView.TILE).floor())


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if not aiming or data != &"black_bomb":
		return false
	var battle := board.round_data as StoryBattleRound
	var targets_in_range := battle.bomb_targets(data, _board_cell(at))
	if board.hovered != targets_in_range:
		board.hovered = targets_in_range
		board.queue_redraw()
	return not board.hovered.is_empty()


func _drop_data(at: Vector2, data: Variant) -> void:
	bomb_requested.emit(data, _board_cell(at))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and aiming:
		aiming = false
		$Card.show()
		color.a = backdrop_alpha
		board.hovered.clear()
		board.refresh_hover()
		board.queue_redraw()
