## Barnaby's counter, beside the talk: the seeds by family, and the harvest he buys. A click chooses
## and the teal button asks, as saying it does.
class_name SeedBook
extends CanvasLayer

signal closed

const WIDTH := 452.0

var inventory: Inventory
var selling := false      # the "Sell harvest" tab
var family := "pop"
var picked := ""          # a lesson id, or on the other tab a material
var _buy_confirm: Callable   # (seed_id, price) -> bool
var _sell_confirm: Callable  # (material, count, price) -> bool
var _busy := false
var _scrolled := 0  # down the harvest, so that choosing does not jump back to the top
var _body := VBoxContainer.new()
var _foot := HBoxContainer.new()
var _tabs := {}


func _init(with_inventory: Inventory, buy_confirm: Callable, sell_confirm: Callable) -> void:
	inventory = with_inventory
	_buy_confirm = buy_confirm
	_sell_confirm = sell_confirm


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
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.label("Barnaby’s seeds", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(LessonScreen._button("close", "Close", "Esc", closed.emit))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for entry: Array in [["buy", "Buy seeds", false], ["sell", "Sell harvest", true]]:
		var button := LookBook._toggle("tab_" + entry[0], entry[1], 14)
		button.clip_text = false
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(show_tab.bind(entry[2]))
		row.add_child(button)
		_tabs[entry[2]] = button
	_body.add_theme_constant_override("separation", 8)
	_body.custom_minimum_size = Vector2(0, 252)  # the same for both tabs, and clear of the talk below
	column.add_child(_body)
	column.add_child(_foot)
	inventory.changed.connect(_draw)
	show_tab(false)


func show_tab(sell: bool) -> void:
	selling = sell
	picked = ""
	_draw()


func show_family(id: String) -> void:
	family = id
	picked = ""
	_draw()


func pick(id: String) -> void:
	picked = id
	_draw()


## The teal button: asks, then buys the chosen seed, or sells one of the chosen material.
func choose() -> void:
	if _busy or picked == "":
		return
	_busy = true
	if selling:
		var count := 1
		if inventory.how_many(picked) > 0 and await _sell_confirm.call(picked, count, Farm.material_price(picked)):
			inventory.sell(picked, count)
	else:
		var cost := SeedTrade.price(inventory)
		if inventory.acorns >= cost and await _buy_confirm.call(Farm.seed_of(picked), cost):
			inventory.buy(Farm.seed_of(picked), cost)
	_busy = false
	_draw()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		choose()


func _draw() -> void:
	for sell: bool in _tabs:
		LookBook._light(_tabs[sell], sell == selling, 6.0)
	for box: Control in [_body, _foot]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if selling:
		_draw_harvest()
	else:
		_draw_seeds()


func _draw_seeds() -> void:
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	_body.add_child(chips)
	for entry: Dictionary in Farm.data().families:
		var chip := LookBook._toggle("family_" + entry.id, entry.name, 13)
		chip.clip_text = false
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		chip.pressed.connect(show_family.bind(entry.id))
		LookBook._light(chip, entry.id == family, 6.0)
		chips.add_child(chip)
	var lessons: Array = SoundRun.data().sounds.filter(func(s: Dictionary) -> bool: return s.family == family)
	if picked == "":
		picked = lessons[0].id
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.custom_minimum_size = Vector2(0, 2 * 68 + 6)  # two rows, whatever the family
	_body.add_child(grid)
	for lesson: Dictionary in lessons:
		grid.add_child(_tile(lesson))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_body.add_child(row)
	row.add_child(LessonScreen.picture(Farm.crop_picture(picked, 5), 80))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var name := Style.label(Farm.seed_name(picked), 18)
	name.name = "name"
	words.add_child(name)
	var about := Style.label("As in %s. Grows %s." % [SoundRun.sound_of(picked).example, Farm.plant_name(picked)], 14, Style.SOFT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(300, 0)
	words.add_child(about)
	var cost := SeedTrade.price(inventory)
	_footer(cost, "Buy", inventory.acorns >= cost)


func _tile(lesson: Dictionary) -> Button:
	var on: bool = lesson.id == picked
	var tile := Button.new()
	tile.name = "choice_" + lesson.id
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size = Vector2(79, 68)
	var style := Style.box(Style.TEAL if on else Color.WHITE, 14, Vector3.ZERO)
	for state in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(state, style)
	tile.pressed.connect(func() -> void: pick.call_deferred(lesson.id))  # this tile is replaced
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(column)
	var plant := LessonScreen.picture(Inventory.picture(Farm.harvest_of(lesson.id)), 46)  # what it grows
	plant.name = "plant"
	plant.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(plant)
	var label := Style.label(lesson.example, 12, Color.WHITE if on else Style.INK)  # a word with its sound
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var held := inventory.how_many(Farm.seed_of(lesson.id))
	if held > 0:
		var badge := PanelContainer.new()
		var back := Style.box(Style.ORANGE, 8, Vector3(1, -3, -3), 0)
		back.set_border_width_all(0)
		badge.add_theme_stylebox_override("panel", back)
		badge.add_child(Style.label(str(held), 11))
		badge.position = Vector2(60, 3)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(badge)
	return tile


func _draw_harvest() -> void:
	var held: Array = inventory.ids("farm").filter(Farm.is_harvest)
	if held.is_empty():
		var none := LessonScreen._line("Nothing to sell yet.\nPlant a seed at home and harvest it.", 16, Style.SOFT)
		none.name = "nothing"
		none.size_flags_vertical = Control.SIZE_EXPAND_FILL
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_body.add_child(none)
		picked = ""
		_footer(int(Farm.data().material_price), "Sell", false)
		return
	if not picked in held:
		picked = held[0]
	var scroll := ScrollContainer.new()  # up to one kind for each sound
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for material: String in held:
		rows.add_child(_row(material))
	scroll.set_deferred("scroll_vertical", _scrolled)
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: _scrolled = int(value))
	_footer(Farm.material_price(picked), "Sell one", true)


func _row(material: String) -> Button:
	var button := Button.new()
	button.name = "sell_" + material
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 44)
	PlantPanel._light(button, material == picked)
	button.pressed.connect(func() -> void: pick.call_deferred(material))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -16
	button.add_child(row)
	row.add_child(LessonScreen.picture(Inventory.picture(material), 36))
	var name := Style.label(Inventory.catalogue()[material].name, 17)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	row.add_child(Style.label("×%d" % inventory.how_many(material), 18))
	return button


func _footer(amount: int, word: String, able: bool) -> void:
	var price := HBoxContainer.new()
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.add_child(Style.acorns("Free" if amount == 0 else str(amount), 22))
	_foot.add_child(price)
	var button := LessonScreen._button("do", word, "Enter", choose, Style.TEAL)
	button.disabled = not able
	button.modulate.a = 1.0 if able else 0.5
	_foot.add_child(button)
