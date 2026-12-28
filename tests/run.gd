## Headless tests: godot --headless -s tests/run.gd
extends SceneTree

var _failed := 0
var _checks := 0


func _initialize() -> void:
	_run()


func check(label: String, ok: bool) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL ", label)


func _run() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var port := fake.start()
	var api := LocalApi.new()
	root.add_child(api)

	check("no server is an error", (await api.status()).error == "UNREACHABLE")

	api.open(port, fake.token)
	var events: Array[Dictionary] = []
	api.event.connect(func(data: Dictionary) -> void: events.append(data))
	for i in 200:
		if api.is_listening():
			break
		await process_frame
	check("the events socket opens", api.is_listening())

	var status := await api.status()
	check("status", status.ok and status.language == "en" and status.models.score)

	var started := await api.start_take()
	check("a recording starts", started.ok and started.id != "")
	check("only one recording at a time", (await api.start_take()).error == "ALREADY_RECORDING")
	var take := await api.stop_take(started.id)
	check("transcription", take.ok and take.text == fake.heard)
	for i in 30:
		await process_frame
	check("recording events", events.size() == 2 and events[0].on and not events[1].on)

	var result := await api.score(started.id, "Could I have a coffee, please?")
	check("score", result.ok and result.score == 82)
	check("unknown recording", (await api.score("00000000-0000-4000-8000-999999999999", "hi")).error == "NO_TAKE")

	var spoken := await api.speak("Here you are.")
	check("speech is playable", spoken.ok and absf(spoken.stream.get_length() - 0.5) < 0.01)

	fake.fail_with = "MODEL_MISSING"
	check("errors keep their code", (await api.speak("hi")).error == "MODEL_MISSING")
	fake.fail_with = ""

	var stranger := LocalApi.new()
	root.add_child(stranger)
	stranger.open(port, "wrong")
	check("a wrong token is refused", (await stranger.status()).error == "FORBIDDEN")

	OS.set_environment("ENGCLAW_API_PORT", "4321")
	OS.set_environment("ENGCLAW_API_TOKEN", "secret")
	check("server from the environment", LocalApi.find_server() == {"port": 4321, "token": "secret"})
	OS.set_environment("ENGCLAW_API_PORT", "")
	OS.set_environment("ENGCLAW_LOCAL_API_FILE", "")
	check("no server without Engclaw", LocalApi.find_server().is_empty())

	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed else 0)
