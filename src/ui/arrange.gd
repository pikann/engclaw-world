## The panel for arranging the furniture at home or in the yard: what is in storage, what can be done
## with the piece in hand, and ringing Juno to place things by voice. The world does the rest.
class_name ArrangeScreen
extends CanvasLayer

signal picked(id: String)  # a stored piece was chosen
signal turn_pressed
signal put_away_pressed
signal call_pressed
signal done

const WIDTH := 246.0

var furnishings: Furnishings
var holding := "": set = _hold  # the piece in hand, or ""
var said := ""  # something to tell the player, until they pick something up
var calling := false: set = _call  # Juno is on the phone
var _grid := GridContainer.new()
var _empty := Style.label("Nothing in storage.\nJuno sells furniture on\nthe town square.", 13, Style.SOFT)
var _note := Style.label("", 13, Style.SOFT)
var _turn: Button
var _away: Button
var _ring: Button
var _done: Button


func _init(for_furnishings: Furnishings) -> void:
	furnishings = for_furnishings


func _ready() -> void:
	layer = 2
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(14, 12, 12))))
	card.position = Vector2(20, 78)
	card.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(Style.label("Your room" if furnishings.room == "home" else "Your yard", 20))
	column.add_child(Style.label("In storage", 14, Style.SOFT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH - 32, 282)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inside)
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	inside.add_child(_grid)
	_empty.name = "empty"
	inside.add_child(_empty)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(WIDTH - 34, 52)
	column.add_child(_note)
	_turn = _button("turn", "Turn", "R", Color.WHITE, turn_pressed.emit)
	_away = _button("away", "Put away", "X", Color.WHITE, put_away_pressed.emit)
	_ring = _button("call", "Call Juno", "J", Color.WHITE, call_pressed.emit)
	_done = _button("done", "Done", "Esc", Style.TEAL, done.emit)
	for button: Button in [_turn, _away, _ring, _done]:
		column.add_child(button)
	furnishings.inventory.changed.connect(_draw)
	_draw()


static func _button(id: String, words: String, cap: String, colour: Color, action: Callable) -> Button:
	var button := Style.button([Style.label(words, 15, Color.WHITE if colour == Style.TEAL else Style.INK),
		Style.key(cap)], colour)
	button.name = id
	button.pressed.connect(action)
	return button


func _hold(id: String) -> void:
	holding = id
	if is_node_ready():
		_draw()


func _call(on: bool) -> void:
	calling = on
	if is_node_ready():
		_draw()


func say(words: String) -> void:
	said = words
	_draw()


func _draw() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var stored := furnishings.inventory.ids("furniture")
	for id: String in stored:
		var tile := FurnitureBook.piece_tile(id, Vector2(98, 66))
		var count := furnishings.inventory.how_many(id)
		if count > 1:
			(tile.get_node("name") as Label).text = "%s ×%d" % [Inventory.catalogue()[id].name, count]
		FurnitureBook.light(tile, id == holding)
		tile.pressed.connect(func() -> void: picked.emit.call_deferred(id))  # this tile is replaced
		_grid.add_child(tile)
	_empty.visible = stored.is_empty()
	if holding != "":
		said = ""
	_note.text = said if said != "" else "Click to put it down." if holding != "" \
		else "Click a piece to move it.\nDrag to look, WASD to pan."
	for button: Button in [_turn, _away]:
		button.disabled = holding == ""
		button.modulate.a = 0.5 if button.disabled else 1.0
	_ring.visible = not calling
	_done.visible = not calling  # the talk has its own way to leave


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	var viewport := get_viewport()
	match event.physical_keycode:
		KEY_R when not calling or holding != "":  # in a call, R replays what Juno said
			turn_pressed.emit()
		KEY_X, KEY_DELETE, KEY_BACKSPACE:
			put_away_pressed.emit()
		KEY_J when not calling:
			call_pressed.emit()
		KEY_ESCAPE when not calling:
			done.emit()
		_:
			return
	viewport.set_input_as_handled()
