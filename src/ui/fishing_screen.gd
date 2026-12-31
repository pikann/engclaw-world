## Fishing at one place: the sentence for each step is said with push to talk, low on the screen so the
## line and the water stay in sight, and the fourth lands the fish. (Screens approved for ENGC-360.)
class_name FishingScreen
extends CanvasLayer

signal closed

const GOOD := Color("3a9d5d")
const BAD := Color("c0392b")
const DONE := Color("dff0ea")
const SIZES := ["Small", "Medium", "Large"]  # by stars

var inventory: Inventory
var api: LocalApi
var place := ""      # the name of the place's own fish
var run: FishRun
var known := false   # caught before this cast, so the phrasal verb is left out of its sentence
var caught := {}     # what Inventory.catch_fish gave, once it has
var showing := false # the caught fish is on show
var last := {}       # the last try: {"passed", "score", "heard", "step"}
var take := ""       # its recording, to be heard again
var error := ""
var recorder: Recorder
var _mouse := false  # the talk button is held down
var _turn := 0       # for speech that arrives late
var _player := AudioStreamPlayer.new()
var _dim := ColorRect.new()
var _holder := MarginContainer.new()


func _init(with_inventory: Inventory, with_api: LocalApi, fish_of_place: String) -> void:
	inventory = with_inventory
	api = with_api
	place = fish_of_place


func _ready() -> void:
	layer = 2
	add_child(_player)
	recorder = Recorder.new(api)
	recorder.changed.connect(_draw)
	recorder.scored.connect(_on_scored)
	recorder.failed.connect(_on_failed)
	add_child(recorder)
	_dim.color = Color(0.118, 0.102, 0.169, 0.5)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_theme_constant_override("margin_bottom", 26)
	add_child(_holder)
	cast()


## Throws the line out again: something else bites.
func cast(id := "") -> void:
	recorder.drop()
	run = FishRun.new(id if id != "" else FishRun.bite(place))
	known = inventory.fish_book.has(run.fish.id)
	caught = {}
	showing = false
	_clear_try()
	_draw()


func _clear_try() -> void:
	last = {}
	take = ""
	error = ""
	_turn += 1


## A passed sentence waits to be read before the next one.
func waiting() -> bool:
	return not last.is_empty() and last.passed


func press() -> void:
	if showing or waiting() or run.landed() or recorder.busy != "":
		return
	_player.stop()
	_clear_try()
	recorder.press(run.phrase().sentence)


func release() -> void:
	_mouse = false
	await recorder.release()


func _on_scored(id: String, score: float, heard: String) -> void:
	var step := run.step
	var passed := run.attempt(score, heard)
	take = id
	last = {"passed": passed, "score": int(score), "heard": heard, "step": step}
	if run.landed():
		caught = inventory.catch_fish(run)  # at once: leaving now keeps it
	_draw()


func _on_failed(code: String, id: String) -> void:
	error = Conversation.explain(code)
	take = id
	_draw()


func advance() -> void:
	if not waiting():
		return
	showing = run.landed()
	_clear_try()
	_draw()


## The sentence on the screen: the one just tried, or else the next.
func _shown() -> Dictionary:
	return run.fish.phrases[last.step] if not last.is_empty() else run.phrase()


func play() -> void:
	if showing or recorder.busy == "listening":
		return
	_turn += 1
	var turn := _turn
	var spoken := await api.speak(_shown().sentence)
	if turn != _turn:
		return
	if not spoken.ok:
		error = Conversation.explain(spoken.error)
		_draw()
		return
	_player.stream = spoken.stream
	_player.play()


func play_mine() -> void:
	if take == "" or recorder.busy != "":
		return
	_turn += 1
	var turn := _turn
	var mine := await api.take_audio(take)
	if turn != _turn:
		return
	if not mine.ok:
		error = Conversation.explain(mine.error)
		_draw()
		return
	_player.stream = mine.stream
	_player.play()


func close() -> void:
	_turn += 1
	recorder.drop()
	closed.emit()


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and _mouse and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		release()  # the button may have been drawn again since it went down
		return
	var key := event as InputEventKey
	if key == null:
		return
	var viewport := get_viewport()  # closing takes the screen off the tree
	viewport.set_input_as_handled()  # nothing behind hears the keys
	if key.echo:
		return
	if key.physical_keycode == KEY_V:
		if key.pressed:
			press()
		else:
			release()
		return
	if not key.pressed:
		return
	match key.physical_keycode:
		KEY_ESCAPE:
			close()
		KEY_ENTER, KEY_KP_ENTER:
			if showing:
				cast()
			else:
				advance()
		KEY_R:
			play()
		KEY_P:
			play_mine()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	_dim.visible = showing
	var card := PanelContainer.new()
	card.name = "card"
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(18, 14, 16))))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER if showing else Control.SIZE_SHRINK_END
	card.custom_minimum_size = Vector2(440 if showing else 760, 0)
	_holder.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	if showing:
		_draw_caught(column)
		return
	_draw_head(column)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	if last.is_empty():
		_draw_phrase(column)
	else:
		_draw_result(column)
	if error != "":
		var note := LessonScreen._line(error, 15, Style.RED)
		note.name = "error"
		column.add_child(note)
	column.add_child(foot)
	_draw_foot(foot)


func _draw_head(into: Control) -> void:
	var revealed := known or run.step > 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	into.add_child(row)
	var art := LessonScreen.picture(Inventory.picture(run.fish.id), 58)
	if not revealed:
		art.modulate = Color(0, 0, 0, 0.4)  # only its shadow
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	var title := Style.label(run.fish.name if revealed else "Something’s biting…", 21)
	title.name = "title"
	words.add_child(title)
	words.add_child(Style.label(run.fish.situation if revealed else "A shadow is near your float", 13, Style.SOFT))
	row.add_child(words)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 6)
	steps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in FishRun.STEPS.size():
		var done: bool = i < run.step
		var step := PanelContainer.new()
		step.add_theme_stylebox_override("panel", Style.box(Style.ORANGE if i == run.step else DONE if done else Style.CREAM,
			12, Vector3(8, 1, 1)))
		step.add_child(Style.label("✓ " + FishRun.STEPS[i] if done else "%d %s" % [i + 1, FishRun.STEPS[i]], 13,
			Style.INK if i == run.step else Style.TEAL if done else Style.SOFT))
		steps.add_child(step)
	row.add_child(steps)
	var shut := LessonScreen._button("close", "Done" if run.landed() else "Let it go", "Esc", close)
	shut.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(shut)


## The phrasal verb and what it means, beside its sentence.
func _draw_phrase(into: Control) -> void:
	var phrase := run.phrase()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	into.add_child(row)
	var box := PanelContainer.new()
	var style := Style.box(DONE, 16, Vector3(15, 3, 3))
	style.set_border_width_all(0)
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	var verb := Style.label(phrase.verb, 28)
	verb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(verb)
	var meaning := Style.label(phrase.meaning, 13, Style.SOFT)
	meaning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(meaning)
	box.add_child(words)
	row.add_child(box)
	var line := sentence(phrase, 28, Style.TEAL, Style.INK, known)
	line.name = "sentence"
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	if known:
		into.add_child(LessonScreen._line("You have caught this fish before: say the sentence from memory, or press R to hear it.",
			14, Style.SOFT))


func _draw_result(into: Control) -> void:
	var phrase := _shown()
	var passed: bool = last.passed
	var row := HBoxContainer.new()
	row.name = "result"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	into.add_child(row)
	row.add_child(ScoreRing.new(last.score, GOOD if passed else Style.ORANGE, 92.0))
	var text := VBoxContainer.new()
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 3)
	row.add_child(text)
	var line := sentence(phrase, 28, GOOD if passed else BAD, GOOD if passed else Style.INK, false)
	line.name = "sentence"
	text.add_child(line)
	var note := ""
	if passed:
		note = ["The hook is in the water.", "It’s on the hook!", "The fish is close. One more!", "You landed it!"][last.step]
	else:
		var missed := FishRun.missing(phrase.sentence, last.heard)
		var heard := Style.label("I heard: “%s”%s" % [last.heard,
			"" if missed.is_empty() else " — say “%s” too." % " ".join(missed)], 16)
		heard.name = "heard"
		heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heard.custom_minimum_size = Vector2(520, 0)
		text.add_child(heard)
		note = "Still on the line. Say it a bit more clearly." if missed.is_empty() else "Still on the line. Try again."
	var under := Style.label(note, 15, Style.SOFT)
	under.name = "note"
	text.add_child(under)


func _draw_foot(foot: Control) -> void:
	if not waiting():
		foot.add_child(LessonScreen._button("hear", "Hear it", "R", play))
	if take != "":
		foot.add_child(LessonScreen._button("mine", "Play mine", "P", play_mine))
	foot.add_child(LessonScreen._gap())
	if waiting():
		foot.add_child(LessonScreen._button("next", "Next", "Enter", advance, Style.TEAL))
		return
	var again := "to try again" if not last.is_empty() else "to " + String(FishRun.STEPS[run.step]).to_lower()
	var words: Array[Control] = [Style.label("Listening… release to send" if recorder.busy == "listening" else
		"Checking…" if recorder.busy == "scoring" else "Hold", 16)]
	if recorder.busy == "":
		words.append(Style.key("V"))
		words.append(Style.label(again, 16))
	var talk := Style.button(words, Style.ORANGE if recorder.busy == "listening" else Style.CREAM, 30)
	talk.name = "talk"
	talk.button_down.connect(func() -> void:
		_mouse = true
		press.call_deferred())  # this button is drawn again
	foot.add_child(talk)


func _draw_caught(into: Control) -> void:
	into.name = "caught"
	into.add_theme_constant_override("separation", 8)
	var art := LessonScreen.picture(Inventory.picture(run.fish.id), 170)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	into.add_child(art)
	if caught.first:
		var new := PanelContainer.new()
		var style := Style.box(Style.ORANGE, 20, Vector3(11, 0, 0))
		style.set_border_width_all(0)
		new.add_theme_stylebox_override("panel", style)
		new.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		new.add_child(Style.label("New in your fish book!", 15))
		into.add_child(new)
	var name := LessonScreen._line(run.fish.name, 30, Style.INK)
	name.name = "name"
	into.add_child(name)
	var stars := HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		stars.add_child(Style.label("★", 40, Style.ORANGE if i < int(caught.stars) else Color("d9d0c2")))
	into.add_child(stars)
	into.add_child(LessonScreen._line("%s · average %d" % [SIZES[int(caught.stars) - 1], roundi(caught.avg_score)], 15,
		Style.SOFT))
	var got := PanelContainer.new()
	got.add_theme_stylebox_override("panel", Style.box(DONE, 30, Vector3(19, 2, 2)))
	got.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	got.add_child(Style.label("+1 in your bag", 20))
	into.add_child(got)
	var verbs := GridContainer.new()
	verbs.columns = 2
	verbs.add_theme_constant_override("h_separation", 24)
	verbs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for phrase: Dictionary in run.fish.phrases:
		var one := VBoxContainer.new()
		one.add_theme_constant_override("separation", 0)
		one.add_child(Style.label(phrase.verb, 16))
		var meaning := Style.label(phrase.meaning, 13, Style.SOFT)
		meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meaning.custom_minimum_size = Vector2(180, 0)
		one.add_child(meaning)
		verbs.add_child(one)
	into.add_child(verbs)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	into.add_child(row)
	row.add_child(LessonScreen._button("done", "Done", "Esc", close))
	row.add_child(LessonScreen._button("again", "Cast again", "Enter", cast, Style.TEAL))


## A phrase's sentence word by word, its phrasal verb in `verb_colour` and the rest in `colour`; with
## `blank`, a line stands where each word of the verb goes.
static func sentence(phrase: Dictionary, size: int, verb_colour: Color, colour: Color, blank: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(size * 0.3))
	var words: PackedStringArray = String(phrase.sentence).split(" ", false)
	var verb := FishRun.verb_at(phrase)
	for i in words.size():
		if not verb.has(i):
			row.add_child(Style.label(words[i], size, colour))
		elif blank:
			var gap := ColorRect.new()
			gap.name = "gap%d" % verb.find(i)
			gap.color = verb_colour
			gap.custom_minimum_size = Vector2(FishRun.words(words[i])[0].length() * size * 0.55, 5)
			gap.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(gap)
		else:
			row.add_child(Style.label(words[i], size, verb_colour))
	return row
