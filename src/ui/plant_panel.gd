## At an empty plot: the seeds in the bag, one of which goes in it.
class_name PlantPanel
extends CanvasLayer

signal closed
signal chosen(seed_id: String)

var inventory: Inventory
var picked := ""
var _rows := {}  # seed id -> Button
var _list := VBoxContainer.new()


func _init(with_inventory: Inventory) -> void:
	inventory = with_inventory


func _ready() -> void:
	layer = 2
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(18, 14, 14))))
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_right = -20
	card.custom_minimum_size = Vector2(440, 0)
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.label("Plant a seed", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(LessonScreen._button("close", "Close", "Esc", closed.emit, Style.CREAM))
	var seeds := inventory.ids("farm").filter(Farm.is_seed)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, mini(seeds.size(), 4) * 90)
	scroll.follow_focus = true
	column.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	for id: String in seeds:
		_list.add_child(_row(id))
	var note := LessonScreen._line("No seeds? Barnaby sells them in town." if seeds.is_empty()
		else "Barnaby sells more seeds in town.", 14, Style.SOFT)
	column.add_child(note)
	if not seeds.is_empty():
		var plant := LessonScreen._button("plant", "Plant", "Enter", choose, Style.TEAL)
		plant.size_flags_horizontal = Control.SIZE_SHRINK_END
		column.add_child(plant)
		pick(seeds[0])


func _row(id: String) -> Button:
	var sound := Farm.sound_in(id)
	var button := Button.new()
	button.name = id
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 82)
	button.pressed.connect(pick.bind(id))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -16
	button.add_child(row)
	row.add_child(LessonScreen.picture(Farm.crop_picture(sound, 5), 72))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(Style.label(Farm.seed_name(sound), 18))
	var crop: String = Farm.plant_name(sound)
	var about := "%s · as in %s" % [crop[0].to_upper() + crop.substr(1), SoundRun.sound_of(sound).example]
	if inventory.mastered.has(sound):
		about += " · %s before" % "★".repeat(inventory.mastered[sound])
	words.add_child(Style.label(about, 13, Style.SOFT))
	row.add_child(words)
	row.add_child(Style.label("×%d" % inventory.how_many(id), 18))
	_rows[id] = button
	_light(button, false)
	return button


static func _light(button: Button, on: bool) -> void:
	var style := Style.box(LessonScreen.DONE if on else Style.CREAM, 16, Vector3.ZERO)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)


func pick(id: String) -> void:
	picked = id
	for other: String in _rows:
		_light(_rows[other], other == id)


func choose() -> void:
	if picked != "":
		chosen.emit(picked)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		return
	var viewport := get_viewport()  # closing takes the panel off the tree
	viewport.set_input_as_handled()
	if key.echo or not key.pressed:
		return
	var ids := _rows.keys()
	match key.physical_keycode:
		KEY_ESCAPE:
			closed.emit()
		KEY_ENTER, KEY_KP_ENTER:
			choose()
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			if not ids.is_empty():
				var step := -1 if key.physical_keycode in [KEY_UP, KEY_W] else 1
				pick(ids[posmod(ids.find(picked) + step, ids.size())])
				(_list.get_parent() as ScrollContainer).ensure_control_visible(_rows[picked])
