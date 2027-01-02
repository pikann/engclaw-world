## One talk with one character: record, understand, let them reply, play the reply.
## It has no screen of its own; the dialog draws what `changed` reports.
class_name Conversation
extends Node

signal changed
signal scored  # the score asked for has come

enum State { IDLE, LISTENING, THINKING, SPEAKING, NO_MIC }

const MAX_TOOL_ROUNDS := 4
const KEPT_MESSAGES := 12  # keeps the request small
const WAVER_HZ := 5.5       # how fast an old voice trembles

var api: LocalApi
var npc: Npc
var state := State.IDLE
var reply := ""         # what the character last said
var heard := ""         # what the player last said
var take_id := ""       # the recording behind `heard`, for feedback
var error := ""         # a code from the Local API, or ""
var _scored_take := ""  # the recording whose score is asked for, or here
var _score := {}        # what Engclaw answered for it; {} while it works
var messages: Array = []
var _language := ""     # what the player is learning, as Engclaw says
var _recording := ""
var _held := false
var _turn := 0          # a newer turn, or leaving, makes older ones stop
var _asked := 0         # tells a late voice that its question is already answered
var _player := AudioStreamPlayer.new()
var _aside := AudioStreamPlayer.new()  # the player's own sentence, said or played back
var _pitch := 1.0       # how far the character's voice is raised or lowered


func _init(with_api: LocalApi, with_npc: Npc) -> void:
	api = with_api
	npc = with_npc


func _ready() -> void:
	_pitch = float(npc.voice.get("pitch", 1.0))
	_player.pitch_scale = _pitch
	add_child(_player)
	add_child(_aside)
	_player.finished.connect(_on_voice_finished)
	api.event.connect(_on_event)


func _process(_delta: float) -> void:
	var waver := float(npc.voice.get("waver", 0.0))
	if waver > 0.0 and _player.playing:
		_player.pitch_scale = _pitch * (1.0 + waver * sin(TAU * WAVER_HZ * Time.get_ticks_msec() / 1000.0))


## The character opens the talk.
func greet() -> void:
	_turn += 1
	await _answer(_turn)


## The talk key went down.
func press() -> void:
	if state == State.LISTENING or _held:
		return
	_held = true
	_turn += 1  # talking interrupts whatever the character was doing
	var turn := _turn
	_player.stop()
	_aside.stop()  # it must not be heard by the microphone
	error = ""
	_set_state(State.LISTENING)
	var started := await api.start_take()
	if turn != _turn:
		if started.ok:
			api.stop_take(started.id)
		return
	if not started.ok:
		_held = false
		_fail(started.error)
		return
	_recording = started.id
	# The key may have been let go while the microphone was opening.
	if not _held:
		await _finish()


## The talk key came up.
func release() -> void:
	_held = false
	if _recording != "":
		await _finish()


func replay() -> void:
	if _player.stream and state in [State.IDLE, State.SPEAKING]:
		_player.play()
		_set_state(State.SPEAKING)


## Ends the talk: nothing keeps recording or playing.
func leave() -> void:
	_turn += 1
	_held = false
	_player.stop()
	if _recording != "":
		api.stop_take(_recording)
		_recording = ""


## Pronunciation of the last thing the player said.
func feedback() -> Dictionary:
	if take_id == "":
		return {"ok": false, "error": "NO_TAKE"}
	var take := take_id
	_ask_score()
	while _scored_take == take and _score.is_empty():
		await scored
	if _scored_take != take:  # they have said something else since
		return {"ok": false, "error": "NO_TAKE"}
	var result := _score
	if not result.ok:
		_scored_take = ""  # ask again next time
	return result


## Has Engclaw score the last recording, once. It is asked for while the reply plays, so that it is
## mostly there by the time the player wants it, and the reply is not kept waiting for it.
func _ask_score() -> void:
	if take_id == "" or take_id == _scored_take:
		return
	var take := take_id
	_scored_take = take
	_score = {}
	var result := await api.score(take, heard)
	if _scored_take == take:
		_score = result
	scored.emit()


## The character asks about a purchase, aloud and in the caption, while the confirm card waits.
## The line is the game's own, so it is there at once and always names the right price. It is not
## part of the history: the model hears what came of it from the tool.
## `price` is acorns, or for what costs something else, the words for it.
func ask_about(item: String, price: Variant, earning := false) -> void:
	var lines := npc.offering if earning else npc.asking_free if price is int and price == 0 and not npc.asking_free.is_empty() \
		else npc.asking
	var line: String = lines.get(_language, lines.get("en", ""))
	if line == "":
		return
	_asked += 1
	var asked := _asked
	var question := line.format({"item": item, "price": price})
	var spoken := await _voiced(question)
	if asked != _asked:
		return
	reply = question  # the caption comes with the voice; without a voice it still asks
	changed.emit()
	if spoken.ok:
		_player.stream = spoken.stream
		_player.play()


## The purchase was answered: the question stops, even if its voice has not arrived yet.
func stop_asking() -> void:
	_asked += 1
	_player.stop()


## Says a sentence, so the player can hear how it sounds: in their practice voice, the one they are
## scored against, not the character's. Gives the clip that started, or null.
func say(text: String) -> AudioStream:
	return _play_aside(await api.speak(text))


## Plays the player's own recording of what they last said.
func play_mine() -> AudioStream:
	if take_id == "":
		return null
	return _play_aside(await api.take_audio(take_id))


func _play_aside(result: Dictionary) -> AudioStream:
	if not result.ok or state == State.LISTENING:
		return null
	_player.stop()
	_on_voice_finished()
	_aside.stream = result.stream
	_aside.play()
	return result.stream


## `text` in the character's own voice. The player raises or lowers it by the voice's pitch, which
## also changes the pace, so the pace asked for makes up for that.
func _voiced(text: String) -> Dictionary:
	var pace := float(npc.voice.get("speed", 1.0)) / _pitch
	return await api.speak(text, str(npc.voice.get("id", "")), snappedf(pace, 0.01))


func _finish() -> void:
	var id := _recording
	_recording = ""
	_held = false
	var turn := _turn
	_set_state(State.THINKING)
	var take := await api.stop_take(id)
	if turn != _turn:
		return
	if not take.ok:
		_fail(take.error)
		return
	if str(take.text).strip_edges() == "":
		_fail("NOTHING_HEARD")
		return
	take_id = id
	heard = take.text
	messages.append({"role": "user", "content": heard})
	await _answer(turn)


func _answer(turn: int) -> void:
	_set_state(State.THINKING)
	if _language == "":
		var status := await api.status()
		if turn != _turn:
			return
		_language = str(status.get("language", "en"))
	for round in MAX_TOOL_ROUNDS:
		var sent := Prompt.history(messages, KEPT_MESSAGES)
		var result := await api.chat(Prompt.system(npc, _language), sent, npc.tools)
		if turn != _turn:
			return
		if not result.ok:
			_fail(result.error)
			return
		if result.has("toolCall"):
			var call: Dictionary = result.toolCall
			var arguments: Variant = call.get("arguments", {})
			var outcome: Dictionary = await npc.run_tool(str(call.name), arguments if arguments is Dictionary else {})
			# Both together, after the tool ran: what it did is remembered even if the turn moved on,
			# and the history never holds a call without its result.
			messages.append({"role": "assistant", "toolCall": call})
			messages.append({"role": "tool", "toolCallId": call.id, "result": outcome})
			if turn != _turn:
				return
			continue
		var line := Prompt.spoken(str(result.get("text", "")))
		if line == "":
			break
		var spoken := await _voiced(line)
		if turn != _turn:
			return  # interrupted before they could say it: it was never said
		reply = line  # the caption comes with the voice
		messages.append({"role": "assistant", "content": reply})
		if not spoken.ok:
			_fail(spoken.error)
			return
		_player.stream = spoken.stream
		_player.play()
		_set_state(State.SPEAKING)
		_ask_score()
		return
	_fail("FAILED")


func _on_voice_finished() -> void:
	if state == State.SPEAKING:
		_set_state(State.IDLE)


## Engclaw stops a recording itself after a minute.
func _on_event(data: Dictionary) -> void:
	if data.get("type") == "recording" and not data.get("on") and data.get("id") == _recording and _recording != "":
		_finish()


func _fail(code: String) -> void:
	error = code
	_set_state(State.NO_MIC if code == "MIC_DENIED" else State.IDLE)


func _set_state(next: State) -> void:
	state = next
	changed.emit()


## An error code in words the player can act on.
static func explain(code: String) -> String:
	return {
		"NO_PROVIDER": "No AI is set up. Choose one in Engclaw under Settings.",
		"QUOTA_EXCEEDED": "Your AI allowance is used up. Check your plan in Engclaw.",
		"UNAUTHORIZED": "Your AI sign-in was refused. Sign in again in Engclaw.",
		"RATE_LIMITED": "Too many requests at once. Wait a moment and try again.",
		"BUSY": "Engclaw is still working. Try again in a moment.",
		"TIMEOUT": "The reply took too long. Try again.",
		"MIC_DENIED": "Engclaw may not use the microphone. Allow it in your computer's settings.",
		"MODEL_MISSING": "The speech models are missing. Download them in Engclaw.",
		"TOO_SHORT": "That was too short. Hold V while you speak.",
		"NOTHING_HEARD": "I didn't catch anything. Hold V and try again.",
		"ALREADY_RECORDING": "Another recording is running in Engclaw.",
		"UNREACHABLE": "The game is not connected to Engclaw.",
		"OLD_ENGCLAW": "This Engclaw is too old for lessons. Update it.",
		"NOT_FOUND": "This Engclaw is too old for conversations. Update it.",
	}.get(code, "Something went wrong. Try again.")
