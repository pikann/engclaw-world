## Growing the plant in one plot by speaking: meet the sound, hear which word it was, say each word,
## then the sentence, and harvest. The rules are SoundRun's; how far it has got is saved on the plot
## after every step, so the screen can be closed at any time. (Screens approved for ENGC-364.)
class_name LessonScreen
extends CanvasLayer

signal closed
signal grew                  # the plant on the plot changed
signal plant_again(seed_id: String)

const ROOM := "yard"
const STEPS := ["Listen", "Words", "Sentence", "Harvest"]
const DONE := Color("dff0ea")
const GOOD := Color("3a9d5d")
const BAD := Color("c0392b")
const ANSWERED := 0.9        # seconds the answered pair stays, showing which it was

var inventory: Inventory
var api: LocalApi
var index := 0               # which piece of the yard the plot is
var run: SoundRun
var harvested := {}          # what the harvest gave, once it has
var busy := ""               # "", "listening" or "scoring"
var last := {}               # the last recording of this line: {"verdict", "score", "check", "heard", "mistakes"}
var take := ""               # that recording, to be heard again
var error := ""              # words for what went wrong
var picked := -1             # the listening choice just made
var panel := MouthPanel.new()
var _panel_line := ""        # what the panel was last given
var _panel_hidden := false
var _recording := ""
var _held := false
var _turn := 0               # moves on when the screen changes, so that late answers are dropped
var _player := AudioStreamPlayer.new()
var _card: PanelContainer
var _top := VBoxContainer.new()
var _foot := HBoxContainer.new()
var _head := VBoxContainer.new()


func _init(with_inventory: Inventory, with_api: LocalApi, plot: int) -> void:
	inventory = with_inventory
	api = with_api
	index = plot
	var crop: Dictionary = inventory.rooms[ROOM][index].crop
	run = SoundRun.from_dict(crop.sound, crop.run)


func _ready() -> void:
	layer = 2
	add_child(_player)
	var dim := ColorRect.new()
	dim.color = Color(0.118, 0.102, 0.169, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(20, 14, 16))))
	# It keeps the card in the middle and as big as what is on it, however that changes.
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_card.add_child(column)
	for part: Control in [_head, _top, panel, _foot]:
		column.add_child(part)
	_head.add_theme_constant_override("separation", 12)
	_top.add_theme_constant_override("separation", 12)
	_foot.add_theme_constant_override("separation", 10)
	panel.hide_asked.connect(toggle_panel)
	api.event.connect(_on_event)
	# A lesson closed just after a line passed, or before its harvest, carries on from there.
	if run.line_done():
		run.advance()
		_keep()
	if run.stage == "done":
		_harvest()
	_draw()
	if run.stage == "listen":
		play()


func sound_id() -> String:
	return run.sound.id


## Saves how far the lesson has got, and shows the plant at that.
func _keep() -> void:
	if not harvested.is_empty():
		return
	var before := SoundRun.from_dict(run.sound.id, inventory.rooms[ROOM][index].crop.run).growth()
	inventory.tend(ROOM, index, run)
	if run.growth() != before:
		grew.emit()


func _harvest() -> void:
	inventory.tend(ROOM, index, run)
	harvested = inventory.harvest(ROOM, index)
	grew.emit()


## The line's text and the words with their sounds.
func _line_words() -> Array:
	return SoundRun.data().lines.get(run.line(), [])


## What is played now: the word to tell apart, the line to say, or the sound's example.
func _heard_text() -> String:
	match run.stage:
		"meet": return run.sound.example
		"listen":
			if run.answers.size() < run.rounds.size():
				var round: Dictionary = run.rounds[run.answers.size()]
				return round.words[int(round.answer)]
	return run.line()


func play() -> void:
	var text := _heard_text()
	if text == "" or busy == "listening":
		return
	_turn += 1
	var turn := _turn
	var spoken := await api.speak(text)
	if turn != _turn:
		return
	if not spoken.ok:
		error = Conversation.explain(spoken.error)
		_draw()
		return
	_player.stream = spoken.stream
	_player.play()
	if panel.visible:
		panel.replay(spoken.stream)


func start() -> void:
	if run.stage != "meet":
		return
	run.start()
	_keep()
	_draw()
	if run.stage == "listen":
		play()


func answer(choice: int) -> void:
	if run.stage != "listen" or picked >= 0 or run.answers.size() >= run.rounds.size():
		return
	picked = choice
	_draw()  # shows which of the two it was
	await get_tree().create_timer(ANSWERED).timeout
	if not is_inside_tree():
		return
	run.answer(choice)
	picked = -1
	run.to_say()
	_keep()
	_draw()
	if run.stage == "listen":
		play()


func press() -> void:
	if not run.stage in ["say", "boss"] or run.line_done() or busy != "" or _held:
		return
	_held = true
	_turn += 1
	_player.stop()
	error = ""
	last = {}
	take = ""
	busy = "listening"
	_draw()
	var turn := _turn
	var started := await api.start_take()
	if turn != _turn:
		if started.ok:
			api.stop_take(started.id)
		return
	if not started.ok:
		_fail(started.error)
		return
	_recording = started.id
	if not _held:  # let go while the microphone was opening
		await _finish()


func release() -> void:
	_held = false
	if _recording != "":
		await _finish()


func _finish() -> void:
	var id := _recording
	_recording = ""
	_held = false
	var turn := _turn
	busy = "scoring"
	_draw()
	var stopped := await api.stop_take(id)
	if turn != _turn:
		return
	if not stopped.ok:
		_fail(stopped.error)
		return
	take = id  # there to listen to even when no word was made out: the microphone may be why
	if str(stopped.text).strip_edges() == "":
		_fail("NOTHING_HEARD")
		return
	var result := await api.score(id, run.line(), run.sound.phone)
	if turn != _turn:
		return
	if not result.ok:
		_fail(result.error)
		return
	if not result.has("sound"):
		_fail("OLD_ENGCLAW")
		return
	busy = ""
	var verdict := SoundRun.judge("word" if run.stage == "say" else "sentence", result.score, result.sound)
	last = {"verdict": verdict, "score": int(result.score), "check": result.sound,
		"heard": str(result.get("heard", "")).strip_edges(), "mistakes": result.get("mistakes", [])}
	run.attempt(verdict, result.score)
	_keep()
	_draw()


func _fail(code: String) -> void:
	busy = ""
	_held = false
	error = Conversation.explain(code)
	_draw()


## Engclaw stops a recording itself after a minute.
func _on_event(data: Dictionary) -> void:
	if data.get("type") == "recording" and not data.get("on") and data.get("id") == _recording and _recording != "":
		_finish()


func advance() -> void:
	if not run.line_done():
		return
	run.advance()
	last = {}
	take = ""
	_turn += 1
	if run.stage == "done":
		_harvest()
	else:
		_keep()
	_draw()


func later() -> void:
	if not run.can_skip() or busy != "":
		return
	run.later()
	last = {}
	take = ""
	_turn += 1
	_keep()
	_draw()


## Plays the recording just made, to set against how it should sound.
func play_mine() -> void:
	if take == "" or busy != "":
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


func toggle_panel() -> void:
	var show := not panel.visible
	_panel_hidden = not show
	inventory.set_show_mouth(show)
	_draw()


func close() -> void:
	_turn += 1
	if _recording != "":
		api.stop_take(_recording)
		_recording = ""
	closed.emit()


func _again() -> void:
	plant_again.emit(Farm.seed_of(sound_id()))


func _input(event: InputEvent) -> void:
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
			if not harvested.is_empty():
				if inventory.how_many(Farm.seed_of(sound_id())) > 0:
					_again()
			elif run.stage == "meet":
				start()
			else:
				advance()
		KEY_R:
			play()
		KEY_P:
			play_mine()
		KEY_1, KEY_KP_1:
			answer(0)
		KEY_2, KEY_KP_2:
			answer(1)
		KEY_L:
			later()
		KEY_T:
			if run.stage in ["meet", "say", "boss"]:
				toggle_panel()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	for box: Control in [_head, _top, _foot]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_head.visible = harvested.is_empty()
	_foot.visible = harvested.is_empty()
	_card.custom_minimum_size = Vector2(440 if not harvested.is_empty() else 660, 0)
	if not harvested.is_empty():
		panel.visible = false
		_draw_harvest()
		return
	_draw_head()
	_draw_panel()
	match run.stage:
		"meet": _draw_meet()
		"listen": _draw_listen()
		"say", "boss": _draw_line()
	if error != "":
		var note := _line(error, 16, Style.RED)
		note.name = "error"
		_top.add_child(note)
		if take != "" and last.is_empty():
			var mine := _button("mine", "Play mine", "P", play_mine)
			mine.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_top.add_child(mine)


func _draw_head() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_head.add_child(row)
	row.add_child(picture(Farm.crop_picture(sound_id(), run.growth()), 62))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(Style.label(Farm.crop_title(sound_id()), 23))
	words.add_child(Style.label(Farm.as_in(sound_id()), 13, Style.SOFT))
	row.add_child(words)
	var shut := _button("close", "Close", "Esc", close)
	row.add_child(shut)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 8)
	_head.add_child(steps)
	var at: int = {"meet": 0, "listen": 0, "say": 1, "boss": 2, "done": 3}[run.stage]
	var names := STEPS.duplicate()
	if run.review:  # a mastered seed has no listening
		names.remove_at(0)
		at = maxi(0, at - 1)
	for i in names.size():
		var done: bool = i < at
		var step := PanelContainer.new()
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.add_theme_stylebox_override("panel", Style.box(Style.ORANGE if i == at else DONE if done else Style.CREAM, 12,
			Vector3(4, 2, 2)))
		var word := _line("✓ " + names[i] if done else "%d %s" % [i + 1, names[i]], 14,
			Style.INK if i == at else Style.TEAL if done else Style.SOFT)
		step.add_child(word)
		steps.add_child(step)


## Shown while meeting the sound, when the player keeps it open, and after a miss, unless they have
## just put it away.
func _draw_panel() -> void:
	var speaking: bool = run.stage in ["meet", "say", "boss"]
	var missed: bool = not last.is_empty() and last.verdict == "sound"
	panel.visible = speaking and not _panel_hidden and (inventory.show_mouth or run.stage == "meet" or run.misses > 0)
	if not panel.visible:
		_panel_line = ""
		return
	var phone: String = run.sound.phone
	var key := "%s|%s|%s|%d" % [run.stage, run.line(), missed, run.attempts]
	if key == _panel_line:
		return
	_panel_line = key
	if run.stage == "meet":
		panel.set_line([{"word": run.sound.example, "sounds": [phone]}], phone, "", -1, Farm.tip(phone))
		return
	var words := _line_words()
	var at := -1
	if run.stage == "boss":
		if missed and not last.check.missedWords.is_empty():
			at = int(last.check.missedWords[0])
		else:  # the first word with the sound in it
			for i in words.size():
				if _has_sound(words[i].sounds):
					at = i
					break
	var help: bool = missed or (run.misses > 0 and last.is_empty())
	panel.set_line(words, phone if help or run.stage == "boss" else "", phone if missed else "", at,
		Farm.tip(phone) if help else "")


func _has_sound(sounds: Array) -> bool:
	return sounds.any(func(s: String) -> bool: return Articulation.clean(s) == Articulation.clean(run.sound.phone))


func _draw_meet() -> void:
	_top.add_child(_ask("Meet the sound", Farm.as_in(sound_id())))
	_foot.add_child(_button("hear", "Hear it", "R", play))
	_foot.add_child(_gap())
	if not panel.visible:
		_foot.add_child(_button("mouth", "Mouth & tongue", "T", toggle_panel))
	_foot.add_child(_button("start", "Start", "Enter", start, Style.TEAL))


func _draw_listen() -> void:
	if run.answers.size() >= run.rounds.size():
		return
	var round: Dictionary = run.rounds[run.answers.size()]
	_top.add_child(_ask("Which word did you hear?", "%d of %d" % [run.answers.size() + 1, run.rounds.size()]))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	_top.add_child(row)
	for i in 2:
		var colour := Style.CREAM
		if picked >= 0 and i == int(round.answer):
			colour = DONE
		elif picked == i:
			colour = Style.PINK
		var button := Style.button([Style.label(round.words[i], 32), Style.key(str(i + 1))], colour, 18, Vector3(40, 22, 22))
		button.name = "choice%d" % i
		button.pressed.connect(func() -> void: answer.call_deferred(i))
		row.add_child(button)
	_foot.add_child(_button("hear", "Play again", "R", play))
	_foot.add_child(_gap())
	var dots := Style.label("", 18, Style.TEAL)
	for i in run.rounds.size():
		dots.text += "● " if i < run.answers.size() or i == run.answers.size() else "○ "
	_foot.add_child(dots)


func _draw_line() -> void:
	var sentence := run.stage == "boss"
	if last.is_empty():
		if sentence:
			_top.add_child(_ask("Say the sentence", ""))
			_top.add_child(_words(run.line(), 26, func(i: int) -> Color:
				var of := _line_words()
				return Style.TEAL if i < of.size() and _has_sound(of[i].sounds) else Color.TRANSPARENT))
		else:
			_top.add_child(_ask("Say this word", "%d of %d" % [run.said() + 1, run.words]))
			_top.add_child(_line(run.line(), 44, Style.INK))
			var sounds: Array = _line_words().reduce(func(all: Array, w: Dictionary) -> Array: return all + w.sounds, [])
			_top.add_child(_line("/%s/" % "".join(PackedStringArray(sounds)), 18, Style.SOFT))
	else:
		_draw_result()
	_foot.add_child(_button("hear", "Hear it", "R", play))
	if not panel.visible:
		_foot.add_child(_button("mouth", "Mouth & tongue", "T", toggle_panel))
	_foot.add_child(_gap())
	if run.line_done():
		_foot.add_child(_button("next", "Next", "Enter", advance, Style.TEAL))
		return
	if run.can_skip():
		_foot.add_child(_button("later", "Later", "L", later))
	var words: Array[Control] = [Style.label("Listening… release to send" if busy == "listening" else
		"Checking…" if busy == "scoring" else "Hold", 16)]
	if busy == "":
		words.append(Style.key("V"))
		words.append(Style.label("to talk" if last.is_empty() else "to try again", 16))
	var talk := Style.button(words, Style.ORANGE if busy == "listening" else Style.CREAM, 30)
	talk.name = "talk"
	talk.button_down.connect(press)
	talk.button_up.connect(release)
	_foot.add_child(talk)


func _draw_result() -> void:
	var passed: bool = last.verdict == "passed"
	var row := HBoxContainer.new()
	row.name = "result"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_top.add_child(row)
	var side := VBoxContainer.new()  # the score, and under it the recording it is for
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_theme_constant_override("separation", 8)
	row.add_child(side)
	var ring := ScoreRing.new(last.score, GOOD if passed else Style.ORANGE, 92.0)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(ring)
	var mine := _button("mine", "Play mine", "P", play_mine)
	mine.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(mine)
	var text := VBoxContainer.new()
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 6)
	row.add_child(text)
	var missed: Array = last.check.missedWords
	var sentence := run.stage == "boss"
	var line := _words(run.line(), 22 if sentence else 34, func(i: int) -> Color:
		if passed:
			return GOOD
		if last.verdict == "sound":
			return BAD if not sentence or i in missed else Color.TRANSPARENT
		return Style.ORANGE)
	line.custom_minimum_size = Vector2(440, 0)
	(line as HFlowContainer).alignment = FlowContainer.ALIGNMENT_BEGIN
	text.add_child(line)
	var note := Style.label(_advice(), 15, Style.SOFT)
	note.name = "advice"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(440, 0)
	text.add_child(note)
	_draw_heard(text)


## What was made out, and for a word that came out differently, sound by sound.
func _draw_heard(into: Control) -> void:
	var sentence := run.stage == "boss"
	var said: String = last.heard
	if not sentence:
		said = said.to_lower().rstrip(".,!?")
	if said != "":
		var heard := Style.label("I heard: “%s”" % said, 16)
		heard.name = "heard"
		heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heard.custom_minimum_size = Vector2(440, 0)
		into.add_child(heard)
	var words := _line_words()
	var check: Dictionary = last.check
	var instead := str(check.heardInstead) if check.get("heardInstead") != null else ""
	var order: Array = check.missedWords.map(func(i: Variant) -> int: return int(i))  # the lesson's sound first
	order.append_array(range(words.size()))
	for i: int in order:
		if i >= words.size():
			continue
		var wrong: Array = last.mistakes.filter(func(m: Dictionary) -> bool: return int(m.position) == i)
		# The lesson's sound is judged by more than the list: it may be missing from it.
		if instead != "" and check.missedWords.any(func(n: Variant) -> bool: return int(n) == i) \
				and not wrong.any(func(m: Dictionary) -> bool: return _has_sound([m.expected])):
			wrong.append({"expected": run.sound.phone, "heard": instead})
		var changed := HeardLine.swaps(words[i].sounds, wrong)
		if not changed.is_empty():
			into.add_child(HeardLine.build(words[i].sounds, changed,
				"“%s”:" % str(words[i].word).rstrip(".,!?") if sentence else ""))
			return


func _advice() -> String:
	var written := "“%s”" % Farm.spelling(sound_id()).trim_suffix(" (this)")
	match last.verdict:
		"passed":
			return "Nice! The %s sound was clear." % written
		"unclear":
			return "The %s sound was good. Say the whole %s a bit more clearly." % [written,
				"sentence" if run.stage == "boss" else "word"]
	var instead: Variant = last.check.get("heardInstead")
	if instead == null or str(instead) == "":
		return "I didn't hear the %s sound." % written
	return "%s sounded like “%s”." % [written, Farm.written(str(instead))]


func _draw_harvest() -> void:
	var centred := VBoxContainer.new()
	centred.name = "harvest"
	centred.add_theme_constant_override("separation", 8)
	_top.add_child(centred)
	var art := picture(Farm.crop_picture(sound_id(), 5), 220)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centred.add_child(art)
	centred.add_child(_line("Harvest!", 32, Style.INK))
	var stars := HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		stars.add_child(Style.label("★", 40, Style.ORANGE if i < int(harvested.stars) else Color("d9d0c2")))
	centred.add_child(stars)
	centred.add_child(_line("%s sound · average %d" % ["“%s”" % Farm.spelling(sound_id()), roundi(harvested.avg_score)], 15,
		Style.SOFT))
	var got := PanelContainer.new()
	got.add_theme_stylebox_override("panel", Style.box(DONE, 30, Vector3(22, 4, 4)))
	got.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var amount := Style.label("+" + Farm.amount(harvested.material, harvested.count), 24)
	amount.name = "got"
	got.add_child(amount)
	centred.add_child(got)
	centred.add_child(_line("Next time “%s” needs just 2 words and the sentence." % Farm.spelling(sound_id()), 14, Style.SOFT))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	centred.add_child(row)
	row.add_child(_button("done", "Done", "Esc", close))
	if inventory.how_many(Farm.seed_of(sound_id())) > 0:
		row.add_child(_button("again", "Plant again", "Enter", _again, Style.TEAL))


## The words of a line, each with a line under it in the colour `under` gives its place.
func _words(line: String, size: int, under: Callable) -> Control:
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 8)
	var words := line.split(" ", false)
	for i in words.size():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		box.add_child(Style.label(words[i], size))
		var bar := ColorRect.new()
		bar.color = under.call(i)
		bar.custom_minimum_size = Vector2(0, 4)
		box.add_child(bar)
		flow.add_child(box)
	return flow


static func picture(path: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(side, side)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


static func _ask(question: String, detail: String) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.add_child(Style.label(question, 20))
	if detail != "":
		row.add_child(Style.label(detail, 13, Style.SOFT))
	return row


static func _line(text: String, size: int, colour: Color) -> Label:
	var label := Style.label(text, size, colour)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _button(id: String, text: String, cap: String, action: Callable, colour := Style.CREAM) -> Button:
	var button := Style.button([Style.label(text, 16, Color.WHITE if colour == Style.TEAL else Style.INK), Style.key(cap)],
		colour)
	button.name = id
	button.pressed.connect(func() -> void: action.call_deferred())  # it may be replaced by what it does
	return button


static func _gap() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return gap
