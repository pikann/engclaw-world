## One talk's worth of registering a spell with Ivy, in two steps the game holds her to: she asks
## whether the idiom is new, and then registers it once the player has used it in a sentence of their
## own, said after that. The game rolls the stat and keeps the spell.
class_name Registration
extends RefCounted

var inventory: Inventory
## What the player last said, and the recording it came from: {"take", "text"}.
var said := Callable()
var random := RandomNumberGenerator.new()
var _asked := {}  # idiom key -> the recording that was the latest when it was asked about


func _init(with_inventory: Inventory, with_said: Callable) -> void:
	inventory = with_inventory
	said = with_said


## The `check_idiom` tool.
func check(arguments: Dictionary) -> Dictionary:
	var idiom := str(arguments.get("idiom", "")).strip_edges().to_lower()
	var type := str(arguments.get("type", "")).to_lower()
	var wrong := _wrong(idiom, type)
	if wrong != "":
		return {"ok": false, "reason": wrong}
	var key := Idioms.key_of(idiom)
	var old := inventory.spell(key)
	if not old.is_empty():
		return {"ok": false, "reason": "already in their spell book", "idiom": old.idiom,
			"type": old.type, "stat": Idioms.stat_text(old.type, old.stat)}
	# Only the first asking counts: asked again about the sentence itself, that sentence still serves.
	if not _asked.has(key):
		_asked[key] = said.call().take
	var meaning := str(arguments.get("meaning", "")).strip_edges().left(Idioms.MAX_MEANING)
	return {"ok": true, "idiom": idiom, "meaning": meaning, "type": type, "animations": Idioms.animations(type),
		"next": "Ask them to use it in a sentence of their own. Do not register it yet."}


## The `register_spell` tool.
func register(arguments: Dictionary) -> Dictionary:
	var idiom := str(arguments.get("idiom", "")).strip_edges().to_lower()
	var type := str(arguments.get("type", "")).to_lower()
	var meaning := str(arguments.get("meaning", "")).strip_edges().left(Idioms.MAX_MEANING)
	var wrong := _wrong(idiom, type)
	if wrong != "":
		return {"registered": false, "reason": wrong}
	var key := Idioms.key_of(idiom)
	if not inventory.spell(key).is_empty():
		return {"registered": false, "reason": "already in their spell book"}
	if not _asked.has(key):
		return {"registered": false, "reason": "call check_idiom first"}
	var now: Dictionary = said.call()
	if now.take == _asked[key] or not Idioms.used_in(idiom, now.text):
		return {"registered": false,
			"reason": "they have not used the idiom in a sentence of their own yet: ask them to"}
	if meaning == "":
		return {"registered": false, "reason": "say what it means"}
	var spell := {"idiom": idiom, "meaning": meaning, "type": type, "stat": Idioms.roll(type, random),
		"animation": Idioms.animation(type, str(arguments.get("animation", "")), key)}
	inventory.add_spell(spell)
	_asked.erase(key)
	return {"registered": true, "idiom": idiom, "type": type, "stat": Idioms.stat_text(type, spell.stat)}


func _wrong(idiom: String, type: String) -> String:
	if Idioms.key_of(idiom) == "" or idiom.length() > Idioms.MAX_LENGTH or idiom.split(" ", false).size() < 2:
		return "that is not an idiom: an idiom is a short phrase of two words or more"
	if Idioms.type_of(type).is_empty():
		return "the type must be one of strike, guard, support or tactics"
	return ""
