## Theo's style book, Lulu's clothes rail and Brokk's weapons: every choice with its picture, beside the talk. A
## click puts a choice on the player, as asking for it aloud does, so both shops work without an AI.
class_name LookBook
extends CanvasLayer

signal closed

const WIDTH := 440.0
const TABS := [["skin", "Skin"], ["hair", "Hair"], ["beard", "Beard"], ["eye_shape", "Eyes"], ["brows", "Brows"], ["mouth", "Mouth"]]
const RAIL_TABS := [["outfit", "Clothes"], ["hand", "To hold"], ["accessory", "Face"]]
## Where the tile's camera stands: height and distance, for a choice of each part.
const EYES := {"skin": Vector2(0.69, 1.0), "hair": Vector2(0.77, 1.3), "beard": Vector2(0.65, 0.92), "eye_shape": Vector2(0.7, 0.68),
	"brows": Vector2(0.72, 0.68), "mouth": Vector2(0.66, 0.68), "accessory": Vector2(0.69, 0.82),
	"outfit": Vector2(0.55, 2.3)}

var wardrobe: Wardrobe
var clothes := false  # Lulu's rail rather than Theo's book
var weapons := false  # or Brokk's, which has things to hold and nothing else
var tab := "hair"
var part := ""  # the part of the outfit or thing whose colour the swatches change
var _confirm: Callable  # asks the player before clothes are bought
var _buying := false
var _tabs := {}
var _tiles := {}  # choice id -> Button
var _grid := GridContainer.new()
var _parts := HBoxContainer.new()
var _swatches := GridContainer.new()
var _note := Style.label("", 14, Style.SOFT)
var _does := Style.label("", 14, Style.TEAL)  # what a weapon does in a fight
var _price := HBoxContainer.new()
var _keep: Button
var _keep_text := Style.label("", 15)
var _do: Button
var _do_text := Style.label("", 15, Color.WHITE)


func _init(for_wardrobe: Wardrobe, sells_clothes := false, confirm := Callable()) -> void:
	wardrobe = for_wardrobe
	clothes = sells_clothes
	_confirm = confirm
	weapons = for_wardrobe.stall == "forge"
	if clothes:
		tab = "hand" if weapons else "outfit"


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
	var title := Style.label("Brokk's weapons" if weapons else "Lulu's clothes rail" if clothes else "Theo's style book", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Style.button([Style.label("Close", 15), Style.key("Esc")], Color.WHITE)
	close.name = "close"
	close.pressed.connect(closed.emit)
	head.add_child(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.visible = not weapons  # one kind of thing needs no tabs
	for entry: Array in RAIL_TABS if clothes else TABS:
		var button := _toggle("tab_" + entry[0], entry[1], 16 if clothes else 13)  # Theo's book has six
		button.pressed.connect(show_tab.bind(entry[0]))
		row.add_child(button)
		_tabs[entry[0]] = button
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	column.add_child(_grid)
	_parts.add_theme_constant_override("separation", 8)
	column.add_child(_parts)
	_swatches.add_theme_constant_override("h_separation", 12)
	_swatches.add_theme_constant_override("v_separation", 8)
	_swatches.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_swatches)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_note)
	_does.name = "does"
	_does.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_does)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	column.add_child(foot)
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_price)
	_keep = Style.button([_keep_text], Color.WHITE)
	_keep.name = "keep"
	_keep.pressed.connect(wardrobe.revert)
	foot.add_child(_keep)
	_do = Style.button([_do_text, Style.key("Enter")], Style.TEAL)
	_do.name = "do"
	_do.pressed.connect(choose)
	foot.add_child(_do)
	wardrobe.changed.connect(_draw)
	wardrobe.inventory.changed.connect(_draw)
	show_tab(tab)


func show_tab(next: String) -> void:
	tab = next
	_tiles.clear()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var choices: Array = wardrobe.hands() if tab == "hand" else Looks.offered(Looks.LISTS[tab])
	_grid.columns = 4 if tab in ["skin", "hair", "outfit"] else 5 if tab == "hand" else 3
	var picture := Vector2(122, 66 if tab == "accessory" else 76)  # three rows of things for the face
	if tab == "hand":
		picture = Vector2(68, 68)
	elif _grid.columns == 4:
		picture = Vector2(88, 72 if clothes else 76)
	for choice: Dictionary in choices:
		var tile := _tile(choice, picture)
		_grid.add_child(tile)
		_tiles[choice.id] = tile
	_draw()


## Puts one choice of the open tab on the player.
func pick(id: String) -> void:
	if tab == "outfit":
		wardrobe.dye("outfit", id)  # in the colours it was last given
	else:
		wardrobe.show({tab: id})


## Which part of the outfit or thing the swatches colour.
func pick_part(id: String) -> void:
	part = id
	_draw()


## The teal button: keeps what is on show, and pays for it.
func choose() -> void:
	if _do.disabled or _buying:
		return
	if not clothes:
		wardrobe.keep_haircut()
		return
	var buying := tab  # the tab may be left while the card waits
	var id: String = wardrobe.showing[buying]
	if not wardrobe.inventory.owns(buying, id):
		_buying = true
		var yes: bool = await _confirm.call(buying, wardrobe.price_of(buying, id))
		_buying = false
		if not yes:
			return
	if buying == "outfit":
		wardrobe.keep_outfit()
	else:
		wardrobe.keep_thing(buying)


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose()


## The look a tile shows: what is on the player now, with this one choice.
func _with(id: String) -> Dictionary:
	var look := wardrobe.showing.duplicate(true)
	look.hand = "none"  # tiles are too close to show a thing in the hand
	look[tab] = id
	return look


func _tile(choice: Dictionary, picture: Vector2) -> Button:
	var tile := Button.new()
	tile.name = "choice_" + str(choice.id)
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size = picture + Vector2(8, 26)
	tile.pressed.connect(pick.bind(choice.id))
	if tab == "hand":
		tile.add_child(_thing(str(choice.id), picture))
	else:
		var view := Portrait.new(Character.of(_with(choice.id)), picture,
			Vector3(0, EYES[tab].x, EYES[tab].y), Color.TRANSPARENT)
		view.position = Vector2(4, 3)
		view.size = picture
		view.character.set_process(false)  # a picture: it stands still
		view.character.ready.connect(view.character.hold_still)
		view.name = "view"
		tile.add_child(view)
	var name := Style.label(choice.name, 11 if tab == "hand" else 12)
	name.name = "name"
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true  # before the size, or a long name makes the label wider than its tile
	name.position = Vector2(0, picture.y + 4)
	name.size = Vector2(picture.x + 8, 18)
	tile.add_child(name)
	return tile


## A thing's picture is the bag's; empty hands have none.
func _thing(id: String, size: Vector2) -> Control:
	var picture: Control
	if id == "none":
		var dash := Style.label("—", 30, Style.SOFT)
		dash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		picture = dash
	else:
		var art := TextureRect.new()
		art.texture = load(Inventory.picture(id))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture = art
	picture.position = Vector2(4, 4)
	picture.size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## A button that is one of a row, teal when it is the one chosen.
static func _toggle(id: String, words: String, size: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_font_override("font", Style.font())
	button.add_theme_font_size_override("font_size", size)
	return button


static func _light(button: Button, on: bool, sides := 10.0) -> void:
	var style := Style.box(Style.TEAL if on else Color.WHITE, 16, Vector3(sides, 3, 3), 4)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	for colour in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(colour, Color.WHITE if on else Style.INK)


func _draw() -> void:
	for id: String in _tabs:
		_light(_tabs[id], id == tab, 10.0 if clothes else 4.0)  # Theo's six are narrow
	var showing := wardrobe.showing
	for id: String in _tiles:
		var tile: Button = _tiles[id]
		var on: bool = showing[tab] == id
		var style := Style.box(Style.TEAL if on else Color.WHITE, 14, Vector3.ZERO)
		for state in ["normal", "hover", "pressed"]:
			tile.add_theme_stylebox_override(state, style)
		(tile.get_node("name") as Label).add_theme_color_override("font_color", Color.WHITE if on else Style.INK)
		if tab == "hand":
			continue
		var view: Portrait = tile.get_node("view")
		var look := _with(id)
		if view.character.look != look:
			view.character.wear(look)
	_draw_swatches()
	_draw_foot()


func _draw_swatches() -> void:
	for row: Container in [_parts, _swatches]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	var kind := tab  # "outfit" or "hand" when parts are being coloured
	var id := str(wardrobe.showing.get(kind, ""))
	var parts: Array = Looks.dyeable(id).get("parts", []) if clothes else []
	_parts.visible = not parts.is_empty()
	var own := "eyes" if kind == "eye_shape" else "colour"  # what the swatches change, at Theo's
	_swatches.visible = kind in ["hair", "eye_shape"] or _parts.visible
	if not _swatches.visible:
		return
	var colours: Array = Looks.offered(Looks.LISTS[own])
	var chosen: String = wardrobe.showing[own]
	_swatches.columns = colours.size()
	if _parts.visible:
		var dyes := Looks.dyes(wardrobe.showing, id)
		if Looks.part(id, part).is_empty():
			part = parts[0].id
		for entry: Dictionary in parts:
			var colour := "Mixed" if dyes[entry.id] == "" else str(Looks.tone(dyes[entry.id]).name)
			# with four there is only room for the colour
			var words := colour if parts.size() > 3 else "%s: %s" % [entry.name, colour.to_lower()]
			var button := _toggle("part_" + str(entry.id), words, 14 if parts.size() < 3 else 13)
			button.tooltip_text = entry.name
			button.pressed.connect(func() -> void: pick_part.call_deferred(entry.id))  # this button is replaced
			_light(button, entry.id == part, 10.0 if parts.size() < 3 else 3.0)
			_parts.add_child(button)
		var here := Looks.part(id, part)
		colours = Looks.colours(here)
		chosen = dyes[part]
		_swatches.columns = colours.size() if here.get("glows", false) else 8
		if here.colour == "":  # the mix it was made in can be had back
			colours = [{"id": "", "name": "mixed"}] + colours
			_swatches.columns = 9
	for colour: Dictionary in colours:
		var swatch := Button.new()
		swatch.name = "swatch_" + ("mixed" if colour.id == "" else str(colour.id))
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.tooltip_text = str(colour.name).capitalize()
		swatch.custom_minimum_size = Vector2(28, 28)
		var on: bool = chosen == colour.id
		var style := Style.box(Color(colour.get("swatch", "ffffff")), 14, Vector3.ZERO)
		if on:
			style.set_border_width_all(5)
			style.border_color = Style.TEAL
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, style)
		if colour.id == "":
			swatch.draw.connect(_draw_mix.bind(swatch, 9.0 if on else 11.0))
		var colour_part := part
		swatch.pressed.connect(func() -> void:  # this swatch is replaced
			if kind in ["hair", "eye_shape"]:
				wardrobe.show.call_deferred({own: colour.id})
			else:
				wardrobe.dye.call_deferred(kind, id, {colour_part: colour.id}))
		_swatches.add_child(swatch)


## Four quarters of colour, for "as it was made".
static func _draw_mix(swatch: Button, radius: float) -> void:
	var middle := swatch.size / 2.0
	var quarters := ["ec86a4", "7aa6de", "f2c44a", "8cc7a1"]
	for i in quarters.size():
		var points := PackedVector2Array([middle])
		for step in 7:
			points.append(middle + Vector2.from_angle((i + step / 6.0) * PI / 2.0) * radius)
		swatch.draw_colored_polygon(points, Color(quarters[i]))


func _draw_foot() -> void:
	var inventory := wardrobe.inventory
	var showing := wardrobe.showing
	var price := wardrobe.haircut_price()
	var changed := wardrobe.differs(Looks.BARBER)
	var anything := changed
	if clothes:
		var id: String = showing[tab]
		var owned := inventory.owns(tab, id)
		price = wardrobe.price_of(tab, id)
		changed = wardrobe.differs_in(tab)
		anything = RAIL_TABS.any(func(rail: Array) -> bool: return wardrobe.differs_in(rail[0]))
		var voucher := not owned and price == 0
		var item: String = Looks.entry(tab, id).name
		_note.text = "" if id == "none" else "%s · %s" % [item,
			"yours" if owned else "free with your welcome voucher" if voucher else "%d acorns" % price]
		var owned_words := "Keep colour" if tab == "hand" and id == inventory.look.hand else "Hold it" if tab == "hand" else "Wear it"
		var none_words := "Put it away" if tab == "hand" else "Take it off"
		_do_text.text = none_words if id == "none" else owned_words if owned else "Take it" if voucher else "Buy"
		_keep_text.text = "Keep my clothes" if tab == "outfit" else "Put it back"
	else:
		var note := {"skin": "", "hair": "", "beard": "Your beard and eyebrows match your hair colour.", "eye_shape": "",
			"brows": "Your eyebrows match your hair colour.", "mouth": ""}
		_note.text = "Your first visit is free, with your welcome voucher." if price == 0 else note[tab]
		_do_text.text = "Cut it" if tab == "hair" else "Do it"
		_keep_text.text = "Keep my look"
	_note.visible = _note.text != ""
	_does.text = Inventory.effect_of(showing[tab]) if tab == "hand" else ""
	_does.visible = _does.text != ""
	var short := price > inventory.acorns
	if short:
		_note.text = "You need %d more acorns." % (price - inventory.acorns)
		_note.visible = true
	for child in _price.get_children():
		_price.remove_child(child)
		child.queue_free()
	_price.add_child(Style.acorns(str(price), 20))
	for button: Button in [_keep, _do]:
		button.disabled = not anything if button == _keep else not changed or short
		button.modulate.a = 0.5 if button.disabled else 1.0
