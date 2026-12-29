## Everything the player can look like, and what it costs (data/looks.json). A look is
## {"hair", "colour", "beard", "eyes", "outfit", "dyes", "hand"}: ids from that file, and in "dyes"
## the colours chosen for the parts of each outfit and thing to hold, {id: {part: colour}}.
class_name Looks
extends RefCounted

const FILE := "res://data/looks.json"
const BARBER: Array[String] = ["hair", "colour", "beard", "eyes"]
const LISTS := {"hair": "hair", "colour": "colours", "beard": "beards", "eyes": "eyes", "outfit": "outfits",
	"hand": "hands"}

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## The look a new player has.
static func start() -> Dictionary:
	return data().start.duplicate(true)


## The choice with this id, of one part of a look, or {}.
static func entry(part: String, id: String) -> Dictionary:
	for one: Dictionary in data()[LISTS[part]]:
		if one.id == id:
			return one
	return {}


## The outfit or the thing to hold of this id, whose parts can be coloured, or {}.
static func dyeable(id: String) -> Dictionary:
	var outfit := entry("outfit", id)
	return outfit if not outfit.is_empty() else entry("hand", id)


## One part of an outfit or thing that has a colour of its own, or {}.
static func part(of: String, id: String) -> Dictionary:
	for one: Dictionary in dyeable(of).get("parts", []):
		if one.id == id:
			return one
	return {}


## One colour a part can have, or {}.
static func tone(id: String) -> Dictionary:
	for one: Dictionary in data().palette:
		if one.id == id:
			return one
	return {}


## The colour of every part of an outfit or thing in `look`, {part: colour}. "" is the mix it was
## made in.
static func dyes(look: Dictionary, of: String) -> Dictionary:
	var chosen: Dictionary = look.get("dyes", {}).get(of, {})
	var out := {}
	for one: Dictionary in dyeable(of).get("parts", []):
		out[one.id] = chosen.get(one.id, one.colour)
	return out


## The paint for one of the model's colours in the outfit or thing `of`, or "" to leave it as
## modelled. A part in its own colour is left so; a part's further colours are its shade, or as
## much lighter or darker as its "tints" say.
static func paint(look: Dictionary, of: String, model_colour: String) -> String:
	for one: Dictionary in dyeable(of).get("parts", []):
		var at: int = one.paints.find(model_colour)
		var tints: Dictionary = one.get("tints", {})
		if at < 0 and not tints.has(model_colour):
			continue
		var colour: String = dyes(look, of)[one.id]
		if colour == one.colour:
			return ""
		var swatch := Color(tone(colour).swatch)
		var tint: float = 0.0 if at == 0 else -0.22 if at > 0 else float(tints[model_colour])
		return (swatch.lightened(tint) if tint > 0.0 else swatch.darkened(-tint)).to_html(false)
	return ""


## `look` with every part one the game has: what it does not know, say from an edited save, is
## the start's.
static func known(look: Variant) -> Dictionary:
	var out := start()
	if not look is Dictionary:
		return out
	for part_name: String in LISTS:
		if not entry(part_name, str(look.get(part_name, ""))).is_empty():
			out[part_name] = str(look[part_name])
	var chosen: Variant = look.get("dyes")
	if chosen is Dictionary:
		for of: Variant in chosen:
			if not chosen[of] is Dictionary:
				continue
			for id: Variant in chosen[of]:
				var colour := str(chosen[of][id])
				if not part(str(of), str(id)).is_empty() and not tone(colour).is_empty():
					out.dyes.get_or_add(str(of), {})[str(id)] = colour
	return out


## Whether `look` shows the mesh called `part` of assets/characters/player.glb.
static func shows(look: Dictionary, part: String) -> bool:
	if part.begins_with("Base"):  # every outfit brings its shoes; the sundress has sandals on bare feet
		return look.outfit == "sundress" or not part.begins_with("Base_Shoe")
	var group := part.get_slice("_", 0)
	if group == "Ears":
		return entry("hair", look.hair).ears
	return group in ["Hair" + str(look.hair).capitalize(), "Beard" + str(look.beard).capitalize(),
		"Wear" + str(look.outfit).capitalize()]
