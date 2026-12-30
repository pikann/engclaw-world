## How the mouth and tongue move through sounds: Engclaw's articulation.ts, viseme.ts and
## mouth-sync.ts, with the poses and shapes from them in data/articulation.json
## (tools/build_sounds.ts). Poses are flat numbers, so a drawing can ease from one to the next.
class_name Articulation
extends RefCounted

const FILE := "res://data/articulation.json"
const MIN_STEP_MS := 150.0
const SILENCE := 0.04  # quieter than this share of a clip's peak counts as silence
const MIN_LEAD_MS := 150.0  # a closed mouth before a movement, so it is seen to start
const REPLAY_LEAD_MS := 350.0
const AFTER_MS := 400.0  # closed after a replay, before the held pose comes back
const MIN_REPLAY_MS := 900.0  # so that a single sound can be followed

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func clean(phone: String) -> String:
	for mark: String in ["ː", "ˈ", "ˌ", "."]:
		phone = phone.replace(mark, "")
	return phone


## The mouth picture for a sound, or "rest".
static func viseme_for(phone: String) -> String:
	return data().visemes.get(clean(phone), "rest")


static func pose_for(phone: String) -> Dictionary:
	return data().poses.get(clean(phone), data().rest)


## A sound, or a run of them, as parts that each have a mouth shape.
static func split_phones(group: String) -> Array:
	var g := clean(group)
	if data().visemes.has(g):
		return [g]
	if data().compounds.has(g):
		return data().compounds[g]
	var out := []
	var i := 0
	while i < g.length():
		var two := g.substr(i, 2)
		if data().compounds.has(two):
			out.append_array(data().compounds[two])
			i += 2
		elif data().visemes.has(two):
			out.append(two)
			i += 2
		else:
			out.append(g[i])
			i += 1
	return out if not out.is_empty() else [g]


## The sounds of a transcription that can be drawn.
static func ipa_phones(ipa: String) -> Array:
	for mark: String in ["/", "[", "]", "(", ")", " ", ",", ".", "|", "\u035c", "\u0361", "\t", "\n"]:
		ipa = ipa.replace(mark, "")
	return split_phones(ipa).filter(func(p: String) -> bool: return viseme_for(p) != "rest")


static func _closed(ms: float) -> Dictionary:
	return {"phone": "", "viseme": "rest", "pose": data().rest, "ms": ms}


## One frame a sound, two for a diphthong: {"phone", "viseme", "pose", "ms"}.
static func _sounds(phones: Array) -> Array:
	var frames := []
	for group: String in phones:
		for p: String in split_phones(group):
			var parts: Array = data().diphthongs.get(clean(p), [p])
			var ms := maxf(MIN_STEP_MS, data().durations.get(clean(p), data().default_ms)) / parts.size()
			for part: String in parts:
				frames.append({"phone": part, "viseme": viseme_for(p), "pose": pose_for(part), "ms": ms})
	return frames


static func _scaled(frames: Array, total_ms: float) -> Array:
	var sum: float = frames.reduce(func(n: float, f: Dictionary) -> float: return n + f.ms, 0.0)
	if total_ms <= 0.0 or sum <= 0.0:
		return frames
	for f: Dictionary in frames:
		f.ms *= total_ms / sum
	return frames


## The frames of one movement through `phones`. `delay_ms` and `duration_ms` place it on a playing
## clip (-1 when there is none). With `held` it does not stay closed: it comes to rest on the last of
## those sounds, and a movement the player asked for (`asked`) starts from a closed mouth.
static func movement(phones: Array, delay_ms := -1.0, duration_ms := -1.0, held: Array = [], asked := false) -> Array:
	var sounds := _sounds(phones)
	var rest_on := _sounds(held)
	var natural: float = sounds.reduce(func(n: float, f: Dictionary) -> float: return n + f.ms, 0.0)
	asked = asked and not rest_on.is_empty()
	var lead := maxf(delay_ms, 0.0)
	var length := duration_ms
	if asked:
		if delay_ms < 0.0 and duration_ms < 0.0:
			lead = REPLAY_LEAD_MS
			length = maxf(natural, MIN_REPLAY_MS)
		elif lead < MIN_LEAD_MS:
			if length > 0.0:
				length = maxf(MIN_LEAD_MS, length - (MIN_LEAD_MS - lead))
			lead = MIN_LEAD_MS
	var frames := [_closed(lead)] if lead > 0.0 else []
	frames.append_array(_scaled(sounds, length))
	if rest_on.is_empty():
		frames.append(_closed(0))
		return frames
	if asked:
		frames.append(_closed(AFTER_MS))
	var last: Dictionary = rest_on[-1]
	last.ms = 0.0
	frames.append(last)
	return frames


## When the voice in a clip starts and how long it lasts, as {"delay_ms", "duration_ms"}: generated
## speech is padded with silence, and the mouth must not move through it.
static func voiced_span(samples: PackedFloat32Array, rate: float) -> Dictionary:
	var peak := 0.0
	for x in samples:
		peak = maxf(peak, absf(x))
	var from := 0
	var to := samples.size()
	if peak > 0.0:
		while absf(samples[from]) < peak * SILENCE:
			from += 1
		while absf(samples[to - 1]) < peak * SILENCE:
			to -= 1
	return {"delay_ms": from / rate * 1000.0, "duration_ms": (to - from) / rate * 1000.0}
