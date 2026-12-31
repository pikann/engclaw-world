## The spell book (B). Its first chapter is the fish book: what has been caught, and each fish's
## sentences to hear and to practise. Transform and idiom spells join it later. (Approved for ENGC-360;
## sizes are the design's, on a 1280 × 800 screen.)
class_name SpellBook
extends CanvasLayer

signal closed

const SIZE := Vector2(940, 622)
const PURPLE := Color("6f4fb4")
const PALE := Color("cabfe6")
const CARD := Color("f6ead2")
const EDGE := Color("e3cfa6")

var inventory: Inventory
var api: LocalApi
var picked := ""     # the fish on the right page
var line := 0        # which of its sentences the keys act on
var tried := {}      # the last practice: {"line", "passed", "score", "heard"}
var error := ""
var recorder: Recorder
var _mouse := false  # a talk button is held down
var _turn := 0       # for speech that arrives late
var _player := AudioStreamPlayer.new()
var _left := VBoxContainer.new()
var _right := VBoxContainer.new()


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
	var column := VBoxContainer.new()
	column.position = Vector2(SIZE.x - 14, 100)
	column.add_theme_constant_override("separation", 12)
	board.add_child(column)
	for entry: Array in [["Fish", ""], ["Transform", "later"], ["Idioms", "later"]]:
		var on: bool = entry[1] == ""
		var mark := PanelContainer.new()
		mark.name = "mark_" + entry[0]
		mark.add_theme_stylebox_override("panel", Style.box(Style.CREAM if on else PALE, 14, Vector3(18, 5, 5)))
		mark.custom_minimum_size = Vector2(140 if on else 128, 0)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.add_child(Style.label(entry[0], 16, Style.INK if on else Style.SOFT))
		if not on:
			words.add_child(Style.label(entry[1], 12, Style.SOFT))
		mark.add_child(words)
		column.add_child(mark)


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
	if not inventory.fish_book.has(picked) or recorder.busy == "listening":
		return
	choose(index)
	_turn += 1
	var turn := _turn
	var spoken := await api.speak(FishRun.fish_of(picked).phrases[index].sentence)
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
	if not inventory.fish_book.has(picked) or recorder.busy != "":
		return
	choose(index)
	_player.stop()
	_clear_try()
	recorder.press(FishRun.fish_of(picked).phrases[line].sentence)


func release() -> void:
	_mouse = false
	await recorder.release()


func _on_scored(_take: String, score: float, heard: String) -> void:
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
		KEY_1, KEY_2, KEY_3, KEY_4:
			viewport.set_input_as_handled()
			choose(key.physical_keycode - KEY_1)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	for box: Control in [_left, _right]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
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
