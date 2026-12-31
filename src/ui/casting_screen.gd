## The Transform spell on screen: the card low in the middle (what to do, listening, what came of it),
## the mark on whoever the pointer is on, and the time left while the player is changed. Hold Q, say a
## thing, let go. (Screens approved for ENGC-405 and ENGC-406.)
class_name CastingScreen
extends CanvasLayer

## A name was heard and scored: the world casts it and answers with `show_result`.
signal said(target: Character, heard: String, score: float)

const RESULT_SECONDS := 4.5
const MARK := Color("b77bff")

var recorder: Recorder
var target: Character         # who the recording under way is for
var state := ""               # "", "aim", "listening", "scoring", "result" or "message"
var turn := 0                 # moves on with each cast, and when one is dropped
var _player: Character
var _name := ""               # of the target, or of whoever is pointed at; "" for the player
var _card := PanelContainer.new()
var _pill := PanelContainer.new()
var _pill_text := Style.label("", 14)
var _timer := PanelContainer.new()
var _timer_name := Style.label("", 16)
var _timer_left := Style.label("", 16)
var _bar := ProgressBar.new()
var _total := 0.0             # how long the change the timer counts began with
var _fade := Timer.new()


func _init(api: LocalApi, player: Character) -> void:
	_player = player
	recorder = Recorder.new(api)


func _ready() -> void:
	recorder.changed.connect(_on_busy)
	recorder.scored.connect(func(_take: String, score: float, _heard: String) -> void:
		said.emit(target, recorder.transcript, score))
	recorder.failed.connect(_on_failed)
	add_child(recorder)
	_card.name = "card"
	_card.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 22, Vector3(19, 11, 11))))
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -22
	_card.offset_top = -22
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_pill.name = "pill"
	_pill.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 18, Vector3(11, 2, 2))))
	_pill.add_child(_pill_text)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pill)
	_timer.name = "timer"
	_timer.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 24, Vector3(16, 6, 6))))
	_timer.position = Vector2(20, 84)  # under the purse
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(120, 10)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part: Array in [["background", Color("eadfce")], ["fill", Style.TEAL]]:
		var fill := StyleBoxFlat.new()
		fill.bg_color = part[1]
		fill.set_corner_radius_all(5)
		_bar.add_theme_stylebox_override(part[0], fill)
	row.add_child(_timer_name)
	row.add_child(_bar)
	row.add_child(_timer_left)
	_timer.add_child(row)
	add_child(_timer)
	_fade.one_shot = true
	_fade.wait_time = RESULT_SECONDS
	_fade.timeout.connect(func() -> void: _show(""))
	add_child(_fade)
	_show("")
	_pill.visible = false
	_timer.visible = false


## Whether the card is up, so that the ordinary hint makes way for it.
func showing() -> bool:
	return state != ""


func casting() -> bool:
	return state in ["listening", "scoring"]


## Q goes down: the spell is for `on`, called `name` ("" for the player).
func press(on: Character, name := "") -> void:
	if casting():
		return
	turn += 1
	target = on
	_name = name
	_fade.stop()
	recorder.press("", func(heard: String) -> String: return str(Shapeshift.find(heard).get("name", "")))


func release() -> void:
	if state == "listening":
		await recorder.release()


## Forgets the recording and takes everything off the screen but the timer.
func drop() -> void:
	turn += 1
	recorder.drop()
	_fade.stop()
	_show("")
	_pill.visible = false


## The pointer is on another character (at `above`, on the screen), or on no one (name "").
func aim(name: String, above := Vector2.ZERO) -> void:
	if name != "":
		_pill_text.text = "Change " + name
		_pill.reset_size()
		_pill.position = above - Vector2(_pill.size.x / 2.0, _pill.size.y)
	_pill.visible = name != ""
	if state == "" and name != "":
		_name = name
		_show("aim")
	elif state == "aim" and name == "":
		_show("")


## What came of a cast, as World.cast_transform gives it.
func show_result(result: Dictionary, score: float) -> void:
	var own := target == _player
	if not result.done:
		match result.reason:
			"unknown":
				_message("I heard: “%s”" % recorder.transcript, "That is not a thing I know.")
			"nothing to change back":
				_message("You are yourself already." if own else "%s has not changed." % _name, "")
			_:
				_show("")
		return
	if result.id == Shapeshift.BACK:
		_message("You are yourself again." if own else "%s is back to normal." % _name, "")
		return
	if own:
		_total = result.seconds
	var name := str(Shapeshift.find(recorder.transcript).get("name", result.id))
	var about := _how_long(result.seconds) + (" · say “me” to change back" if own else " · " + _name)
	var words: Array[Control] = [Style.label(name, 28), Style.label(about, 14, Style.SOFT)]
	if result.weak:
		words.append(_wrapped(Style.label(_hint(recorder.result.get("mistakes", [])), 14, Style.TEAL), 290))
	_fill([ScoreRing.new(int(score), Style.TEAL if not result.weak else Style.ORANGE, 84), _column(words)])
	_show("result")
	_fade.start()


## The time left on the player's own change; `seconds` of 0 takes the timer off.
func count_down(thing: String, seconds: float) -> void:
	_timer.visible = seconds > 0.0
	if seconds <= 0.0:
		_total = 0.0
		return
	_total = maxf(_total, seconds)
	_timer_name.text = thing.left(1).to_upper() + thing.substr(1)
	_bar.max_value = _total
	_bar.value = seconds
	var left := ceili(seconds)
	_timer_left.text = "%d:%02d" % [left / 60, left % 60]


func _on_busy() -> void:
	if recorder.busy == "listening":
		var whom := "on yourself" if target == _player else "on " + _name
		_fill([Waves.new(), _column([Style.label("Say a thing…", 28),
			Style.label("Let go of Q to cast · " + whom, 14, Style.SOFT)])])
		_show("listening")
	elif recorder.busy == "scoring":
		_fill([ScoreRing.new(-1, Style.TEAL, 56), _column([Style.label("Casting…", 24)])])
		_show("scoring")


func _on_failed(code: String, _take: String) -> void:
	if code == "NO_MATCH":
		said.emit(target, recorder.transcript, 0.0)  # the world says it knows no such thing
	else:
		_message(Conversation.explain(code), "")


func _message(title: String, about: String) -> void:
	var words: Array[Control] = [_wrapped(Style.label(title, 22), 340)]
	if about != "":
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		line.add_child(Style.label(about + " Hold", 14, Style.SOFT))
		line.add_child(Style.key("Q"))
		line.add_child(Style.label("and try again.", 14, Style.SOFT))
		words.append(line)
	_fill([_column(words)])
	_show("message")
	_fade.start()


func _show(what: String) -> void:
	state = what
	if what == "aim":
		_fill([Style.label("Hold", 18), Style.key("Q"), Style.label("and say what to turn them into", 18)])
	_card.visible = what != ""


## Puts `parts` side by side on the card.
func _fill(parts: Array[Control]) -> void:
	for child in _card.get_children():
		_card.remove_child(child)
		child.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in parts:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(part)
	_card.add_child(row)
	_card.reset_size()


static func _column(parts: Array[Control]) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	for part in parts:
		column.add_child(part)
	return column


## A long line is broken rather than let run under the task bar.
static func _wrapped(label: Label, widest: int) -> Label:
	if label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size("font_size")).x > widest:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = widest
	return label


static func _how_long(seconds: float) -> String:
	if seconds < 60.0:
		var short := snappedf(seconds, 0.5)
		var number := "%d" % short if short == floorf(short) else "%.1f" % short
		return number + (" second" if short == 1.0 else " seconds")
	var all := roundi(seconds)
	var text := "%d minute%s" % [all / 60, "" if all / 60 == 1 else "s"]
	return text if all % 60 == 0 else text + " %d seconds" % (all % 60)


## What would make a weakly said name last: the first sound that came out as another.
static func _hint(mistakes: Array) -> String:
	if mistakes.is_empty():
		return "Say it slowly and clearly to make it last."
	var expected := str(mistakes[0].expected)
	var heard := str(mistakes[0].heard)
	if heard == "":
		return "The /%s/ was missing. Say it to make it last." % expected
	return "/%s/ came out as /%s/. Say /%s/ to make it last." % [expected, heard, expected]


## Bars that move while the game is listening. Engclaw gives no level while it records.
class Waves extends Control:
	var _time := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(91, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Style.ORANGE
		bar.set_corner_radius_all(4)
		for i in 8:
			var tall := 10.0 + 34.0 * absf(sin(_time * 5.0 + i * 1.3))
			draw_style_box(bar, Rect2(i * 12, (44.0 - tall) / 2.0, 7, tall))
