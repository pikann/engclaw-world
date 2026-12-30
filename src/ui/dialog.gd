## The talk screen: the talk button and its states, the character's words, and feedback.
class_name Dialog
extends CanvasLayer

signal closed
signal feedback_shown(shown: bool)

var conversation: Conversation
var captions := true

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
	_feedback = ColorRect.new()
	_feedback.color = Color("20163473")
	_feedback.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_feedback)
	feedback_shown.emit(true)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(28, 24, 24))))
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 60
	card.custom_minimum_size = Vector2(800, 0)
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
	column.add_child(_gap(20))
	var line := ColorRect.new()
	line.color = Color("eadfcd")
	line.custom_minimum_size = Vector2(0, 2)
	column.add_child(line)
	column.add_child(_gap(20))
	var row := HBoxContainer.new()
	column.add_child(row)
	row.add_child(_action("Hear it", "H", conversation.say.bind(said)))
	row.add_child(_spacer())
	var again := Style.button([Style.label("Try again", 16, Color.WHITE), Style.key("V")], Style.TEAL)
	again.pressed.connect(close_feedback)
	row.add_child(again)

	var shown := _feedback
	var result := await conversation.feedback()
	if _feedback == shown:  # not closed while it was waited for
		_show_score(found, said, result)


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
	body.add_theme_constant_override("separation", 28)
	found.add_child(body)
	body.add_child(ScoreRing.new(score, colour))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 10)
	body.add_child(text)
	var words := HFlowContainer.new()
	words.add_theme_constant_override("h_separation", 8)
	words.add_theme_constant_override("v_separation", 10)
	text.add_child(words)
	var wrong: Array = [] if result.is_empty() else result.wordsWithErrors.map(_bare)
	for word in said.split(" ", false):
		var line := Color("e8ddcc") if result.is_empty() \
			else Color("c2416b") if _bare(word) in wrong else Color("3a9d5d")
		words.add_child(_word(word, line))
	var advice := "Listening to how you said it…" if result.is_empty() \
		else "Practise the words underlined in pink." if not wrong.is_empty() else "Every word was clear."
	var note := Style.label(advice, 15, Style.SOFT)
	note.name = "advice"
	text.add_child(note)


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
	elif key.physical_keycode == KEY_H and _feedback:
		conversation.say(conversation.heard)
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
