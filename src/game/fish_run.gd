## One fish on the line: its phrasal verbs' sentences are said in order, one for each step, and the last
## one lands it. A weak try changes nothing but the count of tries. The fish are in data/fish.json.
class_name FishRun
extends RefCounted

const FILE := "res://data/fish.json"
const STEPS := ["Cast", "Hook", "Reel", "Land"]
## A transcript may write a number as digits.
const NUMBERS := {"7": "seven"}

var fish: Dictionary
var step := 0
var scores: Array = []  # of the sentences that passed
var misses := 0         # on the current sentence
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func fish_of(id: String) -> Dictionary:
	for one: Dictionary in data().fish:
		if one.id == id:
			return one
	return {}


## The fish, as items the bag can hold.
static func items() -> Dictionary:
	var out := {}
	for one: Dictionary in data().fish:
		out[one.id] = {"name": one.name, "kind": "fish",
			"about": "It knows the words for %s." % String(one.situation).to_lower()}
	return out


## What bites at the place whose own fish is called `name`: that one, or now and then a rare one.
static func bite(name: String, random := RandomNumberGenerator.new()) -> String:
	var rare: Array = data().fish.filter(func(f: Dictionary) -> bool: return f.get("rare", false))
	if not rare.is_empty() and random.randf() < float(data().rare_chance):
		return rare[random.randi_range(0, rare.size() - 1)].id
	for one: Dictionary in data().fish:
		if one.name == name:
			return one.id
	return ""


## The words of a line as they are compared: no capitals or punctuation.
static func words(line: String) -> PackedStringArray:
	var plain := line.to_lower().replace("’", "'")
	for mark in [".", ",", "?", "!", ";", ":", "\"", "“", "”", "-"]:
		plain = plain.replace(mark, " ")
	var out := plain.split(" ", false)
	for i in out.size():
		out[i] = NUMBERS.get(out[i], out[i])
	return out


## The words of `line` that are not in `heard`, in the order they should come.
static func missing(line: String, heard: String) -> PackedStringArray:
	var said := words(heard)
	var at := 0
	var out := PackedStringArray()
	for word in words(line):
		var found := said.find(word, at)
		if found < 0:
			out.append(word)
		else:
			at = found + 1
	return out


## The places of the phrasal verb's words in its sentence, which may stand apart, as in "drop me off".
static func verb_at(phrase: Dictionary) -> PackedInt32Array:
	var line := words(phrase.sentence)
	var out := PackedInt32Array()
	var at := 0
	for word in words(phrase.verb):
		var found := line.find(word, at)
		if found < 0:
			return PackedInt32Array()
		out.append(found)
		at = found + 1
	return out


func _init(id: String) -> void:
	fish = fish_of(id)


func landed() -> bool:
	return step >= fish.phrases.size()


## The phrasal verb of this step: {"verb", "meaning", "sentence"}, or {} once the fish is landed.
func phrase() -> Dictionary:
	return {} if landed() else fish.phrases[step]


## A recording of this step's sentence: true, moving on, when it scored enough with every word heard.
func attempt(score: float, heard: String) -> bool:
	if landed():
		return false
	if score < float(data().pass_score) or not missing(phrase().sentence, heard).is_empty():
		misses += 1
		return false
	scores.append(score)
	step += 1
	misses = 0
	return true


func average() -> float:
	return 0.0 if scores.is_empty() else scores.reduce(func(sum: float, s: float) -> float: return sum + s, 0.0) / scores.size()


## 1 to 3, from the average score; 0 until the fish is landed.
func stars() -> int:
	if not landed():
		return 0
	var mean := average()
	return 3 if mean >= float(data().stars.three) else 2 if mean >= float(data().stars.two) else 1
