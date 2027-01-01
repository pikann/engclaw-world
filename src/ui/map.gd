## The map screen, over the town: an old torn map, drawn by hand, with the open places as small islands in
## a sea of cloud that hides what is still to come, and the way to them. Sizes are the design's, on a 1280 × 800 screen. The art is in assets/ui/map.
class_name MapScreen
extends CanvasLayer

signal closed
signal travel(place: String)

const ART := "res://assets/ui/map/"
const SIZE := Vector2(1168, 652)
## id -> name, what the card says, its icon on the task bar, where its picture goes, its name plate and
## the tip of the pin while the player is there. The player's home is not on it: the task bar's Home button goes there.
const PLACES := {
	"square": {"name": "Wordhollow", "about": "The town square and its shops.", "icon": "map",
		"at": Rect2(384, 230, 240, 192), "plate": Vector2(504, 422), "pin": Vector2(504, 246)},
	"farm": {"name": "Sproutsong Farm", "about": "Grandpa Moss's farm.", "icon": "farm",
		"at": Rect2(768, 156, 248, 204), "plate": Vector2(896, 366), "pin": Vector2(896, 172)},
	"waterfall": {"name": "The Waterfall", "about": "Seven places to fish from.", "icon": "waterfall",
		"at": Rect2(104, 150, 248, 204), "plate": Vector2(228, 360), "pin": Vector2(228, 166)},
	"academy": {"name": "Coven Academia", "about": "A school in a tree, where it is always night.", "icon": "academy",
		"at": Rect2(600, 420, 248, 204), "plate": Vector2(724, 596), "pin": Vector2(724, 438)},
	"barracks": {"name": "Knights' Barracks", "about": "A keep, a training yard and a spell circle.", "icon": "barracks",
		"at": Rect2(876, 404, 248, 204), "plate": Vector2(1000, 590), "pin": Vector2(1000, 420)},
	"forest": {"name": "Hushwood", "about": "A great forest to explore.", "icon": "forest",
		"at": Rect2(336, 436, 248, 204), "plate": Vector2(460, 606), "pin": Vector2(370, 512)},
}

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
		board.add_child(_picture(ART + "pin.png", tip - Vector2(24, 62), Vector2(48, 70)))
		var you := _plate("You are here", 14, Vector4(12, 2, 2, 3))
		you.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_centred(you, board, tip + Vector2(0, -96))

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
	var ring := _picture(ART + id + "_ring.png", at.position - Vector2(40, 40), at.size + Vector2(80, 80))
	board.add_child(ring)
	_rings[id] = ring
	var island := _picture(ART + id + ".png", at.position, at.size)
	island.name = "island_" + id
	island.mouse_filter = Control.MOUSE_FILTER_STOP
	island.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	island.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pick(id))
	board.add_child(island)
	var plate := Style.button([Style.label(place.name, 18)], Style.CREAM, 18, Vector3(20, 3, 3), 4)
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
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(14, 8, 10), 6)))
	card.position = Vector2(56, 434)
	card.size = Vector2(262, 0)
	_body.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/taskbar/%s.png" % place.icon)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(46, 46)
	head.add_child(icon)
	head.add_child(Style.label(place.name, 22))
	column.add_child(head)
	column.add_child(Style.label(place.about, 15, Style.SOFT))
	if picked == here:
		var stay := Style.label("You are here", 17, Style.TEAL)
		stay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stay.custom_minimum_size.y = 46
		stay.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		column.add_child(stay)
		return
	var there := Style.button([Style.label("Go there", 18, Color.WHITE), Style.key("Enter")], Style.TEAL)
	there.name = "go"
	there.pressed.connect(func() -> void: go.call_deferred())  # travelling takes this screen away
	column.add_child(there)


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
