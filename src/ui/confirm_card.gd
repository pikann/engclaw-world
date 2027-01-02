## Asks the player before any acorns are taken (approved in ENGC-343). Sizes are the design's.
class_name ConfirmCard
extends CanvasLayer

signal answered(yes: bool)

var _picture: Texture2D
var _title := ""
var _about := ""
var _price := 0
var _acorns := 0
var _yes := "Buy"
var _done := false
var aside := false  # to the right, so the player stays in sight
var earning := false  # the player is selling: the price is what they get
var materials: Array[Control] = []  # what it takes besides acorns, shown in a row with the price
var free_note := "Your welcome voucher pays for it."  # shown when the price is nothing
var note := ""  # in place of the line about acorns
var photo := false  # the picture is a view, not a cut-out: it fills a larger circle, cut round


func _init(picture: Texture2D, title: String, about: String, price: int, acorns: int, yes := "Buy") -> void:
	_picture = picture
	_title = title
	_about = about
	_price = price
	_acorns = acorns
	_yes = yes


func _ready() -> void:
	layer = 3
	var dim := ColorRect.new()  # nothing behind can be clicked while the card is up
	dim.color = Color(0.125, 0.086, 0.204, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(28, 28, 28))))
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)  # high, so the question below stays readable
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 56 if photo else 80  # a card with a photo is taller
	card.custom_minimum_size = Vector2(436, 0)
	if aside:
		card.offset_left = 402
		card.offset_right = 402
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	card.add_child(column)

	var across := 112 if photo else 84
	var circle := Panel.new()
	circle.add_theme_stylebox_override("panel", Style.box(Style.ORANGE, across / 2, Vector3.ZERO))
	circle.custom_minimum_size = Vector2(across, across)
	circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var art := TextureRect.new()
	art.name = "picture"
	art.texture = _picture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if photo:
		var window := Panel.new()  # only what falls inside its circle is drawn
		window.add_theme_stylebox_override("panel", Style.box(Color.WHITE, across / 2 - 6, Vector3.ZERO))
		window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		window.position = Vector2(6, 6)
		window.size = Vector2(across - 12, across - 12)
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = window.size
		window.add_child(art)
		circle.add_child(window)
	else:
		art.position = Vector2(10, 10)
		art.size = Vector2(64, 64)
		circle.add_child(art)
	column.add_child(circle)

	column.add_child(_line(_title, 26, Style.INK))
	column.add_child(_line(_about, 15, Style.SOFT))
	var cost := PanelContainer.new()
	cost.add_theme_stylebox_override("panel", Style.box(Color.WHITE, 24, Vector3(16, 5, 5)))
	cost.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var paid := HBoxContainer.new()
	paid.add_theme_constant_override("separation", 12)
	var coins := Style.acorns(str(_price), 24)
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	paid.add_child(coins)
	for mark in materials:
		paid.add_child(mark)
	cost.add_child(paid)
	column.add_child(cost)
	column.add_child(_line(note if note != "" else "You have %d. After selling: %d" % [_acorns, _acorns + _price] if earning
		else free_note if _price == 0 else "You have %d. After buying: %d" % [_acorns, _acorns - _price], 15, Style.SOFT))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var no := Style.button([Style.label("Not now", 16), Style.key("Esc")], Color.WHITE)
	no.name = "no"
	no.pressed.connect(answer.bind(false))
	row.add_child(no)
	var yes := Style.button([Style.label(_yes, 16, Color.WHITE), Style.key("Enter")], Style.TEAL)
	yes.name = "yes"
	yes.pressed.connect(answer.bind(true))
	row.add_child(yes)


## Answers once and closes.
func answer(yes: bool) -> void:
	if _done:
		return
	_done = true
	get_parent().remove_child(self)
	queue_free()
	answered.emit(yes)


## The card takes every key, so the talk behind it does not hear them.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			answer(false)
		KEY_ENTER, KEY_KP_ENTER:
			answer(true)


static func _line(text: String, size: int, colour: Color) -> Label:
	var label := Style.label(text, size, colour)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
