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
	await _talking()

	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed else 0)


func _walking() -> void:
	var box := [[-1.0, 1.0, -1.0, 1.0]]
	var room := [-5.0, 5.0, -5.0, 5.0]
	check("walls hold", is_equal_approx(Walking.pushed_out(Vector2(9, 0), [], [], room).x, 5.0 - Walking.BODY))
	var turned := [[-2.0, 2.0, -0.5, 0.5, 0.0, 0.0, PI / 2]]  # a long thing, turned to lie along z
	check("turned furniture holds", absf(Walking.pushed_out(Vector2(0.4, 1.5), [], turned, room).x) >= 0.5 + Walking.BODY - 0.001)
	check("beside turned furniture is free", Walking.pushed_out(Vector2(1.5, 0), [], turned, room) == Vector2(1.5, 0))
	check("furniture holds", Walking.pushed_out(Vector2(0.9, 0), [], box, room).x >= 1.0 + Walking.BODY - 0.001)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	check("the game starts in the town square", world.area_name == "town")
	check("noon is daylight", Daylight.evening(12.0) == 0.0)
	check("night is evening light", Daylight.evening(22.0) == 1.0 and Daylight.evening(2.0) == 1.0)
	check("dusk and dawn are in between", Daylight.evening(18.0) > 0.0 and Daylight.evening(18.0) < 1.0 and Daylight.evening(6.0) > 0.0)
	check("the clock reads an hour of the day", Daylight.now() >= 0.0 and Daylight.now() < 24.0)

	var from: Vector3 = world.player.position
	world.walk(Vector2.RIGHT, false, 0.5)
	var walked: float = world.player.position.x - from.x
	check("walking moves", walked > 0.5 and world.player.animation() == "Walk")
	from = world.player.position
	world.walk(Vector2.RIGHT, true, 0.5)
	check("running is faster", world.player.position.x - from.x > walked and world.player.animation() == "Run")

	var shop: Dictionary = world.area.buildings[0]
	var walls: AABB = shop.boxes[0]
	var front := walls.get_center() * Vector3(1, 0, 1) + Vector3(0, 0.6, walls.size.z / 2 + 0.5)
	var door_side: Vector3 = shop.frame * front
	world.area.clear_view(door_side, shop.frame * (front + Vector3(0, 3, -9)))
	check("a shop in the way is cut down", shop.cut and not shop.meshes.is_empty() and not shop.meshes[0].visible)
	world.area.clear_view(door_side, shop.frame * (front + Vector3(0, 3, 9)))
	check("a shop behind the player stays whole", not shop.cut and shop.meshes[0].visible)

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
	var inside: Daylight = world.area.find_children("*", "Daylight", false, false)[0]
	inside.show_hour(12.0)
	var noon := inside.lamps.map(func(l: OmniLight3D) -> float: return l.light_energy)
	inside.show_hour(22.0)
	check("the café turns its lamps up at night", range(noon.size()).all(func(i: int) -> bool: return inside.lamps[i].light_energy > noon[i]))
	check("no more lamps than one mesh can take", inside.lamps.size() <= 8)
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


func _talking() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var api := LocalApi.new()
	root.add_child(api)
	api.open(fake.start(), fake.token)
	var npc := Npc.load_file("res://data/npcs/mia.json")
	var asked := [0]
	npc.handlers["get_menu"] = func(_arguments: Dictionary) -> Dictionary:
		asked[0] += 1
		return {"items": [{"name": "cappuccino", "price": 18}]}
	var talk := Conversation.new(api, npc)
	root.add_child(talk)

	await talk.greet()
	check("the character greets with voice and words", talk.state == Conversation.State.SPEAKING and talk.reply.begins_with("Hi"))

	await talk.press()
	check("holding the key listens", talk.state == Conversation.State.LISTENING)
	await talk.release()
	check("releasing gets a reply", talk.heard == fake.heard and talk.state == Conversation.State.SPEAKING)
	check("the tool ran and its result was used", asked[0] == 1 and "cappuccino for 18 acorns" in talk.reply)
	var result := await talk.feedback()
	check("feedback scores what was said", result.ok and result.score == 82)

	talk.press()
	await talk.release()  # let go before the microphone opened
	for i in 120:
		if talk.state == Conversation.State.SPEAKING:
			break
		await process_frame
	check("a quick tap leaves no recording running", talk.state == Conversation.State.SPEAKING)

	for code in ["NO_PROVIDER", "QUOTA_EXCEEDED", "MIC_DENIED"]:
		fake.fail_with = code
		await talk.press()
		if talk.state == Conversation.State.LISTENING:
			await talk.release()
		check(code + " is explained", talk.error == code and not Conversation.explain(code).begins_with("Something"))
	check("a refused microphone shows", talk.state == Conversation.State.NO_MIC)
	fake.fail_with = ""
	talk.leave()

	var system := Prompt.system(npc, "en")
	check("the prompt is the game's: character, language and level",
		system.begins_with(npc.role) and "English" in system and "A2" in system and not "{" in system)
	var call := {"id": "c", "name": "get_menu", "arguments": {}}
	var cut := Prompt.history([{"role": "assistant", "toolCall": call},
		{"role": "tool", "toolCallId": "c", "result": {}}, {"role": "assistant", "content": "Hello"}], 2)
	check("a cut history keeps no orphan result and starts with the player",
		cut.map(func(m: Dictionary) -> String: return m.role) == ["user", "assistant"])
	check("markup is not said aloud",
		Prompt.spoken("<think>hm</think> **Here** you are. <tool_call>{}") == "Here you are.")
	check("a long reply fits the voice", Prompt.spoken("Very good. ".repeat(60)).length() <= 500)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.go_to("cafe")
	await process_frame
	var spot: Vector2 = world.area.pushed_out(Vector2(-3.7, -2.6))
	world.player.position = Vector3(spot.x, 0, spot.y)
	check("the barista can be reached", not world.nearby_npc().is_empty())
	world.use()
	check("E starts a talk", world.dialog != null)
	var dialog: Dialog = world.dialog
	dialog.toggle_captions()
	check("captions can be hidden", not dialog.captions)
	for i in 30:
		await process_frame
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	for i in 5:
		await process_frame
	check("Esc leaves the talk", world.dialog == null)
	world.queue_free()
