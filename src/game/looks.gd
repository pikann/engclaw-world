## Everything a character can look like. data/looks.json holds what the player can choose and what it
## costs; data/parts.json adds how the parts are built and those only the townsfolk wear. A look is
## {"skin", "hair", "colour", "beard", "eyes", "eye_shape", "brows", "mouth", "outfit", "dyes", "hand",
## "accessory"}: ids from those files, "eyes" being their colour, and in "dyes" the colours chosen for
## the parts of each outfit and thing to hold, {id: {part: colour}}. It may also say what the
## character's body is like, see BODY. Eye shapes, eyebrows and mouths show on a face that is drawn in
## layers, the player's.
class_name Looks
extends RefCounted

const FILE := "res://data/looks.json"
const PARTS := "res://data/parts.json"
const BARBER: Array[String] = ["skin", "hair", "colour", "beard", "eyes", "eye_shape", "brows", "mouth"]
## All that the player chooses.
const CHOSEN: Array[String] = ["skin", "hair", "colour", "beard", "eyes", "eye_shape", "brows", "mouth", "outfit",
	"hand", "accessory"]
const LISTS := {"skin": "skins", "hair": "hair", "colour": "colours", "beard": "beards", "eyes": "eyes", "outfit": "outfits",
	"hand": "hands", "eye_shape": "eye_shapes", "brows": "brows", "mouth": "mouths", "accessory": "accessories",
	"face": "faces", "extra": "extras"}
## What a look has when it does not say: the player's face and size, and nothing extra. "" for hair,
## colour, outfit and skin means none, or as the part was made; "tint" colours all but the skin.
const BODY := {"face": "player", "head": 1.0, "height": 1.0, "skin": "", "tint": "ffffff", "hair": "",
	"colour": "", "beard": "none", "eyes": "blue", "eye_shape": "bright", "brows": "soft", "mouth": "neutral",
	"outfit": "", "extras": [], "dyes": {}, "hand": "none", "accessory": "none"}
const EARS: Array[String] = ["Ears", "BoldEars"]  # the body's; a face says which
const SHOES: Array = ["Shoe1", "Shoe-1"]  # what an outfit hides of the body when it does not say

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PARTS))
		for list: String in parts:
			var all: Array = _data.get_or_add(list, [])
			for one: Dictionary in parts[list]:  # more about a choice above, or a new one
				var found := all.filter(func(other: Dictionary) -> bool: return other.id == one.id)
				if found.is_empty():
					all.append(one)
				else:
					found[0].merge(one, true)
	return _data


## The choices of one list that the player can have; the rest are the townsfolk's own.
static func offered(list: String) -> Array:
	return data()[list].filter(func(one: Dictionary) -> bool: return one.get("sold", true))


## `look` with all that it leaves out.
static func whole(look: Dictionary) -> Dictionary:
	return BODY.merged(look, true)


## The files of assets/characters that a whole look wears, as "hair/bob".
static func worn(look: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for kind: String in ["hair", "beard", "outfit"]:
		var id := str(look[kind])
		if id not in ["", "none", "stubble"]:  # stubble is painted on the face
			out.append("%s/%s" % [kind, id])
	for id: String in look.extras:
		out.append("extra/" + id)
	var worn_on_face := str(entry("accessory", look.accessory).get("part", ""))
	if worn_on_face != "" and worn_on_face not in out:
		out.append(worn_on_face)
	var face := entry("face", look.face)
	if face.has("head"):  # a face on a head of its own shape
		out.append("head/" + str(face.head))
	return out


## The meshes of the body that a whole look covers up.
static func hidden(look: Dictionary) -> Array:
	var out: Array = []
	if look.outfit != "":
		out = entry("outfit", look.outfit).get("hides", SHOES).map(func(n: String) -> String: return "Base_" + n)
	var face := entry("face", look.face)
	var bare: bool = look.hair == "" or entry("hair", look.hair).get("ears", true)
	if face.has("head"):  # a head of its own, ears and all
		out.append("Base_Head")
		bare = false
	for ears: String in EARS:
		if not bare or ears != face.get("ears", EARS[0]):
			out.append(ears + "_Head")
	return out


## The pictures a face drawn in layers puts over its skin, as paths under faces/ without ".png":
## {"eyes", "shut", "brows", "mouth", "mark"}, "" for none. A mark goes on any face.
static func features(look: Dictionary) -> Dictionary:
	var out := {"eyes": "", "shut": "", "brows": "", "mouth": "", "mark": ""}
	if entry("face", look.face).get("layers", false):
		out.eyes = "eyes/" + str(look.eye_shape)
		out.shut = out.eyes + "_shut" if entry("eye_shape", look.eye_shape).get("blinks", true) else out.eyes
		out.brows = "brows/" + str(look.brows)
		out.mouth = "mouths/" + str(look.mouth)
	var mark := str(entry("accessory", look.accessory).get("mark", ""))
	if mark != "":
		out.mark = "marks/" + mark
	return out


## The paint for one of the model's flat colours in the hair or beard `of`, when the hair is another
## colour than the one it was made in; else "".
static func shade(look: Dictionary, kind: String, of: String, model_colour: String) -> String:
	var made := entry(kind, of)
	var shades: Dictionary = made.get("shades", {})
	if not shades.has(model_colour) or look.colour in ["", made.own]:
		return ""
	return Color(entry("colour", look.colour).swatch).lightened(shades[model_colour]).to_html(false)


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


## The colours one part can have: the palette, or for a part that glows the ones that shine, each with
## the swatch it is painted with.
static func colours(of: Dictionary) -> Array:
	if not of.get("glows", false):
		return data().palette
	return data().glows.map(func(id: String) -> Dictionary:
		var one := tone(id)
		return {"id": id, "name": one.name, "swatch": one.glow})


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
		var named := tone(colour)
		var swatch := Color(named.get("glow", named.swatch) if one.get("glows", false) else named.swatch)
		var tint: float = 0.0 if at == 0 else -0.22 if at > 0 else float(tints[model_colour])
		return (swatch.lightened(tint) if tint > 0.0 else swatch.darkened(-tint)).to_html(false)
	return ""


## `look` with every part one the player can have: what the game does not know, say from an edited
## save, is the start's.
static func known(look: Variant) -> Dictionary:
	var out := start()
	if not look is Dictionary:
		return out
	for part_name: String in CHOSEN:
		var one := entry(part_name, str(look.get(part_name, "")))
		if not one.is_empty() and one.get("sold", true):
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
