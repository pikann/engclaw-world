## One of the townsfolk, described by a file in data/npcs: how they look, what they are doing, where
## they work and, for those who talk, what they say and can do.
class_name Npc
extends RefCounted

const FOLDER := "res://data/npcs/"

var file := ""
var name := ""
var look := {}      # see Looks
var action := "Idle"  # the animation they stand about in
var works := {}     # {"at": area name, "place": which staff place of its layout}, or for one out in the open
					# {"at": area name, "spot": [x, z, facing]}; {} for nowhere yet
var title := ""
var role := ""  # the prompt that says who they are; "" for those with nothing to say
var knows_world := false  # whether they are told data/lore.json; the others send the player to them
var voice := {}     # {"id": a voice of Engclaw, "speed": 1 is its own pace, "pitch": 1 is as recorded,
					# "waver": how far the pitch trembles, for the old}
var asking := {}  # language -> what they say while the player decides on {item} at {price}
var asking_free := {}  # the same, for when a voucher pays
var offering := {}     # the same, when they offer {price} for the player's {item}
var shop := ""  # where they serve: "cafe", "barber" or "clothing"
var tools: Array = []  # what they may ask the game to do, as JSON schemas
var phone := {}     # {"role", "tools"}: who they are and what they can do when rung up, for those who can be
var handlers := {}     # tool name -> Callable(arguments: Dictionary) -> Dictionary, may await
var context := Callable()  # () -> String: what the game shows them now, added to what they are told


static func load_file(path: String) -> Npc:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var npc := Npc.new()
	npc.file = path
	npc.name = data.name
	npc.look = data.look
	npc.action = data.get("action", "Idle")
	npc.works = data.get("works", {})
	npc.title = data.get("title", "")
	npc.role = data.get("role", "")
	npc.knows_world = data.get("knows_world", false)
	npc.voice = data.get("voice", {})
	npc.asking = data.get("asking", {})
	npc.asking_free = data.get("asking_free", {})
	npc.offering = data.get("offering", {})
	npc.shop = data.get("shop", "")
	npc.tools = data.get("tools", [])
	npc.phone = data.get("phone", {})
	return npc


## This one as they are on the phone: another prompt, other tools.
func on_the_phone() -> Npc:
	role = phone.get("role", role)
	tools = phone.get("tools", [])
	title = "On the phone"
	shop = ""
	return self


static func everyone() -> Array[Npc]:
	var out: Array[Npc] = []
	for found: String in DirAccess.get_files_at(FOLDER):
		if found.ends_with(".json"):
			out.append(load_file(FOLDER + found))
	return out


## Those who work at a staff place of the area of that name, {place: Npc}.
static func working_at(area: String) -> Dictionary:
	var out := {}
	for npc in everyone():
		if npc.works.get("at") == area and npc.works.has("place"):
			out[int(npc.works.place)] = npc
	return out


## Those who stand at a spot of their own in the area of that name.
static func standing_in(area: String) -> Array[Npc]:
	var out: Array[Npc] = []
	for npc in everyone():
		if npc.works.get("at") == area and npc.works.has("spot"):
			out.append(npc)
	return out


func has_tool(tool: String) -> bool:
	return tools.any(func(one: Dictionary) -> bool: return one.name == tool)


## Runs a tool the character asked for. The game, not the model, decides what happens.
func run_tool(tool: String, arguments: Dictionary) -> Dictionary:
	if not handlers.has(tool):
		return {"error": "there is no such tool"}
	return await handlers[tool].call(arguments)
