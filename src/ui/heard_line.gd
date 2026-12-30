## The sounds a word came out as, beside the sounds it has: "/sɪŋk/ → say /θɪŋk/", with the ones
## that differ picked out on both sides.
class_name HeardLine
extends RefCounted

const WRONG := Color("c0392b")


## Which of `sounds` came out as something else: index -> the sound heard, "" for one left out.
## `mistakes` are [{"expected", "heard"}] for one word, in the order they were said.
static func swaps(sounds: Array, mistakes: Array) -> Dictionary:
	var out := {}
	for mistake: Dictionary in mistakes:
		for i in sounds.size():
			if not out.has(i) and Articulation.clean(sounds[i]) == Articulation.clean(str(mistake.expected)):
				out[i] = str(mistake.heard)
				break
	return out


## The line itself, after `lead` when there is one. Its metadata "heard" and "say" hold the two
## transcriptions.
static func build(sounds: Array, changed: Dictionary, lead := "") -> Control:
	var line := HFlowContainer.new()
	line.name = "compared"
	line.add_theme_constant_override("h_separation", 6)
	if lead != "":
		line.add_child(Style.label(lead, 15, Style.SOFT))
	line.add_child(_spelled(sounds, changed, true, line))
	line.add_child(Style.label("→ say", 15, Style.SOFT))
	line.add_child(_spelled(sounds, changed, false, line))
	return line


static func _spelled(sounds: Array, changed: Dictionary, heard: bool, line: Control) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var text := "/"
	box.add_child(Style.label("/", 18, Style.SOFT))
	for i in sounds.size():
		var sound := str(sounds[i])
		var colour := Style.INK
		if changed.has(i):
			colour = WRONG if heard else Style.TEAL
			if heard:
				sound = changed[i] if changed[i] != "" else "–"
		text += sound
		box.add_child(Style.label(sound, 18, colour))
	box.add_child(Style.label("/", 18, Style.SOFT))
	line.set_meta("heard" if heard else "say", text + "/")
	return box
