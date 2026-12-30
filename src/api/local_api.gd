## Client for Engclaw's Local API: recording, transcription, scoring and speech.
## Engclaw owns the microphone and the models; the game only asks for results.
## Every call returns {"ok": true, ...} or {"ok": false, "error": CODE, "message": text}.
class_name LocalApi
extends Node

## A message from Engclaw, such as {"type": "recording", "on": false, "id": ...}.
signal event(data: Dictionary)

const TIMEOUT_SECONDS := 60.0

var _port := 0
var _token := ""
var _socket: WebSocketPeer


## Where Engclaw is listening, taken from the environment. Returns {} when the game was started
## without Engclaw. ENGCLAW_LOCAL_API_FILE is the file an unpackaged Engclaw writes for development.
static func find_server() -> Dictionary:
	var port := OS.get_environment("ENGCLAW_API_PORT").to_int()
	var token := OS.get_environment("ENGCLAW_API_TOKEN")
	var file := OS.get_environment("ENGCLAW_LOCAL_API_FILE")
	if port <= 0 and file != "" and FileAccess.file_exists(file):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if data is Dictionary:
			port = int(data.get("port", 0))
			token = str(data.get("token", ""))
	return {"port": port, "token": token} if port > 0 and token != "" else {}


## Uses the server on this computer and listens for its events.
func open(port: int, token: String) -> void:
	_port = port
	_token = token
	_socket = WebSocketPeer.new()
	_socket.handshake_headers = PackedStringArray(["Authorization: Bearer " + _token])
	_socket.connect_to_url("ws://127.0.0.1:%d/v1/events" % _port)


func is_listening() -> bool:
	return _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN


## Version, learning language, which speech models are installed and microphone access.
func status() -> Dictionary:
	return await _json(HTTPClient.METHOD_GET, "/v1/status")


## Starts recording. Returns {"id": ...}.
func start_take() -> Dictionary:
	return await _json(HTTPClient.METHOD_POST, "/v1/takes")


## Stops recording. Returns {"id", "text", "seconds", "peak"}.
func stop_take(id: String) -> Dictionary:
	return await _json(HTTPClient.METHOD_DELETE, "/v1/takes/" + id)


## Scores a finished recording against a text. Returns {"score", "heard", "wordsWithErrors"}, and
## "mistakes": [{"position", "word", "expected", "heard"}] for the sounds that came out as others, and
## with `sound`, a phone, also "sound": {"total", "hits", "heardInstead", "missedWords"}. An Engclaw
## without ENGC-361 leaves both out.
func score(id: String, text: String, sound := "") -> Dictionary:
	var body := {"text": text}
	if sound != "":
		body["sound"] = sound
	return await _json(HTTPClient.METHOD_POST, "/v1/takes/%s/score" % id, body)


## One turn with the AI provider: {"text"}, or {"toolCall": {"id", "name", "arguments"}} to run first.
## `messages` are {"role": "user"|"assistant", "content"}, {"role": "assistant", "toolCall"} or
## {"role": "tool", "toolCallId", "result"}. Needs ENGC-345 in Engclaw.
func chat(system: String, messages: Array, tools: Array) -> Dictionary:
	var body := {"system": system, "messages": messages, "tools": tools}
	return await _json(HTTPClient.METHOD_POST, "/v1/chat", body)


## The sounds of each word of a line: {"words": [{"word", "phones"}]}. Needs ENGC-361 in Engclaw.
func phonemize(text: String) -> Dictionary:
	return await _json(HTTPClient.METHOD_POST, "/v1/phonemize", {"text": text})


## Returns {"stream": AudioStreamWAV} with the text spoken, by `voice` (else the player's practice
## voice) at `speed` times its own pace. An Engclaw without ENGC-378 ignores both.
func speak(text: String, voice := "", speed := 1.0) -> Dictionary:
	var body := {"text": text}
	if voice != "":
		body["voice"] = voice
	if speed != 1.0:
		body["speed"] = speed
	return _audio(await _send(HTTPClient.METHOD_POST, "/v1/speak", body))


## The player's own finished recording: {"stream": AudioStreamWAV}. Needs ENGC-361 in Engclaw.
func take_audio(id: String) -> Dictionary:
	return _audio(await _send(HTTPClient.METHOD_GET, "/v1/takes/%s/audio" % id))


func _audio(reply: Dictionary) -> Dictionary:
	if not reply.ok:
		return reply
	var stream := AudioStreamWAV.load_from_buffer(reply.body)
	if stream == null:
		return _failure("BAD_REPLY", "the audio could not be read")
	return {"ok": true, "stream": stream}


func _process(_delta: float) -> void:
	if _socket == null:
		return
	_socket.poll()
	while _socket.get_available_packet_count() > 0:
		var data: Variant = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if data is Dictionary:
			event.emit(data)


func _json(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	var reply := await _send(method, path, body)
	if not reply.ok:
		return reply
	var data: Variant = JSON.parse_string(reply.body.get_string_from_utf8())
	if not data is Dictionary:
		return _failure("BAD_REPLY", "Engclaw sent something unreadable")
	data["ok"] = true
	return data


func _send(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	if _port <= 0:
		return _failure("UNREACHABLE", "Engclaw is not connected")
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT_SECONDS
	add_child(request)
	var headers := PackedStringArray(["Authorization: Bearer " + _token])
	if body != null:
		headers.append("Content-Type: application/json")
	var url := "http://127.0.0.1:%d%s" % [_port, path]
	var started := request.request(url, headers, method, "" if body == null else JSON.stringify(body))
	if started != OK:
		request.queue_free()
		return _failure("UNREACHABLE", "the request could not be sent")
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return _failure("UNREACHABLE", "Engclaw did not answer")
	if result[1] != 200:
		var error: Variant = JSON.parse_string(result[3].get_string_from_utf8())
		if not error is Dictionary:
			error = {}
		var failure := _failure(str(error.get("error", "FAILED")), str(error.get("message", "")))
		if error.has("modelId"):
			failure["modelId"] = error.modelId
		return failure
	return {"ok": true, "body": result[3]}


func _failure(code: String, message: String) -> Dictionary:
	return {"ok": false, "error": code, "message": message}
