## The spell book (B). Its first chapter is the fish book: what has been caught, and each fish's
## sentences to hear and to practise. The Idioms chapter has the spells registered with Ivy. Transform
## joins it later. (Approved for ENGC-360 and 367; sizes are the design's, on a 1280 × 800 screen.)
class_name SpellBook
extends CanvasLayer

signal closed

const SIZE := Vector2(940, 622)
const PURPLE := Color("6f4fb4")
const PALE := Color("cabfe6")
const CARD := Color("f6ead2")
const EDGE := Color("e3cfa6")
const HOW := ["1. Tell Ivy an idiom.", "2. Use it in your own sentence.", "3. Ivy gives it a type. Its strength is rolled once.",
	"4. Say it well to cast it at full strength."]

var inventory: Inventory
var api: LocalApi
var picked := ""     # the fish on the right page
var line := 0        # which of its sentences the keys act on
var tried := {}      # the last practice: {"line", "passed", "score", "heard"}
var error := ""
var chapter := "Fish"   # or "Idioms"
var spell := ""         # the key of the idiom spell on the right page
var recorder: Recorder
var _mouse := false  # a talk button is held down
var _turn := 0       # for speech that arrives late
var _player := AudioStreamPlayer.new()
var _left := VBoxContainer.new()
var _right := VBoxContainer.new()
var _marks := VBoxContainer.new()


func _init(with_inventory: Inventory, with_api: LocalApi) -> void:
	inventory = with_inventory
	api = with_api


## The fish in the book's order: the rare ones last.
static func pages() -> Array:
	var all: Array = FishRun.data().fish
	return all.filter(func(f: Dictionary) -> bool: return not f.get("rare", false)) \
		+ all.filter(func(f: Dictionary) -> bool: return f.get("rare", false))


func _ready() -> void:
	add_child(_player)
	recorder = Recorder.new(api)
	recorder.changed.connect(_draw)
	recorder.scored.connect(_on_scored)
	recorder.failed.connect(_on_failed)
	add_child(recorder)
	var dim := ColorRect.new()  # also keeps clicks and the wheel away from the town
	dim.color = Color(0.125, 0.086, 0.204, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var board := Control.new()
	board.set_anchors_preset(Control.PRESET_CENTER_TOP)
	board.offset_left = -SIZE.x / 2 - 20  # room for the bookmarks
	board.offset_right = SIZE.x / 2 - 20
	board.offset_top = 44
	board.offset_bottom = 44 + SIZE.y
	add_child(board)
	_bookmarks(board)
	var cover := Panel.new()
	cover.add_theme_stylebox_override("panel", Style.shadowed(Style.box(PURPLE, 30, Vector3.ZERO)))
	cover.size = SIZE
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(cover)
	board.add_child(BagScreen._picture("res://assets/ui/taskbar/spells.png", Vector2(22, -28), Vector2(72, 72)))
	var title := Style.label("Spell book", 30, Style.CREAM)
	title.add_theme_color_override("font_outline_color", Style.INK)
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(100, -14)
	board.add_child(title)
	var close := Style.button([Style.label("Close", 16), Style.key("Esc")], Style.CREAM)
	close.name = "close"
	close.pressed.connect(func() -> void: closed.emit())
	BagScreen._at_right(close, board, SIZE.x - 22, 12)
	_leaf(board, _left, Rect2(22, 68, 446, SIZE.y - 88))
	_leaf(board, _right, Rect2(468, 68, SIZE.x - 490, SIZE.y - 88))
	var caught: Array = pages().filter(func(f: Dictionary) -> bool: return inventory.fish_book.has(f.id))
	pick((caught[0] if not caught.is_empty() else pages()[0]).id)


func _leaf(board: Control, content: VBoxContainer, rect: Rect2) -> void:
	var leaf := PanelContainer.new()
	leaf.add_theme_stylebox_override("panel", Style.box(Style.CREAM, 14, Vector3(14, 9, 9)))
	leaf.position = rect.position
	leaf.size = rect.size
	content.add_theme_constant_override("separation", 10)
	leaf.add_child(content)
	board.add_child(leaf)


## The chapters' tabs, down the right edge.
func _bookmarks(board: Control) -> void:
	_marks.position = Vector2(SIZE.x - 14, 100)
	_marks.add_theme_constant_override("separation", 12)
	board.add_child(_marks)
	_draw_marks()


func _draw_marks() -> void:
	for child in _marks.get_children():
		_marks.remove_child(child)
		child.queue_free()
	for entry: Array in [["Fish", ""], ["Transform", "later"], ["Idioms", ""]]:
		var name: String = entry[0]
		var on := name == chapter
		var mark := Button.new()
		mark.name = "mark_" + name
		mark.focus_mode = Control.FOCUS_NONE
		var style := Style.box(Style.CREAM if on else PALE, 14, Vector3(18, 5, 5))
		for state in ["normal", "hover", "pressed"]:
			mark.add_theme_stylebox_override(state, style)
		mark.custom_minimum_size = Vector2(140 if on else 128, 34 if entry[1] == "" else 48)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.set_anchors_preset(Control.PRESET_FULL_RECT)
		words.offset_left = 18
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(Style.label(name, 16, Style.INK if on else Style.SOFT))
		if entry[1] != "":
			words.add_child(Style.label(entry[1], 12, Style.SOFT))
		mark.add_child(words)
		if entry[1] == "":
			mark.pressed.connect(func() -> void: turn_to.call_deferred(name))  # these tabs are drawn again
		_marks.add_child(mark)


## Opens another chapter.
func turn_to(name: String) -> void:
	if name == chapter:
		return
	recorder.drop()
	_player.stop()
	chapter = name
	_clear_try()
	if chapter == "Idioms" and inventory.spell(spell).is_empty() and not inventory.spells.is_empty():
		spell = Idioms.key_of(inventory.spells[0].idiom)
	_draw_marks()
	_draw()


func pick_spell(key: String) -> void:
	recorder.drop()
	spell = key
	_clear_try()
	_draw()


func pick(id: String) -> void:
	recorder.drop()
	picked = id
	line = 0
	_clear_try()
	_draw()


func choose(index: int) -> void:
	if index < 0 or index >= FishRun.fish_of(picked).phrases.size() or recorder.busy != "" or index == line:
		return
	line = index
	_clear_try()
	_draw()


func _clear_try() -> void:
	tried = {}
	error = ""
	_turn += 1


func play(index := line) -> void:
	var idiom := chapter == "Idioms"
	var nothing := inventory.spell(spell).is_empty() if idiom else not inventory.fish_book.has(picked)
	if nothing or recorder.busy == "listening":
		return
	if not idiom:
		choose(index)
	_turn += 1
	var turn := _turn
	var spoken := await api.speak(inventory.spell(spell).idiom if idiom else FishRun.fish_of(picked).phrases[index].sentence)
	if turn != _turn:
		return
	if not spoken.ok:
		error = Conversation.explain(spoken.error)
		_draw()
		return
	_player.stream = spoken.stream
	_player.play()


## Practises a sentence: nothing is won or lost by it.
func press(index := line) -> void:
	var idiom := chapter == "Idioms"
	var nothing := inventory.spell(spell).is_empty() if idiom else not inventory.fish_book.has(picked)
	if nothing or recorder.busy != "":
		return
	if not idiom:
		choose(index)
	_player.stop()
	_clear_try()
	recorder.press(inventory.spell(spell).idiom if idiom else FishRun.fish_of(picked).phrases[line].sentence)


func release() -> void:
	_mouse = false
	await recorder.release()


func _on_scored(_take: String, score: float, heard: String) -> void:
	if chapter == "Idioms":
		tried = {"score": int(score), "heard": heard}
		_draw()
		return
	var run := FishRun.new(picked)
	run.step = line
	tried = {"line": line, "passed": run.attempt(score, heard), "score": int(score), "heard": heard}
	_draw()


func _on_failed(code: String, _take: String) -> void:
	error = Conversation.explain(code)
	_draw()


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and _mouse and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		release()  # the button may have been drawn again since it went down
		return
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	if key.physical_keycode == KEY_V:
		get_viewport().set_input_as_handled()
		if key.pressed:
			press()
		else:
			release()
		return
	if not key.pressed:
		return
	var viewport := get_viewport()  # closing takes the screen off the tree
	match key.physical_keycode:
		KEY_ESCAPE:
			viewport.set_input_as_handled()
			closed.emit()
		KEY_R:
			viewport.set_input_as_handled()
			play()
		KEY_1, KEY_2, KEY_3, KEY_4 when chapter == "Fish":
			viewport.set_input_as_handled()
			choose(key.physical_keycode - KEY_1)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	for box: Control in [_left, _right]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if chapter == "Idioms":
		_draw_spells()
		_draw_spell()
		return
	_draw_catches()
	_draw_fish()


func _draw_catches() -> void:
	var head := HBoxContainer.new()
	var title := Style.label("Your catches", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var count := Style.label("%d of %d" % [inventory.fish_book.size(), pages().size()], 17, Style.TEAL)
	count.name = "count"
	head.add_child(count)
	_left.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	_left.add_child(grid)
	for fish: Dictionary in pages():
		grid.add_child(_card(fish))


func _card(fish: Dictionary) -> Button:
	var seen := inventory.fish_book.has(fish.id)
	var on: bool = fish.id == picked
	var card := Button.new()
	card.name = "fish_" + fish.id
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(130, 144)
	var style := Style.box(Color("dff0ea") if on else CARD, 16, Vector3.ZERO)
	style.border_color = Style.TEAL if on else EDGE
	for state in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(state, style)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var art := LessonScreen.picture(Inventory.picture(fish.id), 84)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not seen:
		art.modulate = Color(0, 0, 0, 0.2)
	column.add_child(art)
	var name := Style.label(fish.name if seen else "???", 13)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name)
	var stars := Style.label("★".repeat(int(inventory.fish_book[fish.id].stars)) if seen else " ", 14, Style.ORANGE)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(stars)
	card.pressed.connect(func() -> void: pick.call_deferred(fish.id))
	return card


func _draw_fish() -> void:
	var fish := FishRun.fish_of(picked)
	var seen := inventory.fish_book.has(picked)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_right.add_child(head)
	var art := LessonScreen.picture(Inventory.picture(picked), 88)
	if not seen:
		art.modulate = Color(0, 0, 0, 0.2)
	head.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	var name := Style.label(fish.name if seen else "???", 23)
	name.name = "name"
	words.add_child(name)
	var entry: Dictionary = inventory.fish_book.get(picked, {})
	words.add_child(Style.label("%s · caught %s · best %s" % [fish.situation,
		"once" if int(entry.count) == 1 else "%d times" % int(entry.count), "★".repeat(int(entry.stars))] if seen
		else "Not caught yet", 13, Style.SOFT))
	head.add_child(words)
	if not seen:
		var where := LessonScreen._line("It can bite at any place, now and then." if fish.get("rare", false)
			else "Try %s." % _place_of(fish.name), 16, Style.SOFT)
		where.name = "where"
		_right.add_child(where)
		return
	for i in fish.phrases.size():
		_right.add_child(_row(i, fish.phrases[i]))
	if error != "":
		var note := LessonScreen._line(error, 14, Style.RED)
		note.name = "error"
		_right.add_child(note)
	_right.add_child(LessonScreen._line("Listening… release to send" if recorder.busy == "listening" else
		"Checking…" if recorder.busy == "scoring" else "▶ hear it (R) · hold the microphone (V) to practise, nothing to lose",
		13, Style.SOFT))


## The name of the place where a fish lives.
func _place_of(fish_name: String) -> String:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WaterfallArea.LAYOUT))
	for spot: Dictionary in layout.spots:
		if spot.fish == fish_name:
			return spot.name
	return "the waterfall"


func _row(index: int, phrase: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "line%d" % index
	var style := Style.box(CARD, 14, Vector3(8, 1, 2))
	style.set_border_width_all(2)
	style.border_color = Style.TEAL if index == line else CARD
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(FishingScreen.sentence(phrase, 18, Style.TEAL, Style.INK, false))
	var meaning := Style.label("%s · %s" % [phrase.verb, phrase.meaning], 12, Style.SOFT)
	meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meaning.custom_minimum_size = Vector2(270, 0)
	words.add_child(meaning)
	if not tried.is_empty() and tried.line == index:
		var result := Style.label("%d · %s" % [tried.score, "Well said!" if tried.passed else "I heard: “%s”" % tried.heard],
			13, FishingScreen.GOOD if tried.passed else FishingScreen.BAD)
		result.name = "tried"
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result.custom_minimum_size = Vector2(270, 0)
		words.add_child(result)
	var hear := _round("hear%d" % index, Icon.new(false), Style.CREAM)
	hear.pressed.connect(func() -> void: play.call_deferred(index))
	row.add_child(hear)
	var talk := _round("talk%d" % index, Icon.new(true),
		Style.ORANGE if recorder.busy == "listening" and index == line else Style.CREAM)
	talk.button_down.connect(func() -> void:
		_mouse = true
		press.call_deferred(index))  # this button is drawn again
	row.add_child(talk)
	return panel


static func _round(id: String, icon: Control, colour: Color) -> Button:
	var button := Style.button([icon], colour, 14, Vector3(7, 2, 2), 4)
	button.name = id
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button


# ---------------------------------------------------------------- the Idioms chapter

func _draw_spells() -> void:
	var head := HBoxContainer.new()
	var title := Style.label("Your spells", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if not inventory.spells.is_empty():
		var count := Style.label(str(inventory.spells.size()), 17, Style.TEAL)
		count.name = "count"
		head.add_child(count)
	_left.add_child(head)
	if inventory.spells.is_empty():
		var none := VBoxContainer.new()
		none.size_flags_vertical = Control.SIZE_EXPAND_FILL
		none.alignment = BoxContainer.ALIGNMENT_CENTER
		none.add_theme_constant_override("separation", 8)
		var star := LessonScreen._line("✦", 38, Style.SOFT)
		none.add_child(star)
		var words := LessonScreen._line("No spells yet", 22, Style.INK)
		words.name = "none"
		none.add_child(words)
		none.add_child(LessonScreen._line("Find an English idiom you like and take it to Ivy at the Knights’ Barracks.",
			15, Style.SOFT))
		_left.add_child(none)
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	_left.add_child(scroll)
	for i in inventory.spells.size():
		rows.add_child(_spell_row(i, inventory.spells[i]))


func _spell_row(index: int, one: Dictionary) -> Button:
	var key := Idioms.key_of(one.idiom)
	var on := key == spell
	var row := Button.new()
	row.name = "spell%d" % index
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 52)
	var style := Style.box(Color("dff0ea") if on else CARD, 14, Vector3.ZERO)
	style.border_color = Style.TEAL if on else EDGE
	for state in ["normal", "hover", "pressed"]:
		row.add_theme_stylebox_override(state, style)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 10
	line.offset_right = -14
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var mark := SpellCard.badge(one.type, 32)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(mark)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", -2)
	var name := Style.label(one.idiom, 16)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(name)
	words.add_child(Style.label(Idioms.type_of(one.type).name, 12, Style.SOFT))
	line.add_child(words)
	var value := Style.label(SpellCard.number(one.type, one.stat), 19)
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(value)
	row.pressed.connect(func() -> void: pick_spell.call_deferred(key))
	return row


## The spell on the right page, to hear and to practise; or how one is come by.
func _draw_spell() -> void:
	var one := inventory.spell(spell)
	if one.is_empty():
		_right.add_child(Style.label("How it works", 18))
		for step: String in HOW:
			var box := PanelContainer.new()
			box.add_theme_stylebox_override("panel", Style.box(CARD, 12, Vector3(12, 6, 6)))
			var words := Style.label(step, 15)
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.custom_minimum_size = Vector2(380, 0)
			box.add_child(words)
			_right.add_child(box)
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_right.add_child(head)
	head.add_child(SpellCard.badge(one.type, 60))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 3)
	var name := SpellCard._wrapped(one.idiom, 23, Style.INK, 300)
	name.name = "name"
	words.add_child(name)
	words.add_child(SpellCard.tag(one.type))
	head.add_child(words)
	var meaning := SpellCard._wrapped(one.meaning, 15, Style.SOFT, 380)
	_right.add_child(meaning)
	var strength := PanelContainer.new()
	strength.add_theme_stylebox_override("panel", Style.box(SpellCard.TINTS[one.type], 14, Vector3(12, 4, 6)))
	var amount := HBoxContainer.new()
	amount.add_theme_constant_override("separation", 8)
	var value := Style.label(SpellCard.number(one.type, one.stat), 32)
	value.name = "stat"
	amount.add_child(value)
	var unit := Style.label(SpellCard.UNITS[one.type], 15)
	unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	amount.add_child(unit)
	strength.add_child(amount)
	_right.add_child(strength)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var line_box := PanelContainer.new()
	line_box.add_theme_stylebox_override("panel", Style.box(CARD, 14, Vector3(12, 2, 3)))
	var say := Style.label(one.idiom, 17)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.clip_text = true
	say.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(say)
	var hear := _round("hear", Icon.new(false), Style.CREAM)
	hear.pressed.connect(func() -> void: play.call_deferred())
	row.add_child(hear)
	var talk := _round("talk", Icon.new(true), Style.ORANGE if recorder.busy == "listening" else Style.CREAM)
	talk.button_down.connect(func() -> void:
		_mouse = true
		press.call_deferred())  # this button is drawn again
	row.add_child(talk)
	line_box.add_child(row)
	_right.add_child(line_box)
	if not tried.is_empty():
		var given := SpellCard.number(one.type, Idioms.power(one.idiom, one.stat, tried.score, tried.heard))
		var passed: bool = tried.score >= int(Idioms.rules().pass_score) and FishRun.missing(one.idiom, tried.heard).is_empty()
		var result := SpellCard._wrapped("%d · Well said! That would give all %s." % [tried.score, given] if passed
			else "%d · I heard: “%s”. That would %s %s." % [tried.score, tried.heard,
			"fizzle at" if Idioms.fizzled(tried.score) else "give", given], 14,
			FishingScreen.GOOD if passed else FishingScreen.BAD, 380)
		result.name = "tried"
		_right.add_child(result)
	if error != "":
		var note := LessonScreen._line(error, 14, Style.RED)
		note.name = "error"
		_right.add_child(note)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(gap)
	_right.add_child(SpellCard._wrapped("Listening… release to send" if recorder.busy == "listening" else
		"Checking…" if recorder.busy == "scoring" else
		"Practise here as often as you like (R to hear, hold V to say). Cast in the barracks yard: Strike and Tactics on the dummies, Guard and Support on yourself.",
		13, Style.SOFT, 380))


## A play arrow or a microphone, drawn, so that no font has to have them.
class Icon extends Control:
	var mic := false

	func _init(microphone: bool) -> void:
		mic = microphone
		custom_minimum_size = Vector2(20, 22)

	func _draw() -> void:
		if not mic:
			draw_colored_polygon(PackedVector2Array([Vector2(4, 3), Vector2(18, 11), Vector2(4, 19)]), Style.INK)
			return
		draw_line(Vector2(10, 5), Vector2(10, 10), Style.INK, 8.0)
		draw_circle(Vector2(10, 5), 4.0, Style.INK)
		draw_circle(Vector2(10, 10), 4.0, Style.INK)
		draw_arc(Vector2(10, 10), 7.5, 0.0, PI, 16, Style.INK, 2.0, true)
		draw_line(Vector2(10, 17), Vector2(10, 21), Style.INK, 2.0)
		draw_line(Vector2(6, 21), Vector2(14, 21), Style.INK, 2.0)
