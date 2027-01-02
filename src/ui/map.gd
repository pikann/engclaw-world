## The map screen, over the town: an old torn map, drawn by hand, with the open places as small islands in
## a sea of cloud that hides what is still to come, and the way to them. Sizes are the design's, on a 1280 × 800 screen. The art is in assets/ui/map.
class_name MapScreen
extends CanvasLayer

signal closed
signal travel(place: String)

const ART := "res://assets/ui/map/"
const SIZE := Vector2(1168, 652)
## id -> name, what the card says, its icon on the task bar, where its picture goes, the top of its name plate
## and the tip of the pin while the player is there. The player's home is not on it: the task bar's Home button
## goes there. The islands are scattered as their ways lie, smaller the further off, with cloud left between
## them for the places to come; the ways and that cloud are drawn into sheet.webp.
const PLACES := {
	"square": {"name": "Wordhollow", "about": "The town square and its shops.", "icon": "map",
		"at": Rect2(566, 273, 168, 134), "plate": Vector2(650, 404), "pin": Vector2(650, 310)},
	"farm": {"name": "Sproutsong Farm", "about": "Grandpa Moss's farm.", "icon": "farm",
		"at": Rect2(846, 323, 164, 135), "plate": Vector2(928, 455), "pin": Vector2(928, 337)},
	"waterfall": {"name": "The Waterfall", "about": "Seven places to fish from.", "icon": "waterfall",
		"at": Rect2(469, 448, 166, 137), "plate": Vector2(552, 582), "pin": Vector2(552, 491)},
	"academy": {"name": "Coven Academia", "about": "A school in a tree, where it is always night.", "icon": "academy",
		"at": Rect2(705, 99, 149, 122), "plate": Vector2(780, 218), "pin": Vector2(780, 160)},
	"barracks": {"name": "Knights' Barracks", "about": "A keep, a training yard and a spell circle.", "icon": "barracks",
		"at": Rect2(365, 199, 154, 126), "plate": Vector2(442, 322), "pin": Vector2(442, 213)},
	"forest": {"name": "Hushwood", "about": "A great forest to explore.", "icon": "forest",
		"at": Rect2(131, 221, 169, 139), "plate": Vector2(215, 357), "pin": Vector2(154, 273)},
}
const ISLAND := Vector2(248, 204)  # the size the islands were drawn for, with their glow 40 round them
const CARD_FOOT := 626.0  # the card stands on the sheet's lower left, however many lines it has

var here := "square"  # where the player is: a place, or "home"
var picked := ""  # the place on the card

var _rings := {}  # id -> TextureRect
var _body := Control.new()  # the card, rebuilt on each pick


func _init(player_is_at := "square") -> void:
	here = player_is_at


func _ready() -> void:
	var dim := ColorRect.new()  # also keeps clicks and the wheel away from the town
	dim.color = Color(0.125, 0.086, 0.204, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var board := Control.new()
	board.set_anchors_preset(Control.PRESET_CENTER_TOP)
	board.offset_left = -SIZE.x / 2
	board.offset_right = SIZE.x / 2
	board.offset_top = 14
	board.offset_bottom = 14 + SIZE.y
	add_child(board)
	board.add_child(_picture(ART + "sheet.webp", Vector2.ZERO, SIZE))
	board.add_child(_picture("res://assets/ui/taskbar/map.png", Vector2(16, 12), Vector2(56, 56)))
	var title := Style.label("World map", 30, Style.CREAM)
	title.add_theme_color_override("font_outline_color", Style.PLUM)
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(80, 20)
	board.add_child(title)
	var close := Style.button([Style.label("Close", 17), Style.key("Esc")], Style.CREAM)
	close.name = "close"
	close.pressed.connect(func() -> void: closed.emit())
	BagScreen._at_right(close, board, SIZE.x - 18, 16)

	for id: String in PLACES:
		_draw_place(board, id)

	if PLACES.has(here):
		var tip: Vector2 = PLACES[here].pin
		board.add_child(_picture(ART + "pin.png", tip - Vector2(17, 45), Vector2(34, 50)))
		var you := _plate("You are here", 12, Vector4(10, 1, 1, 3))
		you.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_centred(you, board, tip + Vector2(0, -68))

	board.add_child(_body)
	pick("farm" if here == "square" else "square")


func pick(id: String) -> void:
	picked = id
	for place: String in _rings:
		_rings[place].visible = place == picked
	_draw_card()


## The card's button.
func go() -> void:
	if picked != here:
		travel.emit(picked)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()  # first: closing takes this screen off the tree
			closed.emit()
		KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			go()


func _draw_place(board: Control, id: String) -> void:
	var place: Dictionary = PLACES[id]
	var at: Rect2 = place.at
	var glow := Vector2(40, 40) * at.size.x / ISLAND.x
	var ring := _picture(ART + id + "_ring.png", at.position - glow, at.size + glow * 2)
	board.add_child(ring)
	_rings[id] = ring
	var island := _picture(ART + id + ".png", at.position, at.size)
	# drawn much smaller than their pictures: by their mipmaps, or the fine lines break up
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	island.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	island.name = "island_" + id
	island.mouse_filter = Control.MOUSE_FILTER_STOP
	island.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	island.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pick(id))
	board.add_child(island)
	var plate := Style.button([Style.label(place.name, 15)], Style.CREAM, 14, Vector3(13, 2, 2), 3)
	plate.name = "plate_" + id
	plate.pressed.connect(pick.bind(id))
	_centred(plate, board, place.plate)


func _draw_card() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var place: Dictionary = PLACES[picked]
	var card := PanelContainer.new()
	card.name = "card"
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 18, Vector3(12, 7, 9), 5)))
	card.position.x = 44
	card.size = Vector2(224, 0)
	_body.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	card.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/taskbar/%s.png" % place.icon)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(36, 36)
	head.add_child(icon)
	head.add_child(Style.label(place.name, 17))
	column.add_child(head)
	var about := Style.label(place.about, 13, Style.SOFT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 196
	column.add_child(about)
	if picked == here:
		var stay := Style.label("You are here", 15, Style.TEAL)
		stay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stay.custom_minimum_size.y = 38
		stay.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		column.add_child(stay)
		_stand_card.call_deferred(card)
		return
	var there := Style.button([Style.label("Go there", 16, Color.WHITE), Style.key("Enter")], Style.TEAL)
	there.name = "go"
	there.pressed.connect(func() -> void: go.call_deferred())  # travelling takes this screen away
	column.add_child(there)
	_stand_card.call_deferred(card)


## Once its lines have wrapped, so that its height is known.
func _stand_card(card: Control) -> void:
	if is_instance_valid(card):
		card.size.y = 0
		card.position.y = CARD_FOOT - card.get_combined_minimum_size().y


func _plate(text: String, size: int, padding: Vector4) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel",
		Style.shadowed(Style.box(Style.CREAM, 14, Vector3(padding.x, padding.y, padding.z), int(padding.w))))
	pill.add_child(Style.label(text, size))
	return pill


## Places a control so that its middle is at `top`, whatever its width.
static func _centred(node: Control, parent: Control, top: Vector2) -> void:
	var holder := CenterContainer.new()
	holder.position = top - Vector2(130, 0)
	holder.size = Vector2(260, 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(node)
	parent.add_child(holder)


static func _picture(path: String, at: Vector2, size: Vector2) -> TextureRect:
	return BagScreen._picture(path, at, size)
