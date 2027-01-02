## Spell practice in the barracks yard: pick one of your idiom spells and say it with push to talk.
## How well it is said decides how much of its strength it gives; nothing is won or lost by it. The
## world plays the spell on a dummy, or on the player for a Guard or Support spell. (Screens approved
## for ENGC-367.)
class_name PracticeScreen
extends CanvasLayer

signal closed
signal aimed(team: bool)  # whom the picked spell is for: the player and allies, or a dummy
signal cast(spell: Dictionary, power: int, fizzled: bool)

const SHOWN := 4  # spells side by side

var inventory: Inventory
var api: LocalApi
var picked := 0      # the spell's place among them all
var last := {}       # the last cast: {"score", "heard", "power", "fizzled"}
var take := ""       # its recording, to be heard again
var error := ""
var recorder: Recorder
var _mouse := false  # the talk button is held down
var _turn := 0       # for speech that arrives late
var _player := AudioStreamPlayer.new()
var _holder := MarginContainer.new()


func _init(with_inventory: Inventory, with_api: LocalApi) -> void:
	inventory = with_inventory
	api = with_api


func _ready() -> void:
	layer = 2
	add_child(_player)
	recorder = Recorder.new(api)
	recorder.changed.connect(_draw)
	recorder.scored.connect(_on_scored)
	recorder.failed.connect(_on_failed)
	add_child(recorder)
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_theme_constant_override("margin_bottom", 26)
	add_child(_holder)
	_draw()
	_aim()


## The spell that is picked, or {} when there is none yet.
func spell() -> Dictionary:
	return inventory.spells[picked] if picked < inventory.spells.size() else {}


## Picks a spell, which also puts the last cast away.
func choose(index: int) -> void:
	if index < 0 or index >= inventory.spells.size() or recorder.busy != "":
		return
	picked = index
	_clear_try()
	_draw()
	_aim()


func _aim() -> void:
	if not spell().is_empty():
		aimed.emit(Idioms.for_team(spell().type))


func _clear_try() -> void:
	last = {}
	take = ""
	error = ""
	_turn += 1


func press() -> void:
	if spell().is_empty() or recorder.busy != "":
		return
	_player.stop()
	_clear_try()
	recorder.press(spell().idiom)


func release() -> void:
	_mouse = false
	await recorder.release()


func _on_scored(id: String, score: float, heard: String) -> void:
	var one := spell()
	take = id
	last = {"score": int(score), "heard": heard, "power": Idioms.power(one.idiom, one.stat, score, heard),
		"fizzled": Idioms.fizzled(score)}
	_draw()
	cast.emit(one, last.power, last.fizzled)


func _on_failed(code: String, id: String) -> void:
	error = Conversation.explain(code)
	take = id
	_draw()


## Says the idiom aloud.
func play() -> void:
	if spell().is_empty() or recorder.busy == "listening":
		return
	_turn += 1
	var turn := _turn
	var spoken := await api.speak(spell().idiom)
	_play(spoken, turn)


func play_mine() -> void:
	if take == "" or recorder.busy != "":
		return
	_turn += 1
	var turn := _turn
	var mine := await api.take_audio(take)
	_play(mine, turn)


func _play(reply: Dictionary, turn: int) -> void:
	if turn != _turn:
		return
	if not reply.ok:
		error = Conversation.explain(reply.error)
		_draw()
		return
	_player.stream = reply.stream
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
		KEY_1, KEY_2, KEY_3, KEY_4:
			choose(_first() + key.physical_keycode - KEY_1)
		KEY_LEFT:
			choose(picked - 1)
		KEY_RIGHT:
			choose(picked + 1)
		KEY_R:
			play()
		KEY_P:
			play_mine()


## The first of the spells on show: the four that the picked one is among.
func _first() -> int:
	return picked - picked % SHOWN


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	var column := _card()
	_draw_head(column)
	if spell().is_empty():
		var none := LessonScreen._line("You have no idiom spells yet. Find an English idiom and take it to Ivy at the spell circle.",
			17, Style.SOFT)
		none.name = "none"
		column.add_child(none)
		return
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	if last.is_empty():
		_draw_spells(column)
	else:
		_draw_result(column)
	if error != "":
		var note := LessonScreen._line(error, 15, Style.RED)
		note.name = "error"
		column.add_child(note)
	column.add_child(foot)
	_draw_foot(foot)


## The card along the bottom, empty: what goes on it goes in the column returned.
func _card() -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = "card"
	card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(18, 14, 16))))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_END
	card.custom_minimum_size = Vector2(760, 0)
	_holder.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	return column


func _draw_head(into: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	into.add_child(row)
	var title := Style.label("Spell practice", 21)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	if not last.is_empty() and Idioms.for_team(spell().type):
		var on := Style.label("%s · on you, not a dummy" % Idioms.type_of(spell().type).name, 14, Style.SOFT)
		on.name = "on"
		on.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(on)
	row.add_child(LessonScreen._gap())
	row.add_child(LessonScreen._button("close", "Done", "Esc", close))


func _draw_spells(into: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	into.add_child(row)
	for i in range(_first(), _first() + SHOWN):
		if i >= inventory.spells.size():
			var empty := Control.new()
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(empty)
			continue
		row.add_child(_spell_card(i, inventory.spells[i]))


func _spell_card(index: int, one: Dictionary) -> Button:
	var on := index == picked
	var button := Button.new()
	button.name = "spell%d" % index
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(170, 118)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Style.box(Color("dff0ea") if on else SpellBook.CARD, 16, Vector3.ZERO)
	style.border_color = Style.TEAL if on else SpellBook.EDGE
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 8
	column.offset_right = -8
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	top.add_child(Style.key(str(index - _first() + 1)))
	top.add_child(SpellCard.tag(one.type))
	column.add_child(top)
	var name := LessonScreen._line(one.idiom, 16, Style.INK)
	name.max_lines_visible = 2
	name.custom_minimum_size = Vector2(150, 0)
	column.add_child(name)
	column.add_child(LessonScreen._line("%s %s" % [SpellCard.number(one.type, one.stat), SpellCard.UNITS[one.type]],
		13, Style.SOFT))
	button.pressed.connect(func() -> void: choose.call_deferred(index))
	return button


func _draw_result(into: Control) -> void:
	var one := spell()
	var passed: bool = last.score >= int(Idioms.rules().pass_score)
	var missed := FishRun.missing(one.idiom, last.heard)
	var good: bool = passed and missed.is_empty()
	var colour := FishingScreen.GOOD if good else Style.ORANGE
	var row := HBoxContainer.new()
	row.name = "result"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	into.add_child(row)
	row.add_child(ScoreRing.new(last.score, colour, 92.0))
	var text := VBoxContainer.new()
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 3)
	row.add_child(text)
	var words := HBoxContainer.new()
	words.name = "idiom"
	words.add_theme_constant_override("separation", 7)
	for word: String in String(one.idiom).split(" ", false):
		var wrong: bool = not good and Array(FishRun.words(word)).any(func(w: String) -> bool: return missed.has(w))
		words.add_child(Style.label(word, 28, FishingScreen.GOOD if good else FishingScreen.BAD if wrong else Style.INK))
	text.add_child(words)
	if not good:
		var heard := Style.label("I heard: “%s”" % last.heard, 16)
		heard.name = "heard"
		heard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heard.custom_minimum_size = Vector2(520, 0)
		text.add_child(heard)
	var note := Style.label(outcome(one, last.power, last.score, missed), 15, FishingScreen.GOOD if good else Style.SOFT)
	note.name = "note"
	text.add_child(note)


## What a cast gave, in words.
static func outcome(one: Dictionary, power: int, score: float, missed: Array) -> String:
	var amount := SpellCard.number(one.type, power)
	var gave: String = {"strike": "%s damage" % amount, "guard": "a %s shield for you and your team" % amount,
		"support": "%s healing for you and your team" % amount, "tactics": "attack lowered by %d%%" % power}[one.type]
	if Idioms.fizzled(score):
		return "It fizzled: %s. Hear it, then try again." % gave
	if score < int(Idioms.rules().pass_score):
		return "Nearly: %s. Say it more clearly for all of it." % gave
	if not missed.is_empty():
		return "%s. Say “%s” too for all of it." % [gave.left(1).to_upper() + gave.substr(1), " ".join(missed)]
	return "Full power: %s!" % gave


func _draw_foot(foot: Control) -> void:
	var busy := recorder.busy
	if last.is_empty():
		foot.add_child(Style.label("1 – 4 choose · ← → more spells" if inventory.spells.size() > SHOWN else "1 – 4 choose", 13,
			Style.SOFT))
		foot.add_child(LessonScreen._button("hear", "Hear it", "R", play))
	else:
		if last.fizzled:
			foot.add_child(LessonScreen._button("hear", "Hear it", "R", play))
		foot.add_child(LessonScreen._button("mine", "Play mine", "P", play_mine))
		foot.add_child(LessonScreen._gap())
		foot.add_child(Style.label("1 – 4 another spell", 13, Style.SOFT))
	foot.add_child(LessonScreen._gap())
	var again := "and say it" if last.is_empty() else "to try again" if last.fizzled else "to cast again"
	var parts: Array[Control] = [Style.label("Listening… release to send" if busy == "listening" else
		"Checking…" if busy == "scoring" else "Hold", 16)]
	if busy == "":
		parts.append(Style.key("V"))
		parts.append(Style.label(again, 16))
	var talk := Style.button(parts, Style.ORANGE if busy == "listening" else Style.CREAM, 30)
	talk.name = "talk"
	talk.button_down.connect(func() -> void:
		_mouse = true
		press.call_deferred())  # this button is drawn again
	foot.add_child(talk)
