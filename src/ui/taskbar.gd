## The task bar in the bottom-right corner: the bag, spell book, friends and the places to travel to.
## Sizes are the design's, on a 1280 × 800 screen. The art is in assets/ui/taskbar.
class_name Taskbar
extends CanvasLayer

signal chosen(id: String)  # a button that does something was clicked, or its key pressed

const WORKING := ["map", "bag", "home"]  # the others only say they are coming

const ART := "res://assets/ui/taskbar/"
## id (also its icon), name, key, key cap, left edge on the board
const ITEMS := [
	["map", "Map", KEY_TAB, "Tab", 17], ["bag", "Bag", KEY_I, "I", 91], ["spells", "Spells", KEY_B, "B", 165],
	["friends", "Friends", KEY_O, "O", 239], ["farm", "Farm", KEY_G, "G", 333], ["home", "Home", KEY_H, "H", 407],
]
const BOARD := Vector2(492, 112)
const SLOT := Vector2(68, 82)
const LIFT := 9.0
const FLASH_SECONDS := 1.5

var _slots := {}  # id -> Control that lifts
var _wells := {}  # id -> TextureRect
var _tip := PanelContainer.new()
var _tip_text := Style.label("", 13, Color.WHITE)
var held := "": set = _hold  # the button whose screen is open: it stays lifted
var _hovered := ""
var _pressed := ""  # shown for a moment after its key or a click
var _flash := Timer.new()


func _ready() -> void:
	layer = 2  # above an open screen, so it can be closed from here
	var board := Control.new()
	board.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	board.offset_left = -18 - BOARD.x
	board.offset_top = -18 - BOARD.y
	board.offset_right = -18
	board.offset_bottom = -18
	add_child(board)
	board.add_child(_picture("board", Vector2.ZERO, Vector2(492, 120)))
	for item: Array in ITEMS:
		board.add_child(_slot(item[0], item[1], item[3], item[4]))
	var style := Style.box(Style.INK, 12, Vector3(9, 4, 4), 0)
	style.set_border_width_all(0)
	_tip.add_theme_stylebox_override("panel", style)
	_tip.add_child(_tip_text)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.z_index = 2
	_tip.visible = false
	board.add_child(_tip)
	_flash.one_shot = true
	_flash.wait_time = FLASH_SECONDS
	_flash.timeout.connect(func() -> void:
		_pressed = ""
		_show())
	add_child(_flash)


## The id of the lifted button, or "".
func shown() -> String:
	if _pressed != "":
		return _pressed
	return _hovered if _hovered != "" else held


func press(id: String) -> void:
	if id in WORKING:
		chosen.emit(id)
		return
	_pressed = id
	_flash.start()
	_show()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.echo:
		return
	for item: Array in ITEMS:
		if event.physical_keycode == item[2]:
			press(item[0])
			get_viewport().set_input_as_handled()
			return


func _hold(id: String) -> void:
	held = id
	_pressed = ""
	_show()


func _slot(id: String, title: String, cap: String, left: int) -> Control:
	var area := Control.new()  # stays put, so lifting never moves the button out from under the mouse
	area.name = id
	area.position = Vector2(left, 13)
	area.size = SLOT
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	area.mouse_entered.connect(func() -> void:
		_hovered = id
		_show())
	area.mouse_exited.connect(func() -> void:
		if _hovered == id:
			_hovered = ""
			_show())
	area.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			press(id))
	var lifted := Control.new()
	lifted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(lifted)
	var well := _picture("well", Vector2(-6, -8), Vector2(80, 80))
	lifted.add_child(well)
	lifted.add_child(_picture(id, Vector2(2, 4), Vector2(64, 64)))
	var pill := PanelContainer.new()
	var pill_style := Style.box(Style.PLUM, 10, Vector3(6, -1, -1), 0)
	pill_style.set_border_width_all(0)
	pill.add_theme_stylebox_override("panel", pill_style)
	pill.add_child(Style.label(title, 12, Style.CREAM))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var under := CenterContainer.new()  # centres the name whatever its width
	under.position = Vector2(-6, SLOT.y - 21)
	under.size = Vector2(SLOT.x + 12, 19)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.z_index = 1
	under.add_child(pill)
	lifted.add_child(under)
	lifted.add_child(_key_cap(cap))
	_slots[id] = lifted
	_wells[id] = well
	return area


## The small dark key cap at a slot's top-right corner.
func _key_cap(text: String) -> Control:
	var cap := PanelContainer.new()
	var style := Style.box(Style.INK, 7, Vector3(2, -2, -2), 2)
	style.set_border_width_all(2)
	style.border_color = Style.CREAM
	cap.add_theme_stylebox_override("panel", style)
	var label := Style.label(text, 11, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(label)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.custom_minimum_size = Vector2(21, 20)
	var corner := HBoxContainer.new()  # keeps the right edge still, however wide the key's name is
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.position = Vector2(SLOT.x - 37, -6)
	corner.size = Vector2(40, 20)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.z_index = 1  # over the next slot's art
	corner.add_child(cap)
	return corner


func _picture(file: String, at: Vector2, size: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = load(ART + file + ".png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = at
	picture.size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _show() -> void:
	var id := shown()
	var coming := not id in WORKING
	for item: Array in ITEMS:
		var on: bool = item[0] == id or item[0] == held
		_slots[item[0]].position.y = -LIFT if on else 0.0
		_wells[item[0]].texture = load(ART + ("well_on" if on else "well") + ".png")
		if item[0] == id and coming:
			_tip_text.text = "%s · coming soon" % item[1]
			_tip.reset_size()
			var width := _tip.get_combined_minimum_size().x
			_tip.position = Vector2(minf(item[4] + SLOT.x / 2 - width / 2, BOARD.x - width), -34)
	_tip.visible = id != "" and coming
