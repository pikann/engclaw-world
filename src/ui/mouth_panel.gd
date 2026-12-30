## "Mouth & tongue" for a line to be said: the mouth from the front and the side, moving together
## sound by sound, with the line's words and sounds to pick and look at alone. It is Engclaw's panel.
class_name MouthPanel
extends PanelContainer

signal hide_asked

const ART := "res://assets/ui/mouth/"
## Which front picture shows each mouth shape.
const PICTURES := {"rest": "rest", "B": "pbm", "P": "pbm", "M": "pbm", "F": "fv", "V": "fv", "TH": "th", "DH": "th",
	"T": "tdnl", "D": "tdnl", "N": "tdnl", "L": "tdnl", "S": "sz", "Z": "sz", "SH": "shch", "ZH": "shch", "CH": "shch",
	"JH": "shch", "K": "kg", "G": "kg", "NG": "kg", "H": "kg", "HH": "kg", "AH": "kg", "EH": "kg", "R": "r", "ER": "r",
	"AA": "aa", "AE": "aa", "AW": "aa", "AY": "aa", "IY": "ee", "IH": "ee", "Y": "ee", "EY": "ee", "UW": "oo", "UH": "oo",
	"W": "oo", "OW": "oo", "OY": "oo", "AO": "oo"}
const HINT_WORD := "Press a sound to look at it alone."
const HINT_LINE := "Pick a word, then a sound."

var words: Array = []  # [{"word", "sounds": [phone]}]
var word := -1         # the word picked, -1 for all of them
var sound := -1        # the sound picked in that word, -1 for all
var held := ""         # the sound it comes to rest on, or ""
var missed := ""       # the sound to ring in red, or ""
var tip := ""          # what to say under it, else what can be pressed
var picture := "rest"  # the front picture on show
var _frames: Array = []
var _frame := 0
var _left := 0.0       # ms left of the frame on show
var _front := TextureRect.new()
var _side := MouthSide.new()
var _words := HFlowContainer.new()
var _sounds := HFlowContainer.new()
var _tip := Style.label("", 15)
var _waiting := Style.label("Loading the sounds…", 14, Style.SOFT)


func _init() -> void:
	add_theme_stylebox_override("panel", Style.box(Color.WHITE, 18, Vector3(14, 8, 8)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	column.add_child(head)
	var title := Style.label("Mouth & tongue", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for part: Array in [["replay", "Replay", "R", replay], ["hide", "Hide", "T", hide_asked.emit]]:
		var button := Style.button([Style.label(part[1], 14), Style.key(part[2])], Style.CREAM, 14, Vector3(10, 2, 2), 4)
		button.name = part[0]
		button.pressed.connect(part[3])
		head.add_child(button)
	for flow: HFlowContainer in [_words, _sounds]:
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 4)
	_words.name = "words"
	_sounds.name = "sounds"
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_waiting)
	column.add_child(_words)
	var views := HBoxContainer.new()
	views.alignment = BoxContainer.ALIGNMENT_CENTER
	views.add_theme_constant_override("separation", 22)
	column.add_child(views)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.box(Color("fdf6e3"), 14, Vector3(4, 4, 4)))
	_front.custom_minimum_size = Vector2(198, 156)
	_front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_front.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_front.texture = load(ART + "rest.png")
	frame.add_child(_front)
	for view: Array in [[frame, "Front"], [_side, "Side"]]:
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 0)
		stack.add_child(view[0])
		var caption := Style.label(view[1], 12, Style.SOFT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(caption)
		views.add_child(stack)
	column.add_child(_sounds)
	_tip.name = "tip"
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(440, 0)
	column.add_child(_tip)


func _ready() -> void:
	_draw_chips()


## A line to look at. `hold` is the sound to rest on, `wrong` the one to ring, `at` the word to open
## with, `note` what to say under it. With no words yet, it waits for them.
func set_line(of: Array, hold := "", wrong := "", at := -1, note := "") -> void:
	words = of
	held = hold
	missed = wrong
	tip = note
	word = at if of.size() > 1 else 0
	sound = -1
	if held != "" and not words.is_empty():
		if word < 0:
			word = 0
		var sounds: Array = words[word].sounds
		for i in sounds.size():
			if Articulation.clean(sounds[i]) == Articulation.clean(held):
				sound = i
				break
	_draw_chips()
	replay()


## The sounds the movement goes through.
func shown() -> Array:
	if words.is_empty():
		return []
	if word < 0:
		return words.reduce(func(all: Array, w: Dictionary) -> Array: return all + w.sounds, [])
	var sounds: Array = words[word].sounds
	return sounds if sound < 0 else [sounds[sound]]


## The movement again, on its own or, with a clip that is starting, in time with its voice.
func replay(clip: AudioStream = null) -> void:
	var delay := -1.0
	var length := -1.0
	var wav := clip as AudioStreamWAV
	if wav and wav.format == AudioStreamWAV.FORMAT_16_BITS and not wav.stereo:
		var samples := PackedFloat32Array()
		var bytes := wav.data
		samples.resize(bytes.size() / 2)
		for i in samples.size():
			samples[i] = bytes.decode_s16(i * 2) / 32768.0
		var span := Articulation.voiced_span(samples, wav.mix_rate)
		delay = span.delay_ms
		length = span.duration_ms
	# Heard aloud, the whole word moves. Held: it then stays on the sound asked about, or picked.
	var through: Array = words[word].sounds if clip and sound >= 0 else shown()
	var rest: Array = shown() if sound >= 0 and (held != "" or clip != null) else [held] if held != "" else []
	_frames = Articulation.movement(through, delay, length, rest, true) if not through.is_empty() else []
	_frame = 0
	_show(_frames[0] if not _frames.is_empty() else {"viseme": "rest", "pose": Articulation.data().rest, "phone": ""})
	_left = _frames[0].ms if not _frames.is_empty() else 0.0


func is_moving() -> bool:
	return _frame < _frames.size() - 1


func _process(delta: float) -> void:
	if not is_moving():
		return
	_left -= delta * 1000.0
	while _left <= 0.0 and is_moving():
		_frame += 1
		_show(_frames[_frame])
		_left += _frames[_frame].ms


func _show(frame: Dictionary) -> void:
	picture = PICTURES.get(frame.viseme, "rest")
	_front.texture = load(ART + picture + ".png")
	_side.aim(frame.pose, frame.phone)


func pick_word(index: int) -> void:
	word = -1 if index == word and words.size() > 1 else index
	sound = -1
	_draw_chips()
	replay()


func pick_sound(index: int) -> void:
	sound = -1 if index == sound else index
	_draw_chips()
	replay()


func _draw_chips() -> void:
	for flow: HFlowContainer in [_words, _sounds]:
		for child in flow.get_children():
			flow.remove_child(child)
			child.queue_free()
	_waiting.visible = words.is_empty()
	_words.visible = words.size() > 1
	if words.size() > 1:
		for i in words.size():
			_words.add_child(_chip("word%d" % i, str(words[i].word).rstrip(".,!?"), 14, i == word, false, pick_word.bind(i)))
	if word >= 0 and word < words.size():
		var sounds: Array = words[word].sounds
		for i in sounds.size():
			var red := missed != "" and Articulation.clean(sounds[i]) == Articulation.clean(missed)
			_sounds.add_child(_chip("sound%d" % i, sounds[i], 20, i == sound, red, pick_sound.bind(i)))
	_tip.text = tip if tip != "" else HINT_LINE if words.size() > 1 else HINT_WORD


static func _chip(id: String, text: String, size: int, on: bool, red: bool, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(44 if size > 16 else 0, 0)
	button.add_theme_font_override("font", Style.font())
	button.add_theme_font_size_override("font_size", size)
	var style := Style.box(Style.TEAL if on else Color.WHITE, 12, Vector3(7, 0, 0))
	if red:
		style.border_color = Color("c0392b")
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	for colour in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(colour, Color.WHITE if on else Style.INK)
	button.pressed.connect(func() -> void: action.call_deferred())  # this chip is replaced
	return button
