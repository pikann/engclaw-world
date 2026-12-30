## Juno's catalogue: every piece with its picture, price and materials, beside the talk. A click
## chooses one and the teal button buys it, as asking for it aloud does.
class_name FurnitureBook
extends CanvasLayer

signal closed

const WIDTH := 440.0

var inventory: Inventory
var picked := ""
var tab := ""
var _confirm: Callable  # (id) -> bool: asks the player
var _buying := false
var _tiles := {}  # id -> Button
var _tabs := {}   # id -> Button
var _grid := GridContainer.new()
var _name := Style.label("", 17)
var _needs := Style.label("", 14, Style.SOFT)
var _price := HBoxContainer.new()
var _buy: Button


func _init(with_inventory: Inventory, confirm: Callable) -> void:
	inventory = with_inventory
	_confirm = confirm


func _ready() -> void:
	layer = 2
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(18, 12, 12))))
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_right = -20
	card.offset_top = 16
	card.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.label("Juno's catalogue", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Style.button([Style.label("Close", 15), Style.key("Esc")], Color.WHITE)
	close.name = "close"
	close.pressed.connect(closed.emit)
	head.add_child(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry: Array in Furniture.data().tabs:
		var button := LookBook._toggle("tab_" + entry[0], entry[1], 12)
		button.clip_text = false
		button.pressed.connect(show_tab.bind(entry[0]))
		row.add_child(button)
		_tabs[entry[0]] = button
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.custom_minimum_size = Vector2(0, 3 * 74 + 2 * 8)  # three rows, whatever the tab
	column.add_child(_grid)
	column.add_child(_name)
	_needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_needs.custom_minimum_size = Vector2(WIDTH - 40, 38)
	column.add_child(_needs)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_price)
	_buy = Style.button([Style.label("Buy", 15, Color.WHITE), Style.key("Enter")], Style.TEAL)
	_buy.name = "do"
	_buy.pressed.connect(choose)
	foot.add_child(_buy)
	inventory.changed.connect(_draw)
	show_tab(Furniture.data().tabs[0][0])


## A button with a piece's picture and name.
static func piece_tile(id: String, picture: Vector2) -> Button:
	var tile := Button.new()
	tile.name = "choice_" + id
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size = picture + Vector2(0, 22)
	tile.tooltip_text = Inventory.catalogue()[id].name
	var art := TextureRect.new()
	art.texture = load("res://assets/ui/bag/%s.png" % id)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(4, 4)
	art.size = picture - Vector2(8, 4)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(art)
	var name := Style.label(Inventory.catalogue()[id].name, 11)
	name.name = "name"
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true
	name.position = Vector2(2, picture.y + 1)
	name.size = Vector2(picture.x - 4, 18)
	tile.add_child(name)
	light(tile, false)
	return tile


static func light(tile: Button, on: bool) -> void:
	var style := Style.box(Style.TEAL if on else Color.WHITE, 14, Vector3.ZERO)
	for state in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(state, style)
	(tile.get_node("name") as Label).add_theme_color_override("font_color", Color.WHITE if on else Style.INK)


func show_tab(next: String) -> void:
	tab = next
	_tiles.clear()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var sold: Dictionary = Furniture.data().sold
	for id: String in sold:
		if sold[id].tab == tab:
			var tile := piece_tile(id, Vector2(96, 52))
			tile.pressed.connect(pick.bind(id))
			_grid.add_child(tile)
			_tiles[id] = tile
	pick(_tiles.keys()[0])


## Chooses a piece, turning to its tab.
func pick(id: String) -> void:
	if not _tiles.has(id):
		show_tab(Furniture.data().sold[id].tab)
	picked = id
	_draw()


## The teal button: asks, then buys the chosen piece.
func choose() -> void:
	if _buy.disabled or _buying:
		return
	var id := picked
	_buying = true
	var yes: bool = await _confirm.call(id)
	_buying = false
	if yes:
		inventory.buy_furniture(id)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose()


func _draw() -> void:
	for id: String in _tabs:
		LookBook._light(_tabs[id], id == tab, 6.0)
	for id: String in _tiles:
		light(_tiles[id], id == picked)
	var stored := inventory.how_many(picked)
	_name.text = str(Inventory.catalogue()[picked].name) + ("  ·  %d in storage" % stored if stored > 0 else "")
	var needed := Furniture.materials_of(picked)
	var have := {}
	for material: String in needed:
		have[material] = inventory.how_many(material)
	var price := Furniture.price_of(picked)
	var short := Furniture.missing(picked, inventory)
	_needs.text = "Needs %s. You have %s." % [Furniture.words(needed), Furniture.words(have)] if not needed.is_empty() \
		else "Needs no materials."
	if price > inventory.acorns:
		_needs.text += " You need %d more acorns." % (price - inventory.acorns)
	elif not short.is_empty():
		_needs.text += " You need %s more." % Furniture.words(short)
	for child in _price.get_children():
		_price.remove_child(child)
		child.queue_free()
	_price.add_child(Style.acorns(str(price), 20))
	_buy.disabled = price > inventory.acorns or not short.is_empty()
	_buy.modulate.a = 0.5 if _buy.disabled else 1.0
