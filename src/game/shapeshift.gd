## The Transform spell's rules: what can be turned into (data/transform.json), which of those names
## was heard, and how long the change lasts.
class_name Shapeshift
extends RefCounted

const FILE := "res://data/transform.json"
const BACK := "me"  # what `find` gives for the word that changes you back

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func thing(id: String) -> Dictionary:
	for one: Dictionary in data().things:
		if one.id == id:
			return one
	return {}


## What was asked for: {"id", "name"} with the name as heard, {"id": BACK, ...} to change back, or {}.
## The longest name wins, so "apple tree" is not a tree.
static func find(heard: String) -> Dictionary:
	var said := " %s " % " ".join(FishRun.words(heard))
	var best := {}
	for one: Dictionary in data().things + [{"id": BACK, "names": data().back}]:
		for name: String in one.names:
			if said.contains(" %s " % name) and name.length() > String(best.get("name", "")).length():
				best = {"id": one.id, "name": name}
	return best


## The part of the longest time that a word of this score earns.
static func share(score: float) -> float:
	for band: Array in data().bands:
		if score >= float(band[0]):
			return band[1]
	return 0.0


static func seconds(score: float, other: bool) -> float:
	return float(data().max_seconds["other" if other else "self"]) * share(score)


## Whether the score is so low that the game gives a hint with it.
static func weak(score: float) -> bool:
	return score < float(data().bands[-2][0])
