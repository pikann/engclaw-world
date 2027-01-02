## The menu of the coffee shop or the restaurant: every drink or dish with its picture, price and fish,
## beside the talk. A click chooses one and the teal button orders it, as asking for it aloud does.
class_name MenuBook
extends CanvasLayer

signal closed

const WIDTH := 440.0

var inventory: Inventory
var shop: Shop
var picked := ""
var _title := ""
var _confirm: Callable  # (id, price, fish) -> bool: asks the player
var _buying := false
var _tiles := {}  # id -> Button
var _name := Style.label("", 17)
var _about := Style.label("", 13, Style.SOFT)
var _does := Style.label("", 14, Style.TEAL)  # what it does for health or in a fight
var _price := HBoxContainer.new()
var _order: Button


func _init(title: String, with_shop: Shop, with_inventory: Inventory, confirm: Callable) -> void:
	_title = title
	shop = with_shop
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
	var title := Style.label(_title, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Style.button([Style.label("Close", 15), Style.key("Esc")], Color.WHITE)
	close.name = "close"
	close.pressed.connect(closed.emit)
	head.add_child(close)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for id: String in shop.prices:
		var tile := FurnitureBook.piece_tile(id, Vector2(96, 72))
		tile.pressed.connect(pick.bind(id))
		grid.add_child(tile)
		_tiles[id] = tile
	column.add_child(_name)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(WIDTH - 36, 0)
	column.add_child(_about)
	_does.name = "does"
	column.add_child(_does)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_price.custom_minimum_size = Vector2(0, 74)  # the same with or without fish
	_price.add_theme_constant_override("separation", 8)
	foot.add_child(_price)
	_order = Style.button([Style.label("Order", 15, Color.WHITE), Style.key("Enter")], Style.TEAL)
	_order.name = "do"
	_order.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_order.pressed.connect(choose)
	foot.add_child(_order)
	inventory.changed.connect(_draw)
	pick(_tiles.keys()[0])


## The fish a dish takes, as pictures to stand beside its price.
static func fish_marks(fish: Dictionary, held: Inventory) -> Array[Control]:
	var marks: Array[Control] = []
	for id: String in fish:
		var need := int(fish[id])
		var mark := Style.material(load(Inventory.picture(id)), held.how_many(id), need)
		mark.name = "need_" + id
		mark.title = Inventory.catalogue()[id].name
		mark.about = "Catch it at the waterfall."
		mark.note = "You have %d. This takes %d." % [held.how_many(id), need]
		mark.warn = held.how_many(id) < need
		mark.tooltip_text = mark.title  # there is no hover card without one
		marks.append(mark)
	return marks


func pick(id: String) -> void:
	if not _tiles.has(id):
		return
	picked = id
	_draw()


## The teal button: asks, then buys the chosen drink or dish.
func choose() -> void:
	if _order.disabled or _buying:
		return
	var id := picked
	_buying = true
	var fish: Dictionary = shop.fish.get(id, {})
	var answer := await shop.sell(id, inventory,
		func(chosen: String, price: int) -> bool: return await _confirm.call(chosen, price, fish))
	if answer.sold and shop.order == id:
		shop.order = ""  # what was ordered aloud is served
	_buying = false


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose()


func _draw() -> void:
	for id: String in _tiles:
		FurnitureBook.light(_tiles[id], id == picked)
	var item: Dictionary = Inventory.catalogue()[picked]
	var held := inventory.how_many(picked)
	_name.text = str(item.name) + ("  ·  %d in your bag" % held if held > 0 else "")
	_about.text = item.about
	_does.text = Inventory.effect_of(picked)
	_does.visible = _does.text != ""
	var price: int = shop.prices[picked]
	for child in _price.get_children():
		_price.remove_child(child)
		child.queue_free()
	var coins := Style.acorns(str(price), 20)
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if price > inventory.acorns:
		(coins.get_node("amount") as Label).add_theme_color_override("font_color", Style.RED)
	_price.add_child(coins)
	for mark in fish_marks(shop.fish.get(picked, {}), inventory):
		_price.add_child(mark)
	_order.disabled = price > inventory.acorns or not shop.missing(picked, inventory).is_empty()
	_order.modulate.a = 0.5 if _order.disabled else 1.0
