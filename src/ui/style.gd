## The look of the game's screens (approved in ENGC-343): cream panels, plum outline, chunky shadow.
## Sizes are the design's, on a 1280 × 800 screen.
class_name Style
extends RefCounted

const CREAM := Color("fff8ec")
const INK := Color("2e2340")
const PLUM := Color("3a2b52")
const TEAL := Color("17807a")
const ORANGE := Color("f08a3c")
const PINK := Color("ffe3e3")
const RED := Color("8a1f2b")
const SOFT := Color("6f6285")


static func font() -> Font:
	var rounded := SystemFont.new()
	rounded.font_names = PackedStringArray(["ui-rounded", "SF Pro Rounded", "Arial Rounded MT Bold", "sans-serif"])
	rounded.font_weight = 700
	return rounded


## `padding` is left and right, top, bottom: inside the outline, as the design gives it.
static func box(color: Color, radius := 22, padding := Vector3(16, 8, 8), bottom := 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(3)
	style.border_width_bottom = bottom
	style.border_color = PLUM
	style.content_margin_left = padding.x + 3
	style.content_margin_right = padding.x + 3
	style.content_margin_top = padding.y + 3
	style.content_margin_bottom = padding.z + bottom
	return style


static func shadowed(style: StyleBoxFlat) -> StyleBoxFlat:
	style.shadow_color = Color(INK, 0.35)
	style.shadow_size = 1
	style.shadow_offset = Vector2(0, 6)
	return style


## Gives every hover card in the game the game's look, once.
static func dress_tooltips() -> void:
	var theme := ThemeDB.get_default_theme()  # the screens hang on plain nodes, so no theme of ours reaches them
	theme.set_stylebox("panel", "TooltipPanel", box(CREAM, 14, Vector3(10, 4, 4), 6))
	theme.set_font("font", "TooltipLabel", font())
	theme.set_font_size("font_size", "TooltipLabel", 15)
	theme.set_color("font_color", "TooltipLabel", INK)
	theme.set_color("font_shadow_color", "TooltipLabel", Color.TRANSPARENT)


static func label(text: String, size := 18, color := INK) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", font())
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


## An acorn and a number, as wherever money is shown. The label is named "amount".
static func acorns(amount: String, size := 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = load("res://assets/ui/acorn.png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(32, 36) * size / 24.0
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var number := label(amount, size)
	number.name = "amount"
	row.add_child(number)
	return row


## What says, hovered, what it is: a name, how to come by it, and how things stand.
class Hinted extends Control:
	var title := ""
	var about := ""
	var note := ""
	var warn := false  # the note is bad news

	func _make_custom_tooltip(_for_text: String) -> Object:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 0)
		card.add_child(Style.label(title, 17))
		card.add_child(Style.label(about, 13, Style.SOFT))
		card.add_child(Style.label(note, 13, Style.RED if warn else Style.TEAL))
		return card


## A material wanted, to stand in a row with a price: its picture, and under it how many the player
## has of how many it takes, in red when that is not enough.
static func material(picture: Texture2D, have: int, need: int) -> Hinted:
	var node := Hinted.new()
	node.custom_minimum_size = Vector2(56, 74)
	node.mouse_filter = Control.MOUSE_FILTER_PASS  # for the tooltip
	var art := TextureRect.new()
	art.texture = picture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = Vector2(56, 56)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(art)
	var count := PanelContainer.new()
	var short := have < need
	var back := box(PINK if short else CREAM, 9, Vector3(3, -3, -3), 2)
	back.set_border_width_all(2)
	count.add_theme_stylebox_override("panel", back)
	var number := label("%d/%d" % [have, need], 12, RED if short else INK)
	number.name = "count"
	count.add_child(number)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var under := CenterContainer.new()
	under.position = Vector2(0, 56)
	under.size = Vector2(56, 18)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(count)
	node.add_child(under)
	return node


## A key cap, such as the V in "Hold V to talk".
static func key(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	var style := box(Color.WHITE, 8, Vector3(5, 1, 0), 4)
	style.set_border_width_all(2)
	style.border_width_bottom = 4
	cap.add_theme_stylebox_override("panel", style)
	cap.custom_minimum_size = Vector2(28, 28)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := label(text, 14)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(name)
	return cap


## A button whose content is laid out in a row: words and key caps.
static func button(parts: Array[Control], color := CREAM, radius := 16, padding := Vector3(16, 9, 9),
		bottom := 6) -> Button:
	var node := Button.new()
	node.focus_mode = Control.FOCUS_NONE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = padding.x + 3
	row.offset_right = -padding.x - 3
	row.offset_top = padding.y + 3
	row.offset_bottom = -padding.z - bottom
	node.add_child(row)
	for part in parts:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(part)
	var fit := func() -> void:
		node.custom_minimum_size = row.get_combined_minimum_size() \
			+ Vector2(padding.x * 2 + 6, padding.y + padding.z + 3 + bottom)
	row.minimum_size_changed.connect(fit)
	row.ready.connect(fit)
	paint(node, color, radius, padding, bottom)
	return node


static func paint(node: Button, color: Color, radius := 16, padding := Vector3(16, 9, 9), bottom := 6) -> void:
	var normal := box(color, radius, padding, bottom)
	var hover := box(color.darkened(0.05), radius, padding, bottom)
	if bottom == 3:  # a floating pill rather than a key: it casts a shadow
		shadowed(normal)
		shadowed(hover)
	node.add_theme_stylebox_override("normal", normal)
	node.add_theme_stylebox_override("hover", hover)
	node.add_theme_stylebox_override("pressed", box(color.darkened(0.12), radius, padding, bottom))
	node.add_theme_stylebox_override("disabled", normal)
