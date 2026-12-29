## A character you can talk to, defined by a file in data/npcs.
class_name Npc
extends RefCounted

var name := ""
var title := ""
var role := ""  # the prompt that says who they are
var voice := ""
var asking := {}  # language -> what they say while the player decides on {item} at {price}
var tools: Array = []  # what they may ask the game to do, as JSON schemas
var handlers := {}     # tool name -> Callable(arguments: Dictionary) -> Dictionary, may await


static func load_file(path: String) -> Npc:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var npc := Npc.new()
	npc.name = data.name
	npc.title = data.title
	npc.role = data.role
	npc.voice = data.voice
	npc.asking = data.get("asking", {})
	npc.tools = data.tools
	return npc


## Runs a tool the character asked for. The game, not the model, decides what happens.
func run_tool(tool: String, arguments: Dictionary) -> Dictionary:
	if not handlers.has(tool):
		return {"error": "there is no such tool"}
	return await handlers[tool].call(arguments)
