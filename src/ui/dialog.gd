## The talk screen: the talk button and its states, the character's words, and feedback.
class_name Dialog
extends CanvasLayer

signal closed
signal feedback_shown(shown: bool)

const LONG_SENTENCE := 30  # words

var conversation: Conversation
var captions := true
var inventory: Inventory  # keeps whether the mouth and tongue are shown

var _talk: Button
var _talk_text := Style.label("", 18)
var _talk_key := Style.key("V")
var _talk_after := Style.label("", 18)
var _caption: Label
var _heard: Label
var _error: Label
var _captions_text: Label
var _feedback_button: Button
var _feedback: Control
var _panel: MouthPanel      # in the feedback, for one word of what was said
var _mouth_button: Button   # opens it, while it is away
var _said_words: Array = [] # [{"word", "sounds"}] of what was said, once asked for
var _mistakes: Array = []   # [{"position", "word", "expected", "heard"}]
var _picked_word := 0
var _leave_key: Control
var _close_book := Callable()  # closes the shop's book, while it is open


func _init(with_conversation: Conversation) -> void:
	conversation = with_conversation


func _ready() -> void:
	add_child(conversation)
	_build()
	conversation.changed.connect(_draw)
	_draw()
	conversation.greet()


func _build() -> void:
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = 290
	bottom.offset_right = -20
	bottom.offset_bottom = -24
	bottom.add_theme_constant_override("separation", 25)
	add_child(bottom)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(22, 26, 16))))
	bottom.add_child(card)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	card.add_child(content)
	var face := Character.of(conversation.npc.look)
	# Higher for the tall, so the top of their head stays in.
	var tall := maxf(0.0, float(face.look.get("height", 1.0)) - 1.0)
	content.add_child(Portrait.new(face, Vector2(112, 112), Vector3(0, 0.56 + tall * 1.1, 1.55)))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	content.add_child(column)
	_caption = Style.label("", 24)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_caption)
	_heard = Style.label("", 15, Style.SOFT)
	_heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_heard)
	_error = Style.label("", 16, Style.RED)
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_error)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	row.add_child(_action("Replay", "R", conversation.replay))
	_captions_text = Style.label("Captions", 16)
	var captions_button := Style.button([_captions_text, Style.key("C")], Color.WHITE)
	captions_button.pressed.connect(toggle_captions)
	row.add_child(captions_button)
	_feedback_button = _action("Feedback", "F", open_feedback)
	row.add_child(_feedback_button)
	row.add_child(_spacer())
	var leave_button := _action("Leave", "Esc", leave)
	_leave_key = leave_button.find_children("*", "PanelContainer", true, false)[0]
	row.add_child(leave_button)

	_talk = Style.button([_talk_text, _talk_key, _talk_after], Style.CREAM, 30, Vector3(22, 12, 12), 3)
	_talk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_talk.button_down.connect(conversation.press)
	_talk.button_up.connect(conversation.release)
	# Centred on the screen, not on the card.
	_talk.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 58)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(holder)
	_talk.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_talk.offset_left = -135  # half the difference between the card's margins
	_talk.offset_right = -135
	holder.add_child(_talk)

	# The name sits on the card's top edge.
	var edge := Control.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(edge)
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", Style.box(Style.TEAL, 14, Vector3(16, 4, 4)))
	tag.add_child(Style.label("%s · %s" % [conversation.npc.name, conversation.npc.title], 17, Color.WHITE))
	tag.position = Vector2(2, -48)
	edge.add_child(tag)


static func _action(text: String, cap: String, action: Callable) -> Button:
	var node := Style.button([Style.label(text, 16), Style.key(cap)], Color.WHITE)
	node.pressed.connect(action)
	return node


static func _spacer() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return gap


func _draw() -> void:
	var name := conversation.npc.name
	if captions:
		_caption.text = conversation.reply if conversation.reply != "" else "…"
	else:
		_caption.text = "Captions are off. Press C to read what %s says." % name
	_heard.text = "You said: “%s”" % conversation.heard if conversation.heard != "" else ""
	_heard.visible = captions and conversation.heard != ""
	_error.text = Conversation.explain(conversation.error) if conversation.error != "" else ""
	_error.visible = conversation.error != ""
	_captions_text.text = "Captions" if captions else "Captions off"
	_feedback_button.disabled = conversation.take_id == ""
	_feedback_button.modulate.a = 0.5 if _feedback_button.disabled else 1.0
	# words before the key, the key, words after it, background, ink
	var look: Array = {
		Conversation.State.IDLE: ["Hold", true, "to talk", Style.CREAM, Style.INK],
		Conversation.State.LISTENING: ["Listening… release to send", false, "", Style.ORANGE, Style.INK],
		Conversation.State.THINKING: ["Thinking…", false, "", Style.CREAM, Style.INK],
		Conversation.State.SPEAKING: ["%s is speaking" % name, true, "to interrupt", Style.TEAL, Color.WHITE],
		Conversation.State.NO_MIC: ["Microphone not available", false, "", Style.PINK, Style.RED],
	}[conversation.state]
	_talk_text.text = look[0]
	_talk_key.visible = look[1]
	_talk_after.text = look[2]
	_talk_after.visible = look[2] != ""
	for part: Label in [_talk_text, _talk_after]:
		part.add_theme_color_override("font_color", look[4])
	Style.paint(_talk, look[3], 30, Vector3(22, 12, 12), 3)


## While the shop's book is open Esc is `close`'s, and the Leave button says so by losing its key.
## An empty Callable gives Esc back.
func set_book(close: Callable) -> void:
	_close_book = close
	_leave_key.visible = not close.is_valid()


func is_showing_feedback() -> bool:
	return _feedback != null


## While the confirm card is up, the talk button is out of the way.
func set_asking(asking: bool) -> void:
	_talk.visible = not asking


func toggle_captions() -> void:
	captions = not captions
	_draw()


## Esc: closes what is on top, feedback and then the shop's book, and only then leaves the talk.
func escape() -> void:
	if _feedback:
		close_feedback()
	elif _close_book.is_valid():
		_close_book.call()
	else:
		leave()


func leave() -> void:
	conversation.leave()
	closed.emit()


## Opens at once, whatever the score takes, and fills it in when it is there.
func open_feedback() -> void:
	if _feedback or conversation.take_id == "":
		return
	var said := conversation.heard
	_said_words = []
	_mistakes = []
	_picked_word = 0
	_feedback = ColorRect.new()
	_feedback.color = Color("20163473")
	_feedback.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_feedback)
	feedback_shown.emit(true)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(28, 24, 24))))
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 24
	card.custom_minimum_size = Vector2(660, 0)
	_feedback.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Style.label("How you said it", 24)
	header.add_child(title)
	header.add_child(_spacer())
	header.add_child(_action("Close", "Esc", close_feedback))
	column.add_child(_gap(18))
	var found := VBoxContainer.new()  # the score and the words, or why there is none
	found.name = "found"
	column.add_child(found)
	_show_score(found, said, {})
	column.add_child(_gap(14))
	_panel = MouthPanel.new()
	_panel.visible = false
	_panel.hide_asked.connect(toggle_mouth)
	column.add_child(_panel)
	column.add_child(_gap(14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var hear_button := _action("Hear it", "R", hear)
	hear_button.name = "hear"
	row.add_child(hear_button)
	var mine := _action("Play mine", "P", conversation.play_mine)
	mine.name = "mine"
	row.add_child(mine)
	_mouth_button = _action("Mouth & tongue", "T", toggle_mouth)
	_mouth_button.name = "mouth"
	_mouth_button.visible = false
	row.add_child(_mouth_button)
	row.add_child(_spacer())
	var again := Style.button([Style.label("Try again", 16, Color.WHITE), Style.key("V")], Style.TEAL)
	again.pressed.connect(close_feedback)
	row.add_child(again)

	var shown := _feedback
	var result := await conversation.feedback()
	if _feedback != shown:  # closed while it was waited for
		return
	if not result.ok:
		_show_score(found, said, result)
		return
	_mistakes = result.get("mistakes", [])
	var wrong := _first_wrong(said, result.wordsWithErrors)
	_picked_word = maxi(wrong, 0)
	_show_score(found, said, result)
	_mouth_button.visible = true
	if wrong < 0:
		return
	if inventory == null or inventory.show_mouth:
		_open_mouth()
	elif await _load_sounds():
		_draw_compare()


## The first word with something to fix, or -1.
func _first_wrong(said: String, flagged: Array) -> int:
	var words := said.split(" ", false)
	for mistake: Dictionary in _mistakes:
		for i in words.size():
			if _bare(words[i]) == _bare(str(mistake.word)):
				return i
	var bare: Array = flagged.map(_bare)
	for i in words.size():
		if _bare(words[i]) in bare:
			return i
	return -1


## The sounds that came out wrong in the word at `index`. Its place is tried first: a word can be
## said twice.
func _mistakes_in(index: int) -> Array:
	var words := conversation.heard.split(" ", false)
	var bare := _bare(words[index])
	var here := _mistakes.filter(func(m: Dictionary) -> bool:
		return int(m.position) == index and _bare(str(m.word)) == bare)
	return here if not here.is_empty() else _mistakes.filter(func(m: Dictionary) -> bool: return _bare(str(m.word)) == bare)


## Shows how the picked word is made. An Engclaw that cannot say its sounds has no panel.
func _open_mouth() -> void:
	var shown := _feedback
	_panel.visible = true
	_mouth_button.visible = false
	if _said_words.is_empty():
		_panel.set_line([])
	if await _load_sounds():
		_show_word()
	elif _feedback == shown:
		_panel.visible = false


## Has Engclaw give the sounds of what was said, once. False when it cannot, or the card is gone.
func _load_sounds() -> bool:
	if not _said_words.is_empty():
		return true
	var shown := _feedback
	var result := await conversation.api.phonemize(conversation.heard)
	if _feedback != shown or not result.ok:
		return false
	_said_words = result.words.map(func(w: Dictionary) -> Dictionary: return {"word": w.word, "sounds": w.phones})
	return true


func _show_word() -> void:
	var found := _picked_sounds()
	if found.is_empty():
		return
	_draw_compare()
	var wrong := _mistakes_in(_picked_word)
	if wrong.is_empty():
		_panel.set_line([found])
		return
	var expected := str(wrong[0].expected)
	_panel.set_line([found], expected, expected, -1, _note(found, wrong[0]))


## {"word", "sounds"} of the picked word, or {} while they are not known.
func _picked_sounds() -> Dictionary:
	var said := conversation.heard.split(" ", false)
	if _said_words.is_empty() or _picked_word >= said.size():
		return {}
	var found: Dictionary = {}
	var bare := _bare(said[_picked_word])
	for i in _said_words.size():
		if _bare(str(_said_words[i].word)) == bare and (found.is_empty() or i == _picked_word):
			found = _said_words[i]
	return found if not found.is_empty() else _said_words[mini(_picked_word, _said_words.size() - 1)]


## Under the sentence: how the picked word's sounds came out, beside what they are.
func _draw_compare() -> void:
	var box: Control = _feedback.find_child("compare", true, false) if _feedback else null
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var found := _picked_sounds()
	if found.is_empty():
		return
	var changed := HeardLine.swaps(found.sounds, _mistakes_in(_picked_word))
	if not changed.is_empty():
		box.add_child(HeardLine.build(found.sounds, changed, "“%s”:" % _bare(str(found.word))))


## "“something”: the “th” in the middle sounded like “t”."
static func _note(word: Dictionary, mistake: Dictionary) -> String:
	var where := ""
	var sounds: Array = word.sounds
	for i in sounds.size():
		if Articulation.clean(sounds[i]) == Articulation.clean(str(mistake.expected)):
			where = "" if sounds.size() == 1 else " at the start" if i == 0 \
				else " at the end" if i == sounds.size() - 1 else " in the middle"
			break
	var sound := "“%s”" % Farm.written(str(mistake.expected))
	var heard := str(mistake.heard)
	var became := "didn't come through" if heard == "" else "sounded like “%s”" % Farm.written(heard)
	return "“%s”: the %s%s %s." % [_bare(str(word.word)), sound, where, became]


## A word of the sentence was clicked: show how that one is made.
func pick_word(index: int) -> void:
	_picked_word = index
	if _panel.visible:
		_show_word()
	else:
		_open_mouth()


func toggle_mouth() -> void:
	var show := not _panel.visible
	if inventory:
		inventory.set_show_mouth(show)
	if show:
		_open_mouth()
	else:
		_panel.visible = false
		_mouth_button.visible = true


## Says the sentence, with the mouth moving along when it is open.
func hear() -> void:
	var shown := _feedback
	var clip := await conversation.say(conversation.heard)
	if clip and _feedback == shown and _feedback and _panel.visible:
		_panel.replay(clip)


## What `found` holds: the sentence, waiting for its score ({}), with it, or why there is none.
func _show_score(found: VBoxContainer, said: String, result: Dictionary) -> void:
	for child in found.get_children():
		found.remove_child(child)
		child.queue_free()
	if not result.is_empty() and not result.ok:
		found.add_child(Style.label(Conversation.explain(result.error), 18, Style.RED))
		return
	var score := -1 if result.is_empty() else int(result.score)
	var colour := Color("3a9d5d") if score >= 80 else Color("d9a21f") if score >= 50 else Color("c2416b")
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	found.add_child(body)
	body.add_child(ScoreRing.new(score, colour, 92.0))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 8)
	body.add_child(text)
	text.add_child(Style.label("I heard:", 14, Style.SOFT))
	var words := HFlowContainer.new()
	words.add_theme_constant_override("h_separation", 8)
	words.add_theme_constant_override("v_separation", 10)
	if said.split(" ", false).size() > LONG_SENTENCE:  # it scrolls, so that the card stays on the screen
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(0, 150)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(words)
		text.add_child(scroll)
	else:
		text.add_child(words)
	var wrong: Array = [] if result.is_empty() else result.wordsWithErrors.map(_bare)
	var spoken := said.split(" ", false)
	for i in spoken.size():
		var line := Color("e8ddcc") if result.is_empty() \
			else Color("c2416b") if _bare(spoken[i]) in wrong \
			else Color("d9a21f") if not _mistakes_in(i).is_empty() else Color("3a9d5d")
		var word := _word(spoken[i], line)
		word.name = "said%d" % i
		if not result.is_empty():
			word.mouse_filter = Control.MOUSE_FILTER_STOP
			word.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			word.gui_input.connect(func(event: InputEvent) -> void:
				var click := event as InputEventMouseButton
				if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
					pick_word(i))
		words.add_child(word)
	var advice := "Listening to how you said it…" if result.is_empty() \
		else "Practise the words underlined in pink." if not wrong.is_empty() \
		else "Click a word underlined in yellow." if not _mistakes.is_empty() else "Every word was clear."
	var note := Style.label(advice, 15, Style.SOFT)
	note.name = "advice"
	text.add_child(note)
	var compare := VBoxContainer.new()  # the picked word's sounds, as heard and as they are
	compare.name = "compare"
	text.add_child(compare)


static func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	return gap


## A word with a coloured line under it.
static func _word(word: String, colour: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(Style.label(word, 24))
	var line := ColorRect.new()
	line.color = colour
	line.custom_minimum_size = Vector2(0, 4)
	box.add_child(line)
	return box


func close_feedback() -> void:
	if _feedback:
		_feedback.queue_free()
		_feedback = null
		feedback_shown.emit(false)


static func _bare(word: String) -> String:
	return word.to_lower().lstrip(".,!?;:\"'“”").rstrip(".,!?;:\"'“”")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	var viewport := get_viewport()  # Esc takes the dialog out of the tree
	if key.physical_keycode == KEY_V:
		if key.pressed:
			close_feedback()
			conversation.press()
		else:
			conversation.release()
	elif not key.pressed:
		return
	elif key.physical_keycode in [KEY_R, KEY_H] and _feedback:
		hear()
	elif key.physical_keycode == KEY_P and _feedback:
		conversation.play_mine()
	elif key.physical_keycode == KEY_T and _feedback and (_panel.visible or _mouth_button.visible):
		toggle_mouth()
	elif key.physical_keycode == KEY_R:
		conversation.replay()
	elif key.physical_keycode == KEY_C:
		toggle_captions()
	elif key.physical_keycode == KEY_F:
		open_feedback()
	elif key.physical_keycode == KEY_ESCAPE:
		escape()
	else:
		return
	viewport.set_input_as_handled()
