## The cards of an idiom spell being learned from Ivy: a small one at the side while it is not yet the
## player's, and the card that shows it new, with the strength the game rolled. (Screens approved for
## ENGC-367.) The badge, tag and numbers of a spell are the spell book's and the yard's too.
class_name SpellCard
extends CanvasLayer

signal closed
signal book_asked  # to see the new spell in the spell book

const COLOURS := {"strike": Color("e4572e"), "guard": Color("3d7dd9"), "support": Color("3a9d5d"),
	"tactics": Color("7a52c7")}
const TINTS := {"strike": Color("fbe5dd"), "guard": Color("deeaf9"), "support": Color("dff0ea"),
	"tactics": Color("ece3f8")}
const UNITS := {"strike": "damage", "guard": "shield", "support": "healing", "tactics": "attack lowered"}

var spell: Dictionary  # {"idiom", "meaning", "type"}, and "stat" and "animation" once it is theirs
var learned := false


func _init(of_spell: Dictionary, is_learned: bool) -> void:
	spell = of_spell
	learned = is_learned
	layer = 3 if learned else 1


func _ready() -> void:
	if learned:
		_draw_learned()
	else:
		_draw_offer()


func _draw_offer() -> void:
	var card := PanelContainer.new()
	card.name = "offer"
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 18, Vector3(18, 12, 14))))
	card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_right = -20
	card.offset_left = -280
	card.offset_top = 300
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	card.add_child(column)
	column.add_child(Style.label("New spell, not yet yours", 13, Style.SOFT))
	var name := _wrapped(spell.idiom, 21, Style.INK, 230)
	name.name = "idiom"
	column.add_child(name)
	if spell.get("meaning", "") != "":
		column.add_child(_wrapped(spell.meaning, 13, Style.SOFT, 230))
	column.add_child(tag(spell.type))
	# Telling her the idiom is only the first step, which is easy to miss.
	var next := _wrapped("To keep it, say your own sentence with it.", 14, Style.INK, 230)
	next.name = "next"
	column.add_child(next)


func _draw_learned() -> void:
	var dim := ColorRect.new()  # also keeps clicks away from the talk behind
	dim.color = Color(0.118, 0.102, 0.169, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var card := PanelContainer.new()
	card.name = "card"
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(30, 26, 24))))
	card.custom_minimum_size = Vector2(440, 0)
	middle.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	card.add_child(column)
	column.add_child(badge(spell.type, 104))
	var new := PanelContainer.new()
	var style := Style.box(Style.ORANGE, 20, Vector3(11, 1, 1))
	style.set_border_width_all(0)
	new.add_theme_stylebox_override("panel", style)
	new.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	new.add_child(Style.label("New in your spell book!", 14))
	column.add_child(new)
	var name := LessonScreen._line(spell.idiom, 30, Style.INK)
	name.name = "idiom"
	column.add_child(name)
	var kind := tag(spell.type)
	kind.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(kind)
	column.add_child(LessonScreen._line(spell.meaning, 15, Style.SOFT))
	var strength := PanelContainer.new()
	strength.add_theme_stylebox_override("panel", Style.box(TINTS[spell.type], 14, Vector3(12, 6, 8)))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	var value := LessonScreen._line(number(spell.type, spell.stat), 46, Style.INK)
	value.name = "stat"
	words.add_child(value)
	words.add_child(LessonScreen._line(UNITS[spell.type], 15, Style.INK))
	strength.add_child(words)
	column.add_child(strength)
	column.add_child(LessonScreen._line("%s · say it well to give all %s"
		% [String(spell.animation).capitalize(), number(spell.type, spell.stat)], 13, Style.SOFT))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	row.add_child(LessonScreen._button("done", "Done", "Esc", func() -> void: closed.emit()))
	row.add_child(LessonScreen._button("book", "Open spell book", "B", func() -> void: book_asked.emit(), Style.TEAL))


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not learned or key == null or not key.pressed or key.echo:
		return
	var viewport := get_viewport()  # closing takes the card off the tree
	if key.physical_keycode == KEY_ESCAPE:
		viewport.set_input_as_handled()
		closed.emit()
	elif key.physical_keycode == KEY_B:
		viewport.set_input_as_handled()
		book_asked.emit()


## A spell's stat as a number: "342", or "−34%" for what lowers an attack.
static func number(type: String, value: int) -> String:
	return "−%d%%" % value if type == "tactics" else str(value)


## The round mark of a type.
static func badge(type: String, across: float) -> Control:
	var node := Badge.new()
	node.type = type
	node.custom_minimum_size = Vector2(across, across)
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return node


## The name of a type, in its colour.
static func tag(type: String) -> Control:
	var node := PanelContainer.new()
	var style := Style.box(COLOURS[type], 20, Vector3(11, 1, 1))
	style.set_border_width_all(0)
	node.add_theme_stylebox_override("panel", style)
	node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	node.add_child(Style.label(Idioms.type_of(type).name, 13, Color.WHITE))
	return node


static func _wrapped(text: String, size: int, colour: Color, wide: float) -> Label:
	var label := Style.label(text, size, colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(wide, 0)
	return label


## A circle in the type's colour with its sign, drawn, so that no font has to have it: crossed blades, a
## shield, a cross, a diamond.
class Badge extends Control:
	var type := "strike"

	func _draw() -> void:
		var middle := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(middle, r, Style.INK, true, -1.0, true)
		draw_circle(middle, r - maxf(1.5, r * 0.06), SpellCard.COLOURS[type], true, -1.0, true)
		var u := r * 0.5
		var wide := maxf(2.0, r * 0.17)
		match type:
			"strike":
				for side: float in [-1.0, 1.0]:
					var way := Vector2(side, -1.0).normalized()
					draw_line(middle - way * u, middle + way * u * 1.1, Color.WHITE, wide, true)
					var guard := middle - way * u * 0.45
					draw_line(guard - way.orthogonal() * u * 0.35, guard + way.orthogonal() * u * 0.35, Color.WHITE,
						wide * 0.7, true)
			"guard":
				draw_colored_polygon(PackedVector2Array([middle + Vector2(-u * 0.85, -u * 0.85), middle + Vector2(0, -u * 1.1),
					middle + Vector2(u * 0.85, -u * 0.85), middle + Vector2(u * 0.75, u * 0.2), middle + Vector2(0, u * 1.05),
					middle + Vector2(-u * 0.75, u * 0.2)]), Color.WHITE)
			"support":
				draw_rect(Rect2(middle - Vector2(u * 0.33, u), Vector2(u * 0.66, u * 2.0)), Color.WHITE)
				draw_rect(Rect2(middle - Vector2(u, u * 0.33), Vector2(u * 2.0, u * 0.66)), Color.WHITE)
			"tactics":
				draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -u * 1.1), middle + Vector2(u * 1.1, 0),
					middle + Vector2(0, u * 1.1), middle + Vector2(-u * 1.1, 0)]), Color.WHITE)
				draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -u * 0.45), middle + Vector2(u * 0.45, 0),
					middle + Vector2(0, u * 0.45), middle + Vector2(-u * 0.45, 0)]), SpellCard.COLOURS[type])
