## Hold to talk, for one line: records through Engclaw while held, then has it scored.
class_name Recorder
extends Node

signal changed                                             # `busy` is different
signal scored(take: String, score: float, heard: String)
signal failed(code: String, take: String)                  # `take` is "" when nothing was recorded

var api: LocalApi
var busy := ""   # "", "listening" or "scoring"
var _line := ""
var _recording := ""
var _held := false
var _turn := 0   # moves on when a recording is dropped, so that late answers are too


func _init(with_api: LocalApi) -> void:
	api = with_api
	api.event.connect(_on_event)


func press(line: String) -> void:
	if busy != "" or _held:
		return
	_held = true
	_line = line
	_turn += 1
	var turn := _turn
	_state("listening")
	var started := await api.start_take()
	if turn != _turn:
		if started.ok:
			api.stop_take(started.id)
		return
	if not started.ok:
		_fail(started.error)
		return
	_recording = started.id
	if not _held:  # let go while the microphone was opening
		await _finish()


func release() -> void:
	_held = false
	if _recording != "":
		await _finish()


## Forgets whatever is being recorded or scored.
func drop() -> void:
	_turn += 1
	if _recording != "":
		api.stop_take(_recording)
		_recording = ""
	_held = false
	busy = ""


func _finish() -> void:
	var id := _recording
	_recording = ""
	_held = false
	var turn := _turn
	_state("scoring")
	var stopped := await api.stop_take(id)
	if turn != _turn:
		return
	if not stopped.ok:
		_fail(stopped.error)
		return
	if str(stopped.text).strip_edges() == "":
		_fail("NOTHING_HEARD", id)  # there to listen to all the same: the microphone may be why
		return
	var result := await api.score(id, _line)
	if turn != _turn:
		return
	if not result.ok:
		_fail(result.error, id)
		return
	busy = ""
	scored.emit(id, float(result.score), str(result.get("heard", "")).strip_edges())


func _state(state: String) -> void:
	busy = state
	changed.emit()


func _fail(code: String, take := "") -> void:
	busy = ""
	_held = false
	failed.emit(code, take)


## Engclaw stops a recording itself after a minute.
func _on_event(data: Dictionary) -> void:
	if data.get("type") == "recording" and not data.get("on") and _recording != "" and data.get("id") == _recording:
		_finish()
