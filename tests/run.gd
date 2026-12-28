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

	await _walking()

	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed else 0)


func _walking() -> void:
	var box := [[-1.0, 1.0, -1.0, 1.0]]
	var room := [-5.0, 5.0, -5.0, 5.0]
	check("walls hold", is_equal_approx(Walking.pushed_out(Vector2(9, 0), [], [], room).x, 5.0 - Walking.BODY))
	check("furniture holds", Walking.pushed_out(Vector2(0.9, 0), [], box, room).x >= 1.0 + Walking.BODY - 0.001)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	check("the game starts in the town square", world.area_name == "town")

	var from: Vector3 = world.player.position
	world.walk(Vector2.RIGHT, false, 0.5)
	var walked: float = world.player.position.x - from.x
	check("walking moves", walked > 0.5 and world.player.animation() == "Walk")
	from = world.player.position
	world.walk(Vector2.RIGHT, true, 0.5)
	check("running is faster", world.player.position.x - from.x > walked and world.player.animation() == "Run")

	for target in ["cafe", "town"]:
		var door: Dictionary = world.area.doors[0]
		check("the door can be stood at", world.area.pushed_out(door.at).distance_to(door.at) < world.DOOR_REACH)
		world.player.position = Vector3(door.at.x, 0, door.at.y)
		world.use()
		await process_frame
		check("the door leads to the " + target, world.area_name == target)
		var at := Vector2(world.player.position.x, world.player.position.z)
		check("arrives on free ground", world.area.pushed_out(at).distance_to(at) < 0.01)
		check("does not arrive on a door", world.nearby_door().is_empty())

	for name in ["town", "cafe"]:
		world.go_to(name)
		await process_frame
		var out_of_reach: Array = range(world.area.seats.size()).filter(func(i: int) -> bool:
			var at := Vector2(world.area.seats[i][0], world.area.seats[i][1])
			for step in 16:
				var near := at + Vector2.from_angle(TAU * step / 16) * 0.6
				if world.area.pushed_out(near).distance_to(at) < world.SEAT_REACH:
					return false
			return true)
		check("every seat in the %s can be reached" % name, not world.area.seats.is_empty() and out_of_reach.is_empty())

	world.go_to("cafe")
	await process_frame
	var past_counter := Vector2(-5.2, -0.3)  # just beyond the end of the cake case
	check("the floor past the counter's end is free", world.area.pushed_out(past_counter).distance_to(past_counter) < 0.01)

	var free := 0
	while world.area.taken.has(free):
		free += 1
	var seat: Array = world.area.seats[free]
	world.player.position = Vector3(seat[0], 0, seat[1])
	world.use()
	check("sits down", world.seat >= 0 and world.player.animation() == "Sit")
	world.walk(Vector2.DOWN, false, 0.1)
	check("walking stands up", world.seat == -1 and world.player.animation() == "Walk")
	world.queue_free()
