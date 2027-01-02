## The bag screen, over the town: tabs, what the player holds, and the picked item.
## Sizes are the design's, on a 1280 × 800 screen. The art is in assets/ui/bag.
class_name BagScreen
extends CanvasLayer

signal closed

const ART := "res://assets/ui/bag/"
const TABS := [["", "All"], ["food", "Food"], ["farm", "Farm"], ["fish", "Fish"], ["loot", "Loot"], ["outfit", "Outfits"], ["thing", "Things"], ["furniture", "Furniture"]]
const SIZE := Vector2(836, 622)
const COLUMNS := 5
const SLOTS := 20

var inventory: Inventory
var api: LocalApi
var tab := ""
var picked := ""  # id of the item shown on the right

var _tabs := {}  # kind -> Button
var _body := Control.new()  # everything under the tabs, rebuilt on each change
var _acorns: Label
var _health: Label
var _scrolled := 0  # how far down the grid is, kept while it is rebuilt
var _player := AudioStreamPlayer.new()


func _init(with_inventory: Inventory, with_api: LocalApi) -> void:
	inventory = with_inventory
	api = with_api


func _ready() -> void:
	add_child(_player)
	var dim := ColorRect.new()  # also keeps clicks and the wheel away from the town
	dim.color = Color(0.125, 0.086, 0.204, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var board := Control.new()
	board.set_anchors_preset(Control.PRESET_CENTER_TOP)
	board.offset_left = -SIZE.x / 2
	board.offset_right = SIZE.x / 2
	board.offset_top = 42
	board.offset_bottom = 42 + SIZE.y
	add_child(board)
	board.add_child(_picture(ART + "shelf.png", Vector2.ZERO, Vector2(836, 632)))
	board.add_child(_picture("res://assets/ui/taskbar/bag.png", Vector2(14, 12), Vector2(64, 64)))
	var title := Style.label("Your bag", 28, Style.CREAM)
	title.add_theme_color_override("font_outline_color", Style.INK)
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(76, 24)
	board.add_child(title)

	var close := Style.button([Style.label("Close", 16), Style.key("Esc")], Color.WHITE)
	close.name = "close"
	close.pressed.connect(func() -> void: closed.emit())
	_at_right(close, board, SIZE.x - 18, 18)
	var purse := PanelContainer.new()
	purse.add_theme_stylebox_override("panel", Style.box(Style.CREAM, 24, Vector3(14, 3, 3)))
	var coins := Style.acorns("")
	purse.add_child(coins)
	_acorns = coins.get_node("amount")
	_at_right(purse, board, SIZE.x - 160, 24)
	var health := PanelContainer.new()
	health.add_theme_stylebox_override("panel", Style.box(Style.CREAM, 24, Vector3(14, 8, 8)))
	_health = Style.label("", 16)
	_health.name = "health"
	health.add_child(_health)
	_at_right(health, board, SIZE.x - 270, 24)

	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", Style.box(Style.CREAM, 20, Vector3.ZERO))
	paper.position = Vector2(18, 83)
	paper.size = Vector2(800, 524)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(paper)
	var row := HBoxContainer.new()
	row.position = Vector2(36, 101)
	row.add_theme_constant_override("separation", 8)
	board.add_child(row)
	for entry: Array in TABS:
		var button := Button.new()
		button.name = "tab_" + entry[1]
		button.text = entry[1]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_override("font", Style.font())
		button.add_theme_font_size_override("font_size", 15)
		button.pressed.connect(show_tab.bind(entry[0]))
		row.add_child(button)
		_tabs[entry[0]] = button
	board.add_child(_body)
	inventory.changed.connect(_draw)
	show_tab("")


func show_tab(kind: String) -> void:
	tab = kind
	_scrolled = 0
	_draw()


func pick(id: String) -> void:
	picked = id
	_draw()


## The picked item's button: drink or eat one, wear it, hold it or put it away.
func use_picked() -> void:
	if picked == "":
		return
	var item: Dictionary = Inventory.catalogue()[picked]
	if item.has("wear"):
		var wear: Dictionary = item.wear
		if item.kind == "thing" and _wearing(picked):  # put away: back to nothing there
			wear = {}
			for part: String in item.wear:
				wear[part] = Looks.start()[part]
		inventory.set_look(inventory.look.merged(wear, true))
	elif item.has("action"):
		inventory.consume(picked)


func _wearing(id: String) -> bool:
	var wear: Dictionary = Inventory.catalogue()[id].get("wear", {})
	return not wear.is_empty() and wear.keys().all(func(part: String) -> bool: return wear[part] == inventory.look[part])


func hear_picked() -> void:
	if picked == "":
		return
	var spoken := await api.speak(Inventory.catalogue()[picked].name)
	if spoken.ok:
		_player.stream = spoken.stream
		_player.play()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()  # first: closing takes this screen off the tree
			closed.emit()
		KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			use_picked()
		KEY_R:
			get_viewport().set_input_as_handled()
			hear_picked()


func _draw() -> void:
	_acorns.text = str(inventory.acorns)
	_health.text = "HP %d / %d" % [inventory.hp, Inventory.max_hp()]
	for kind: String in _tabs:
		var on := kind == tab
		var style := Style.box(Style.INK if on else Color.WHITE, 18, Vector3(14, 4, 4))
		if on:
			style.border_color = Style.INK
		var button: Button = _tabs[kind]
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, style)
		for colour in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(colour, Style.CREAM if on else Style.INK)
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var held := inventory.ids(tab)
	if not picked in held:
		picked = held[0] if not held.is_empty() else ""
	if held.is_empty():
		_draw_empty()
		return
	# The design has four rows; with more than they hold, the grid scrolls.
	var grid := Control.new()
	var scroll := ScrollContainer.new()
	scroll.name = "scroll"
	scroll.position = Vector2(31, 147)
	scroll.size = Vector2(512, 424)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	scroll.add_child(grid)
	var cells := maxi(SLOTS, ceili(held.size() / float(COLUMNS)) * COLUMNS)
	grid.custom_minimum_size = Vector2(500, 16 + ceili(cells / float(COLUMNS)) * 102)
	for i in cells:
		var at := Vector2(8 + (i % COLUMNS) * 100, 8 + floorf(i / float(COLUMNS)) * 102)
		grid.add_child(_slot(held[i] if i < held.size() else "", at))
	scroll.set_deferred("scroll_vertical", _scrolled)
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: _scrolled = int(value))
	_draw_picked()


func _slot(id: String, at: Vector2) -> Control:
	var cell := Control.new()
	cell.position = at
	cell.size = Vector2(88, 88)
	var look := "slot_empty" if id == "" else ("slot_on" if id == picked else "slot")
	cell.add_child(_picture(ART + look + ".png", Vector2(-6, -6), Vector2(100, 100)))
	if id == "":
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return cell
	cell.name = "item_" + id
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cell.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pick.call_deferred(id))  # this slot is replaced, so not while it is handling the click
	cell.add_child(_picture(Inventory.picture(id), Vector2(12, 12), Vector2(64, 64)))
	if Inventory.catalogue()[id].kind in ["outfit", "thing"]:
		return cell  # one of each: nothing to count
	var count := PanelContainer.new()
	var style := Style.box(Style.CREAM, 11, Vector3(3, -2, -2), 2)
	style.set_border_width_all(2)
	count.add_theme_stylebox_override("panel", style)
	var number := Style.label(str(inventory.how_many(id)), 13)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.add_child(number)
	count.custom_minimum_size = Vector2(26, 22)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corner := HBoxContainer.new()  # keeps the right edge still, however long the number is
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.position = Vector2(43, 71)
	corner.size = Vector2(50, 22)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(count)
	cell.add_child(corner)
	return cell


func _draw_picked() -> void:
	var item: Dictionary = Inventory.catalogue()[picked]
	var card := PanelContainer.new()
	var style := Style.box(Color("f6ead2"), 18, Vector3(13, 11, 14), 3)
	style.set_border_width_all(3)
	style.border_color = Color("e3cfa6")
	card.add_theme_stylebox_override("panel", style)
	card.position = Vector2(548, 153)
	card.size = Vector2(252, 438)
	_body.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	card.add_child(column)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(128, 128)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.add_child(_picture(ART + "frame.png", Vector2(-6, -6), Vector2(140, 140)))
	frame.add_child(_picture(Inventory.picture(picked), Vector2(16, 16), Vector2(96, 96)))
	column.add_child(frame)
	column.add_child(_line(item.name, 23, Style.INK))
	if item.has("ipa"):  # how the word for a thing sounds; a seed or harvest is known by its plant
		column.add_child(_line(item.ipa, 14, Style.SOFT))
	var hear := Style.button([Style.label("Hear it", 16), Style.key("R")], Color.WHITE)
	hear.name = "hear"
	hear.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hear.pressed.connect(hear_picked)
	column.add_child(hear)
	column.add_child(_line(item.about, 15, Style.INK))
	var does := _does()
	if does != "":
		var effect := _line(does, 14, Style.TEAL)
		effect.name = "does"
		column.add_child(effect)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap)
	if item.has("action"):
		var worn := _wearing(picked)
		var words := Style.label(item.action if not worn else "Put away" if item.kind == "thing" else "Wearing", 16,
			Color.WHITE)
		var action := Style.button([words, Style.key("Enter")], Style.TEAL)
		action.name = "action"
		action.disabled = (worn and item.kind == "outfit") or inventory.wasted(picked)  # something is always worn
		action.modulate.a = 0.5 if action.disabled else 1.0
		action.pressed.connect(func() -> void: use_picked.call_deferred())
		column.add_child(action)


## What the picked item does, and why it cannot be had now.
func _does() -> String:
	var does := Inventory.effect_of(picked)
	if not inventory.wasted(picked):
		return does
	var item: Dictionary = Inventory.catalogue()[picked]
	return does + " You are at full health." if item.has("heal") else "You already feel a drink: fight first."


func _draw_empty() -> void:
	var column := VBoxContainer.new()
	column.name = "empty"
	column.position = Vector2(18, 210)
	column.size = Vector2(800, 320)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	var bag := TextureRect.new()
	bag.texture = load("res://assets/ui/taskbar/bag.png")
	bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag.custom_minimum_size = Vector2(160, 160)
	bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(bag)
	column.add_child(_line("Your bag is empty" if tab == "" else "Nothing here yet", 24, Style.INK))
	if tab == "":
		column.add_child(_line("Order something from Mia at the coffee shop,\nand it will wait for you here.", 16, Style.SOFT))
	_body.add_child(column)


static func _line(text: String, size: int, colour: Color) -> Label:
	var label := Style.label(text, size, colour)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Places a control so that its right edge is at `right`, whatever its width.
static func _at_right(node: Control, parent: Control, right: float, top: float) -> void:
	var holder := HBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.position = Vector2(right - 260, top)
	holder.size = Vector2(260, 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(node)
	parent.add_child(holder)


static func _picture(path: String, at: Vector2, size: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = at
	picture.size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
