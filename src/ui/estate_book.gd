## Penny's listings: the houses to buy with their pictures, outside and in, and a wider island, each with
## its price in acorns and magic crystals, beside the talk. A click chooses one and the teal button buys it, as
## asking for it aloud does.
class_name EstateBook
extends CanvasLayer

signal closed

const WIDTH := 440.0
const ART := "res://assets/ui/estate/"
const INSIDE := Color("2f253a")  # what is round a room in its picture
const TABS := [["houses", "Houses"], ["island", "Wider island"]]

var inventory: Inventory
var picked := ""  # a house's id, or Estate.LAND
var tab := "houses"
var _confirm: Callable  # (id) -> bool: asks the player
var _buying := false
var _tiles := {}  # house id -> Button
var _tabs := {}   # id -> Button
var _grid := GridContainer.new()
var _views := HBoxContainer.new()
var _name := Style.label("", 17)
var _about := Style.label("", 12, Style.SOFT)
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
	card.offset_top = 10  # it is tall, and what she says must stay readable under it
	card.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.label("Penny's listings", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Style.button([Style.label("Close", 15), Style.key("Esc")], Color.WHITE)
	close.name = "close"
	close.pressed.connect(closed.emit)
	head.add_child(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry: Array in TABS:
		var button := LookBook._toggle("tab_" + entry[0], entry[1], 13)
		button.clip_text = false
		button.pressed.connect(show_tab.bind(entry[0]))
		row.add_child(button)
		_tabs[entry[0]] = button
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	column.add_child(_grid)
	for id: String in Estate.data().houses:
		var tile := _tile(id)
		tile.pressed.connect(pick.bind(id))
		_grid.add_child(tile)
		_tiles[id] = tile
	_views.add_theme_constant_override("separation", 8)
	column.add_child(_views)
	column.add_child(_name)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(WIDTH - 36, 32)
	column.add_child(_about)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_price.custom_minimum_size = Vector2(0, 74)
	_price.add_theme_constant_override("separation", 8)
	foot.add_child(_price)
	_buy = Style.button([Style.label("Buy", 15, Color.WHITE), Style.key("Enter")], Style.TEAL)
	_buy.name = "do"
	_buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy.pressed.connect(choose)
	foot.add_child(_buy)
	inventory.changed.connect(_draw)
	pick(_tiles.keys()[0])


## A listing's picture cut square round the house, or the island, for the confirm card's circle.
static func square(name: String) -> Texture2D:
	return _cut(name, Rect2(106, 6, 394, 394) if name.begins_with("island_") else Rect2(78, 0, 262, 262))


## A picture in a frame with round corners. With a colour behind it, all of the picture is shown and the
## colour fills what it leaves; without, the picture fills the frame.
static func _view(picture: Texture2D, size: Vector2, radius: int, behind := Color.TRANSPARENT) -> Panel:
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", Style.box(behind if behind.a > 0 else Color.WHITE, radius, Vector3.ZERO))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = size
	frame.size = size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := _art(picture, size)
	if behind.a > 0:
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(art)
	return frame


static func _art(picture: Texture2D, size: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = picture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size = size
	art.size = size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


## A house's picture with its name when hovered over; the name of the one chosen stands below.
static func _tile(id: String) -> Button:
	var tile := Button.new()
	tile.name = "choice_" + id
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size = Vector2(129, 68)
	tile.tooltip_text = Estate.name_of(id)
	var art := _view(_wide(id), Vector2(119, 58), 10)
	art.position = Vector2(5, 5)
	tile.add_child(art)
	return tile


## Twice as wide as high, round the whole of a house and not its path.
static func _wide(id: String) -> Texture2D:
	return _cut(id, Rect2(12, 4, 380, 192))


static func _cut(name: String, region: Rect2) -> Texture2D:
	var part := AtlasTexture.new()
	part.atlas = load(ART + name + ".png")
	part.region = region
	return part


static func _light(tile: Button, on: bool) -> void:
	var style := Style.box(Style.TEAL if on else Color.WHITE, 14, Vector3.ZERO)
	for state in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(state, style)


func show_tab(next: String) -> void:
	pick(Estate.LAND if next == "island" else _tiles.keys()[0])


## Chooses a house, or the wider island, turning to its tab.
func pick(id: String) -> void:
	if id != Estate.LAND and not _tiles.has(id):
		return
	picked = id
	tab = "island" if id == Estate.LAND else "houses"
	_draw()


## The entry of the chosen one, which says its price, or {} when it is not to be had.
func _entry() -> Dictionary:
	if picked == Estate.LAND:
		return Estate.wider(inventory.island)
	return {} if picked == inventory.house else Estate.data().houses[picked]


## The teal button: asks, then buys the chosen house or island.
func choose() -> void:
	if _buy.disabled or _buying:
		return
	var id := picked
	_buying = true
	var yes: bool = await _confirm.call(id)
	_buying = false
	if yes:
		if id == Estate.LAND:
			inventory.expand_island()
		else:
			inventory.buy_house(id)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose()


func _draw() -> void:
	for id: String in _tabs:
		LookBook._light(_tabs[id], id == tab, 10.0)
	for id: String in _tiles:
		_light(_tiles[id], id == picked)
	_grid.visible = tab == "houses"
	for child in _views.get_children():
		_views.remove_child(child)
		child.queue_free()
	var cost := _entry()
	if picked == Estate.LAND:
		var next := Estate.wider(inventory.island)
		var level := mini(inventory.island + 1, Estate.data().islands.size())
		_views.add_child(_view(load(ART + "island_%d.png" % level), Vector2(404, 226), 12))
		_name.text = str(next.name).capitalize() if not next.is_empty() else "Your island is as wide as it gets"
		_about.text = next.get("about", "There is no more land to add.")
	else:
		var entry: Dictionary = Estate.data().houses[picked]
		_views.add_child(_view(_wide(picked), Vector2(198, 99), 12))
		_views.add_child(_view(load(ART + picked + "_inside.png"), Vector2(198, 99), 12, INSIDE))
		_name.text = Estate.name_of(picked) + "  ·  " + str(entry.size) \
			+ ("  ·  you live here" if picked == inventory.house else "")
		_about.text = entry.about
	for child in _price.get_children():
		_price.remove_child(child)
		child.queue_free()
	if not cost.is_empty():
		var coins := Style.acorns(str(Estate.acorns_of(cost)), 20)
		coins.name = "acorns"
		coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if Estate.acorns_of(cost) > inventory.acorns:
			(coins.get_node("amount") as Label).add_theme_color_override("font_color", Style.RED)
		_price.add_child(coins)
		for mark in Estate.marks(Estate.price_of(cost), inventory):
			_price.add_child(mark)
	_buy.visible = not cost.is_empty()
	_buy.disabled = cost.is_empty() or not Estate.affords(cost, inventory)
	_buy.modulate.a = 0.5 if _buy.disabled else 1.0
