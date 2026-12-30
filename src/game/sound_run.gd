## The rules of one sound lesson: listen, say each word, then the sentence. A copy of Engclaw's
## sound-run.ts, held to it by tests; the lessons and numbers come from it through data/sounds.json
## (tools/build_sounds.ts). Engclaw itself says whether the sound was heard in a recording.
class_name SoundRun
extends RefCounted

const FILE := "res://data/sounds.json"

var sound: Dictionary
var stage := "meet"  # then "listen", "say", "boss" and "done"
var rounds: Array = []  # {"words": [String, String], "answer": 0 or 1, the one that is played}
var answers: Array = []  # one bool a round answered
var queue: Array = []  # words still to say; the first is the current one
var misses := 0  # on the current line, since it became current
var attempts := 0  # every checked recording
var scores: Array = []  # of the recordings that passed
var words := 0          # how many this run asks: all of them, or two when the sound is mastered
var review := false     # a mastered sound: two words and the sentence, with no listening
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func sound_of(id: String) -> Dictionary:
	for one: Dictionary in data().sounds:
		if one.id == id:
			return one
	return {}


## "passed", "sound" when the lesson's sound was missed, or "unclear" when only the rest was not.
## `check` is {"total", "hits"}: how often the sound is in the line, and how often it was heard.
static func judge(kind: String, score: float, check: Dictionary) -> String:
	var total := int(check.total)
	var needed := total if kind == "word" else ceili(total * float(data().rules.sentence_hit_ratio))
	if total == 0 or int(check.hits) < needed:
		return "sound"
	return "passed" if score >= float(data().rules.correct_score) else "unclear"


func _init(id: String, random := RandomNumberGenerator.new(), again := false) -> void:
	sound = sound_of(id)
	review = again
	queue = sound.words.duplicate()
	if review:
		queue = []
		var left: Array = sound.words.duplicate()
		for i in int(Farm.data().review_words):
			queue.append(left.pop_at(random.randi_range(0, left.size() - 1)))
	words = queue.size()
	var pairs: Array = sound.pairs.duplicate()
	for i in range(pairs.size() - 1, 0, -1):
		var other := random.randi_range(0, i)
		var kept: Variant = pairs[i]
		pairs[i] = pairs[other]
		pairs[other] = kept
	for i in int(data().rules.listen_rounds):  # every pair is used before any repeats
		var words: Array = pairs[i % pairs.size()].duplicate()
		if random.randf() < 0.5:
			words.reverse()
		rounds.append({"words": words, "answer": random.randi_range(0, 1)})


func start() -> void:
	if stage == "meet":
		stage = "say" if review else "listen"


func answer(choice: int) -> void:
	if stage == "listen" and answers.size() < rounds.size():
		answers.append(choice == int(rounds[answers.size()].answer))


## Leaves the listening once every round is answered.
func to_say() -> void:
	if stage == "listen" and answers.size() == rounds.size():
		stage = "say"


## The text to say now, or "".
func line() -> String:
	match stage:
		"say": return queue[0]
		"boss": return sound.sentence
	return ""


## The current line has passed and waits for `advance`.
func line_done() -> bool:
	if stage == "say":
		return scores.size() > words - queue.size()
	return stage == "boss" and scores.size() > words


func attempt(verdict: String, score: float) -> void:
	if stage not in ["say", "boss"] or line_done():
		return
	attempts += 1
	if verdict == "passed":
		scores.append(score)
	else:
		misses += 1


func advance() -> void:
	if not line_done():
		return
	if stage == "boss":
		stage = "done"
		return
	queue.pop_front()
	misses = 0
	if queue.is_empty():
		stage = "boss"


func can_skip() -> bool:
	return stage == "say" and not line_done() and queue.size() > 1 and misses >= int(data().rules.skip_after_misses)


## Leaves a hard word for later.
func later() -> void:
	if can_skip():
		queue.append(queue.pop_front())
		misses = 0


func listen_score() -> int:
	return answers.count(true)


## 1 to 3, from the listening and from how many tries `lines` lines took.
static func stars_for(listen: int, tries: int, lines: int) -> int:
	var rules: Dictionary = data().rules.stars
	for tier: Array in [[3, rules.three], [2, rules.two]]:
		if listen >= int(tier[1].min_listen) and tries <= lines + int(tier[1].extra_attempts):
			return tier[0]
	return 1


## What a finished lesson earned: {"stars", "avg_score"}, or {} while it runs.
func result() -> Dictionary:
	if stage != "done" or scores.is_empty():
		return {}
	var listened := rounds.size() if review else listen_score()  # a review has nothing to listen to
	return {"stars": stars_for(listened, attempts, words + 1),
		"avg_score": scores.reduce(func(sum: float, s: float) -> float: return sum + s, 0.0) / scores.size()}


## The words said so far, of `words`.
func said() -> int:
	return mini(scores.size(), words)


## Which picture the plant shows: 1 just planted, 2 listening passed, 3 half the words said, 4 all of
## them, 5 the sentence too.
func growth() -> int:
	match stage:
		"done": return 5
		"boss": return 4
		"say":
			if said() * 2 >= words:
				return 3
			return 1 if review else 2
	return 1


## What the plant needs next, for the card over it.
func next_step() -> String:
	match stage:
		"meet": return "meet the sound"
		"listen": return "listen to the words"
		"say": return "say the words"
		"boss": return "say the sentence"
	return "harvest it"


## What the save keeps.
func to_dict() -> Dictionary:
	return {"stage": stage, "rounds": rounds, "answers": answers, "queue": queue, "misses": misses,
		"attempts": attempts, "scores": scores, "words": words, "review": review}


## A lesson as it was saved, or a new one when the save does not fit the lesson any more.
static func from_dict(id: String, saved: Variant) -> SoundRun:
	var run := SoundRun.new(id)
	if not _fits(run.sound, saved):
		return run
	run.stage = saved.stage
	run.review = saved.get("review") == true
	run.rounds = saved.rounds.duplicate(true)
	run.answers = saved.answers.duplicate()
	run.queue = saved.queue.duplicate()
	run.misses = int(saved.misses)
	run.attempts = int(saved.attempts)
	run.scores = saved.scores.duplicate()
	run.words = int(saved.words)
	return run


## Numbers read back from the save are floats, and whole ones before that.
static func _fits(lesson: Dictionary, saved: Variant) -> bool:
	var number := func(v: Variant) -> bool: return v is float or v is int
	if not (saved is Dictionary and saved.get("stage") in ["meet", "listen", "say", "boss", "done"]):
		return false
	if not ["rounds", "answers", "queue", "scores"].all(func(k: String) -> bool: return saved.get(k) is Array):
		return false
	if not ["misses", "attempts", "words"].all(func(k: String) -> bool: return number.call(saved.get(k))):
		return false
	return saved.queue.all(func(word: Variant) -> bool: return word in lesson.words) \
		and (saved.stage != "say" or not saved.queue.is_empty()) and saved.scores.all(number)
