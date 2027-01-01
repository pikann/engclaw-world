## What the AI provider is told: the rules every character follows (data/rules.json), what the
## one who knows the world is told (data/lore.json), and how the history
## and the reply are tidied. Engclaw passes all of it on as it is.
class_name Prompt
extends RefCounted

const RULES := "res://data/rules.json"
const LORE := "res://data/lore.json"
const LANGUAGES := {"en": "English", "zh": "Mandarin Chinese, written in Simplified characters"}
const MAX_SPOKEN := 500  # what /v1/speak takes
const MAX_SYSTEM := 8000  # what /v1/chat takes


static func _rules() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RULES))


## The system prompt for one character, for a player learning `language`.
static func system(npc: Npc, language: String) -> String:
	var rules := _rules()
	var values := {"language": LANGUAGES.get(language, language), "level": rules.level}
	var lines: Array = [npc.role] + rules.system.map(func(line: String) -> String: return line.format(values))
	if npc.knows_world:
		var lore: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LORE))
		lines += lore.history + lore.guide + [lore.unknown]
	else:
		lines.append(rules.ask_quill)
	if npc.context.is_valid():
		lines.append(npc.context.call())  # read anew each turn: the player may have clicked something
	return "\n".join(lines.filter(func(line: String) -> bool: return line != ""))


## The newest `keep` messages, as a provider will take them: a tool result never without its call,
## and the player first. When they have said nothing yet, the character is asked to open the talk.
static func history(messages: Array, keep: int) -> Array:
	var sent := messages.slice(maxi(0, messages.size() - keep))
	while not sent.is_empty() and sent[0].role == "tool":
		sent.pop_front()
	if sent.is_empty() or sent[0].role != "user":
		sent.push_front({"role": "user", "content": _rules().opening})
	return sent


## A reply that can be shown and said aloud: no thinking or tool markup, and not too long.
static func spoken(reply: String) -> String:
	var markup := RegEx.create_from_string("<(think|thought|tool_call)>[\\s\\S]*?(</\\1>|$)")
	var text := markup.sub(reply, " ", true)
	for mark in ["*", "_", "`", "#"]:
		text = text.replace(mark, "")
	text = RegEx.create_from_string("\\s+").sub(text, " ", true).strip_edges()
	if text.length() <= MAX_SPOKEN:
		return text
	var cut := text.left(MAX_SPOKEN)
	var end := maxi(cut.rfind("."), maxi(cut.rfind("?"), cut.rfind("!")))
	return cut.left(end + 1) if end > 0 else cut
