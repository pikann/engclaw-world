## One talk with one character: record, understand, let them reply, play the reply.
## It has no screen of its own; the dialog draws what `changed` reports.
class_name Conversation
extends Node

signal changed

enum State { IDLE, LISTENING, THINKING, SPEAKING, NO_MIC }

const MAX_TOOL_ROUNDS := 4
const KEPT_MESSAGES := 12  # keeps the request small

var api: LocalApi
var npc: Npc
var state := State.IDLE
var reply := ""         # what the character last said
var heard := ""         # what the player last said
var take_id := ""       # the recording behind `heard`, for feedback
var error := ""         # a code from the Local API, or ""
var messages: Array = []
var _language := ""     # what the player is learning, as Engclaw says
var _recording := ""
var _held := false
var _turn := 0          # a newer turn, or leaving, makes older ones stop
var _asked := 0         # tells a late voice that its question is already answered
var _player := AudioStreamPlayer.new()


func _init(with_api: LocalApi, with_npc: Npc) -> void:
	api = with_api
	npc = with_npc


func _ready() -> void:
	add_child(_player)
	_player.finished.connect(_on_voice_finished)
	api.event.connect(_on_event)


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
	return await api.score(take_id, heard)


## The character asks about a purchase, aloud and in the caption, while the confirm card waits.
## The line is the game's own, so it is there at once and always names the right price. It is not
## part of the history: the model hears what came of it from the tool.
func ask_about(item: String, price: int) -> void:
	var lines := npc.asking_free if price == 0 and not npc.asking_free.is_empty() else npc.asking
	var line: String = lines.get(_language, lines.get("en", ""))
	if line == "":
		return
	_asked += 1
	var asked := _asked
	reply = line.format({"item": item, "price": price})
	changed.emit()
	var spoken := await api.speak(reply, npc.voice)
	if asked == _asked and spoken.ok:  # without a voice the caption still asks
		_player.stream = spoken.stream
		_player.play()


## The purchase was answered: the question stops, even if its voice has not arrived yet.
func stop_asking() -> void:
	_asked += 1
	_player.stop()


## Says a sentence, so the player can hear how it sounds.
func say(text: String) -> void:
	var spoken := await api.speak(text, npc.voice)
	if spoken.ok:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.stream = spoken.stream
		player.finished.connect(player.queue_free)
		player.play()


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
		reply = Prompt.spoken(str(result.get("text", "")))
		if reply == "":
			break
		messages.append({"role": "assistant", "content": reply})
		changed.emit()  # the caption shows while the voice is still being made
		var spoken := await api.speak(reply, npc.voice)
		if turn != _turn:
			return
		if not spoken.ok:
			_fail(spoken.error)
			return
		_player.stream = spoken.stream
		_player.play()
		_set_state(State.SPEAKING)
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
		"NOT_FOUND": "This Engclaw is too old for conversations. Update it.",
	}.get(code, "Something went wrong. Try again.")
