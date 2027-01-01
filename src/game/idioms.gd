## The rules of idiom spells: which two sayings are the same idiom, what a new spell's stat is, and
## how much of it a cast gives. The AI only says what an idiom means, its type and its animation; the
## numbers are the game's. Types and animations are in data/spells.json. There is no list of idioms:
## players find their own, so registering needs the AI.
class_name Idioms
extends RefCounted

const RULES := "res://data/spells.json"
const MAX_LENGTH := 60   # of an idiom
const MAX_MEANING := 120
const MIN_OWN_WORDS := 2  # a sentence of the player's has at least this many words besides the idiom
## Words that change from one use of an idiom to another.
const LOOSE: Array[String] = ["a", "an", "the", "my", "your", "his", "her", "its", "our", "their",
	"one's", "someone's", "somebody's", "someone", "somebody"]
const IRREGULAR := {"ate": "eat", "eaten": "eat", "began": "begin", "begun": "begin", "bent": "bend",
	"bit": "bite", "bitten": "bite", "blew": "blow", "blown": "blow", "broke": "break", "broken": "break",
	"brought": "bring", "built": "build", "bought": "buy", "came": "come", "caught": "catch",
	"chose": "choose", "chosen": "choose", "drew": "draw", "drawn": "draw", "drove": "drive",
	"driven": "drive", "dug": "dig", "fed": "feed", "fell": "fall", "fallen": "fall", "felt": "feel",
	"flew": "fly", "flown": "fly", "found": "find", "froze": "freeze", "frozen": "freeze", "gave": "give",
	"given": "give", "gone": "go", "went": "go", "got": "get", "gotten": "get", "grew": "grow",
	"grown": "grow", "held": "hold", "hung": "hang", "kept": "keep", "knew": "know", "known": "know",
	"laid": "lay", "lent": "lend", "led": "lead", "lit": "light", "lost": "lose", "made": "make",
	"met": "meet", "paid": "pay", "ran": "run", "rang": "ring", "rode": "ride", "ridden": "ride",
	"rose": "rise", "risen": "rise", "said": "say", "sang": "sing", "sat": "sit", "saw": "see",
	"seen": "see", "sent": "send", "shook": "shake", "shaken": "shake", "shot": "shoot", "slept": "sleep",
	"slid": "slide", "sold": "sell", "sought": "seek", "spent": "spend", "spilt": "spill",
	"spoke": "speak", "spoken": "speak", "stole": "steal", "stolen": "steal", "stood": "stand",
	"stuck": "stick", "swam": "swim", "swung": "swing", "swore": "swear", "sworn": "swear",
	"taught": "teach", "thought": "think", "threw": "throw", "thrown": "throw", "told": "tell",
	"took": "take", "taken": "take", "tore": "tear", "torn": "tear", "woke": "wake", "woken": "wake",
	"won": "win", "wore": "wear", "worn": "wear", "wrote": "write", "written": "write", "feet": "foot",
	"lying": "lie"}

static var _rules := {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	return _rules


## The rules of one type, or {} for a type there is not.
static func type_of(id: String) -> Dictionary:
	for one: Dictionary in rules().types:
		if one.id == id:
			return one
	return {}


## Whether a spell of this type is for the player and all their allies, and not for a monster.
static func for_team(type: String) -> bool:
	return type_of(type).get("team", false)


static func animations(type: String) -> Array:
	return rules().animations.get(type, [])


## `wanted` when it is an animation of this type, and else one of the type's, the same one each time
## for the same idiom.
static func animation(type: String, wanted: String, key: String) -> String:
	var all := animations(type)
	if all.any(func(one: Dictionary) -> bool: return one.id == wanted):
		return wanted
	return "" if all.is_empty() else all[absi(key.hash()) % all.size()].id


## A word without its ending, so that the forms of a word compare as one. It need not be a word.
static func _stem(word: String) -> String:
	var out: String = IRREGULAR.get(word, word)
	if out.length() > 5 and out.ends_with("ing"):
		out = out.left(-3)
	elif out.length() > 4 and (out.ends_with("ied") or out.ends_with("ies")):
		out = out.left(-3) + "y"
	elif out.length() > 4 and out.ends_with("ed"):
		out = out.left(-2)
	elif out.length() > 3 and out.ends_with("s") and not out.ends_with("ss"):
		out = out.left(-1)
	if out.length() > 2 and out.ends_with("e"):
		out = out.left(-1)
	if out.length() > 2 and out[-1] == out[-2]:
		out = out.left(-1)
	return out


static func _stems(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	for word in FishRun.words(line):
		if not word in LOOSE:
			out.append(_stem(word))
	return out


## The same for every form of one idiom: "Spilled the beans" and "spill the beans" give one key.
static func key_of(idiom: String) -> String:
	return " ".join(_stems(idiom))


## Whether `sentence` uses the idiom, in some form, among enough words of its own. Other words may
## come between the idiom's, as in "break the awkward ice". What it means there is for Ivy to judge.
static func used_in(idiom: String, sentence: String) -> bool:
	var said := _stems(sentence)
	var wanted := _stems(idiom)
	var at := 0
	for stem in wanted:
		var found := said.find(stem, at)
		if found < 0:
			return false
		at = found + 1
	return not wanted.is_empty() and FishRun.words(sentence).size() >= FishRun.words(idiom).size() + MIN_OWN_WORDS


## A new spell's stat, anywhere in its type's range.
static func roll(type: String, random := RandomNumberGenerator.new()) -> int:
	var kind := type_of(type)
	return random.randi_range(int(kind.min), int(kind.max))


## What a cast gives of a stat of `stat`: all of it when said well with every word heard.
static func power(idiom: String, stat: int, score: float, heard: String) -> int:
	var share := float(rules().fizzle_share)
	if score >= float(rules().pass_score):
		share = 1.0 if FishRun.missing(idiom, heard).is_empty() else float(rules().missed_share)
	elif score >= float(rules().weak_below):
		share = floorf(score) / 100.0
	return roundi(stat * share)


static func fizzled(score: float) -> bool:
	return score < float(rules().weak_below)


## The stat as it is shown: "342 damage", "attack lowered by 30%".
static func stat_text(type: String, stat: int) -> String:
	if type == "tactics":
		return "attack lowered by %d%%" % stat
	return "%d %s" % [stat, type_of(type).get("stat", "")]
