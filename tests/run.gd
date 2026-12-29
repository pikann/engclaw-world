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
	await _shops()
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
	world.save_path = ""  # the tests never touch the player's save
	world.first_area = "town"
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


## Every shop off the square can be walked into, got around and left again.
func _shops() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	var square := _walkable(world.area, world.area.spawn, 0.25)
	for shop: Array in TownArea.SHOPS:
		var name: String = shop[0]
		world.go_to("town")
		await process_frame
		var found: Array = world.area.doors.filter(func(d: Dictionary) -> bool: return d.to == name)
		check("the square has a door to the " + name, found.size() == 1)
		if found.is_empty():
			continue
		var door: Dictionary = found[0]
		check("the %s door can be walked to" % name, _within(square, door.at, world.DOOR_REACH))
		world.player.position = Vector3(door.at.x, 0, door.at.y)
		world.use()
		await process_frame
		check("the door leads to the " + name, world.area_name == name)
		var at := Vector2(world.player.position.x, world.player.position.z)
		check("arrives on free ground in the " + name, world.area.pushed_out(at).distance_to(at) < 0.01)
		check("does not arrive on the %s door" % name, world.nearby_door().is_empty())

		var floor_of := _walkable(world.area, at, 0.15)
		var cut_off: Array = range(world.area.seats.size()).filter(func(i: int) -> bool:
			return not _within(floor_of, Vector2(world.area.seats[i][0], world.area.seats[i][1]), world.SEAT_REACH))
		check("every seat in the %s can be walked to: %s" % [name, cut_off], cut_off.is_empty())
		var lamps: Daylight = world.area.find_children("*", "Daylight", false, false)[0]
		check("no more lamps than one mesh can take in the " + name, lamps.lamps.size() <= 8)

		var exit: Dictionary = world.area.doors[0]
		check("the way out of the %s can be walked to" % name, _within(floor_of, exit.at, world.DOOR_REACH))
		world.player.position = Vector3(exit.at.x, 0, exit.at.y)
		world.use()
		await process_frame
		check("leaves the %s for the square" % name, world.area_name == "town")
		at = Vector2(world.player.position.x, world.player.position.z)
		check("steps out of the %s on to free ground" % name, _within(square, at, 0.3) and world.area.pushed_out(at).distance_to(at) < 0.01)
		check("does not step out of the %s on to a door" % name, world.nearby_door().is_empty())
	world.queue_free()


## The spots a player can get to from `from`, a step apart.
func _walkable(area: Area, from: Vector2, step: float) -> Dictionary:
	var spots := {Vector2i.ZERO: from}
	var edge: Array[Vector2i] = [Vector2i.ZERO]
	while not edge.is_empty():
		var cell: Vector2i = edge.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if spots.has(next):
				continue
			var p := from + Vector2(next) * step
			if area.pushed_out(p).distance_to(p) < 0.01:
				spots[next] = p
				edge.append(next)
	return spots


func _within(spots: Dictionary, of: Vector2, reach: float) -> bool:
	return spots.values().any(func(p: Vector2) -> bool: return p.distance_to(of) < reach)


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
	world.save_path = ""  # the tests never touch the player's save
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	world.go_to("cafe")
	await process_frame
	var spot: Vector2 = world.area.pushed_out(Vector2(-3.7, -2.6))
	world.player.position = Vector3(spot.x, 0, spot.y)
	check("the barista can be reached", not world.nearby_npc().is_empty())

	var bar: Taskbar = world._taskbar
	var press := func(code: Key) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	for item: Array in Taskbar.ITEMS:
		if item[0] == "home":  # it travels: checked with the yard below
			continue
		await press.call(item[2])
		check("%s opens from its key" % item[1], bar.shown() == item[0])
	var slot: Control = bar.find_child("map", true, false)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = root.get_final_transform() * slot.get_global_rect().get_center()
		Input.parse_input_event(click)
		for i in 3:
			await process_frame
	check("clicking Map opens the map", world.map != null and world.bag == null and bar.held == "map")
	world.close_map()

	var bag_of := Inventory.new()
	bag_of.add("cappuccino", 2)
	bag_of.add("nothing like this")
	check("an unknown item is not added", bag_of.ids() == ["cappuccino"])
	check("items are used up", bag_of.take("cappuccino") and bag_of.take("cappuccino") and not bag_of.take("cappuccino") and bag_of.ids().is_empty())

	await press.call(KEY_I)
	check("I opens the bag", world.bag != null and bar.held == "bag")
	check("a new bag is empty", world.bag.find_child("empty", true, false) != null)
	world.use()
	check("E waits while the bag is open", world.dialog == null)
	await press.call(KEY_I)
	check("I closes it again", world.bag == null and bar.held == "")
	world.inventory.add("cappuccino", 2)
	world.inventory.add("cotton", 3)
	await press.call(KEY_I)
	var screen: BagScreen = world.bag
	check("the first item is picked", screen.picked == "cappuccino")
	screen.show_tab("farm")
	check("a tab shows only its kind", screen.picked == "cotton" and screen.find_child("item_cappuccino", true, false) == null)
	check("material has no action", screen.find_child("action", true, false) == null)
	screen.show_tab("")
	var tap := func(node: Control) -> void:
		var at := node.get_global_rect().get_center()  # the click may replace the node
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = root.get_final_transform() * at
			Input.parse_input_event(click)
			for i in 3:
				await process_frame
	await tap.call(screen.find_child("item_cotton", true, false))
	check("clicking an item picks it", screen.picked == "cotton")
	await tap.call(screen.find_child("item_cappuccino", true, false))
	await press.call(KEY_ENTER)
	check("Enter drinks one", world.inventory.how_many("cappuccino") == 1)
	await press.call(KEY_R)
	for i in 30:
		await process_frame
	check("R says its name", screen._player.stream != null)
	await press.call(KEY_ESCAPE)
	check("Esc closes the bag", world.bag == null)
	await press.call(KEY_I)
	await tap.call(world.bag.find_child("close", true, false))
	check("the Close button closes the bag", world.bag == null)
	await press.call(KEY_TAB)
	check("Tab opens the map", world.map != null and world.map.here == "square" and world.map.picked == "home")
	world.use()
	check("E waits while the map is open", world.dialog == null)
	await press.call(KEY_I)
	check("the bag takes the map's place", world.map == null and world.bag != null)
	await press.call(KEY_TAB)
	check("the map takes the bag's place", world.bag == null and world.map != null)
	await tap.call(world.map.find_child("island_square", true, false))
	check("clicking an island picks it", world.map.picked == "square")
	check("there is no way to where the player already is", world.map.find_child("go", true, false) == null)
	await press.call(KEY_ENTER)
	check("Enter goes nowhere then", world.map != null and world.area_name == "cafe")
	await tap.call(world.map.find_child("plate_home", true, false))
	check("clicking a name picks it", world.map.picked == "home")
	await press.call(KEY_ESCAPE)
	check("Esc closes the map", world.map == null and bar.held == "")
	await press.call(KEY_TAB)
	await tap.call(world.map.find_child("close", true, false))
	check("the Close button closes the map", world.map == null)
	await press.call(KEY_TAB)
	await tap.call(world.map.find_child("go", true, false))
	check("Go there takes the player home", world.area_name == "yard" and world.map == null)
	await press.call(KEY_TAB)
	check("the map knows the player is home", world.map.here == "home" and world.map.picked == "square")
	await press.call(KEY_ENTER)
	check("Enter goes to the square", world.area_name == "town" and world.map == null)
	world.go_to("cafe")
	await process_frame
	world.player.position = Vector3(spot.x, 0, spot.y)
	await press.call(KEY_G)
	world.use()
	await press.call(KEY_I)
	check("the bag stays shut while talking", world.bag == null)
	check("the task bar hides while talking", not bar.visible)
	await press.call(KEY_O)
	check("its keys do nothing then", bar.shown() == "farm")
	world._end_talk()
	check("the task bar returns after the talk", bar.visible)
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

	# Buying from the barista, by voice.
	var shop := Shop.open("cafe")
	check("the menu has prices", shop.menu().items.size() == 4 and shop.menu().items[1] == {"name": "cappuccino", "price": 18})
	check("an item is found as it is said", shop.find("a Matcha latte") == "matcha" and shop.find("a unicorn") == "")
	var buyer := Inventory.open("")
	check("a new player has a few acorns", buyer.acorns == 50)
	var offered: Array[String] = []
	var no := func(id: String, _price: int) -> bool:
		offered.append(id)
		return false
	var yes := func(_id: String, _price: int) -> bool: return true
	var trade_result: Dictionary = await shop.sell("cappuccino", buyer, no)
	check("saying no costs nothing", not trade_result.sold and buyer.acorns == 50 and buyer.ids().is_empty() and offered == ["cappuccino"])
	trade_result = await shop.sell("cake", buyer, yes)
	check("only the menu is sold", not trade_result.sold and trade_result.has("menu"))
	trade_result = await shop.sell("cappuccino", buyer, yes)
	check("a yes buys it", trade_result.sold and trade_result.acorns_left == 32 and buyer.how_many("cappuccino") == 1)
	buyer.acorns = 5
	offered.clear()
	trade_result = await shop.sell("croissant", buyer, no)
	check("too few acorns are told, without asking", not trade_result.sold and buyer.acorns == 5 and offered.is_empty())

	var path := "user://test-save.json"
	for file: String in [path, path + ".damaged"]:
		DirAccess.remove_absolute(file)
	var kept := Inventory.open(path)
	kept.buy("espresso", 12)
	var again := Inventory.open(path)
	check("a saved game is not new", not again.is_new and kept != again)
	check("progress survives a restart", again.acorns == 38 and again.how_many("espresso") == 1)
	for broken: String in ["not json", "[]", '{"acorns": "many", "items": {}}', '{"acorns": 9, "items": {"espresso": "x"}}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		var fresh := Inventory.open(path)
		check("a damaged save starts again: " + broken, fresh.acorns == 50 and fresh.ids().is_empty()
			and FileAccess.get_file_as_string(path + ".damaged") == broken)
	DirAccess.remove_absolute(path + ".damaged")

	var fresh: Node3D = load("res://src/world/world.tscn").instantiate()
	fresh.save_path = ""
	root.add_child(fresh)
	for i in 3:
		await process_frame
	check("a new game starts at home", fresh.area_name == "home")
	var home: Area = fresh.area
	check("the room can be stood in", home.pushed_out(home.spawn).distance_to(home.spawn) < 0.01 and not home.seats.is_empty())
	check("the door can be reached", home.pushed_out(HomeArea.DOOR).distance_to(HomeArea.DOOR) < 0.01)
	fresh.player.position = Vector3(HomeArea.DOOR.x, 0, HomeArea.DOOR.y)
	fresh.use()
	check("the door leads out in front of the house", fresh.area_name == "yard" and fresh.nearby_door().label == "go inside")
	fresh.use()
	check("and back inside", fresh.area_name == "home")
	fresh.go_to("yard")
	var yard: Area = fresh.area
	for place: Vector2 in [YardArea.AT_DOOR, YardArea.DOOR, YardArea.GATE]:
		check("the yard can be walked at %s" % place, yard.pushed_out(place).distance_to(place) < 0.01)
	fresh.player.position = Vector3(YardArea.GATE.x, 0, YardArea.GATE.y)
	fresh.use()
	check("the gate leads to the square", fresh.area_name == "town")
	fresh.go_to("town")
	var home_key := InputEventKey.new()
	home_key.physical_keycode = KEY_H
	home_key.pressed = true
	Input.parse_input_event(home_key)
	for i in 3:
		await process_frame
	check("the Home button goes to the front of the house", fresh.area_name == "yard"
		and Vector2(fresh.player.position.x, fresh.player.position.z).distance_to(YardArea.AT_DOOR) < 0.01)
	root.remove_child(fresh)
	fresh.queue_free()

	var settle := func(until: Callable) -> void:
		for i in 300:
			if until.call():
				return
			await process_frame
	var key := func(code: Key) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	world.use()
	var trade_talk: Conversation = world.dialog.conversation
	await settle.call(func() -> bool: return trade_talk.state == Conversation.State.SPEAKING)
	var order := func(words: String) -> void:
		trade_talk.messages.append({"role": "user", "content": words})
		trade_talk._answer(trade_talk._turn)  # not awaited: it waits for the card
		await settle.call(func() -> bool: return world.card != null)
	var held: int = world.inventory.how_many("cappuccino")
	await order.call("A cappuccino, please.")
	for i in 30:
		await process_frame
	check("the barista asks while the card waits",
		trade_talk.reply == "One cappuccino, that's 18 acorns. Shall I get it for you?" and trade_talk._player.stream != null)
	check("an order shows the confirm card", world.card != null and world.inventory.acorns == 50)
	await key.call(KEY_V)
	check("the trade_talk key waits for the answer", trade_talk.state == Conversation.State.THINKING)
	await key.call(KEY_ENTER)
	await settle.call(func() -> bool: return trade_talk.state == Conversation.State.SPEAKING)
	check("Enter buys it", world.card == null and world.inventory.acorns == 32 and world.inventory.how_many("cappuccino") == held + 1)
	check("the barista hands it over", trade_talk.reply == "Here is your cappuccino. Enjoy!")
	await order.call("An espresso, please.")
	await key.call(KEY_ESCAPE)
	await settle.call(func() -> bool: return trade_talk.state == Conversation.State.SPEAKING)
	check("Esc says not now and stays in the talk", world.dialog != null and world.inventory.acorns == 32 and world.inventory.how_many("espresso") == 0)
	await order.call("A croissant, please.")
	world._end_talk()
	for i in 10:
		await process_frame
	check("leaving buys nothing", world.card == null and world.inventory.acorns == 32)
	world.queue_free()
