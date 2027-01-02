## Headless tests: godot --headless -s tests/run.gd
extends SceneTree

var _failed := 0
var _checks := 0


func _initialize() -> void:
	_run()


## A house in place of the first one: the garden house, its furniture, its doors, and the save that keeps it.
func _houses() -> void:
	var path := "user://test_house.json"
	DirAccess.remove_absolute(path)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = path
	root.add_child(world)
	for i in 3:
		await process_frame
	world.inventory.move_into("nowhere")
	check("a house that does not exist is not moved into", world.inventory.house == Houses.FIRST)
	var out: Array = world.inventory.rooms.home.map(func(p: Dictionary) -> String: return p.id)
	var stored: int = world.inventory.how_many("bed")
	var yard_pieces: int = world.inventory.rooms.yard.size()
	var chairs: int = world.inventory.how_many("barrel")
	world.inventory.rooms.yard.append({"id": "barrel", "x": 0.0, "z": -3.0, "turn": 0})  # where the house will be
	world.inventory.move_into("garden_house")
	check("moving puts the furniture from indoors into storage", "bed" in out and world.inventory.rooms.home.is_empty()
		and world.inventory.how_many("bed") == stored + 1)
	world.go_to("yard")
	check("the yard keeps what is not under the house", world.inventory.rooms.yard.size() == yard_pieces
		and world.inventory.how_many("barrel") == chairs + 1)
	world.go_to("home")
	var home: Area = world.area
	var door: Vector2 = home.doors[0].at
	check("the other house has its own room, with a deck", home.room[3] > 3.0 and home.pushed_out(door).distance_to(door) < 0.01)
	check("and furniture can be put out there again", home.furnishings.fits("bed", Vector2(2.0, 0.6), 0)
		and world.inventory.place("home", "bed", 2.0, 0.6, 0))
	check("no furniture goes out on the deck", not home.furnishings.fits("chair", Vector2(1.5, 3.1), 0))
	check("a voice finds its door where it is", home.furnishings.spot_for("plant", "next to", "door", Vector2.RIGHT).get("z", 0.0) > 1.5)
	world.player.position = Vector3(door.x, 0, door.y)
	world.use()
	var yard: Area = world.area
	check("its door leads out to it", world.area_name == "yard" and world.nearby_door().label == "go inside")
	check("the house stands on the island, to be cut away", yard.buildings[0].boxes.size() == 3
		and not yard.buildings[0].meshes.is_empty())
	var round_the_house := true
	for place: Vector2 in [Vector2(-4, -3), Vector2(0, -6.2), Vector2(4, -3), Vector2(4, 1.8), Vector2(0, 8)]:
		round_the_house = round_the_house and yard.pushed_out(place).distance_to(place) < 0.01
	check("there is room all round it", round_the_house)
	world.use()
	check("and back inside, by the deck", world.area_name == "home"
		and Vector2(world.player.position.x, world.player.position.z).distance_to(Vector2(-0.45, 2.4)) < 0.01)
	world.go_home()
	check("the Home button goes to its front steps", world.area_name == "yard"
		and Vector2(world.player.position.x, world.player.position.z).distance_to(yard.spawn) < 0.01)
	check("the save keeps which house it is", Inventory.open(path).house == "garden_house")
	root.remove_child(world)
	world.queue_free()
	DirAccess.remove_absolute(path)


func _walk_to(world: Node3D, to: Vector2) -> void:
	for i in 600:
		var gap := to - Vector2(world.player.position.x, world.player.position.z)
		if gap.length() < 0.1:
			break
		world.walk(gap.normalized(), false, 1.0 / 60.0)
	for i in 30:
		world.walk(Vector2.ZERO, false, 1.0 / 30.0)


## Every house that can be lived in: its doors, and up its stairs and down again.
func _every_house() -> void:
	var up := {  # the way from near the foot of the stairs to the middle of the floor above
		"storybook_cottage": [Vector2(2.65, 2.0), Vector2(2.65, 0.15), Vector2(2.65, -1.9), Vector2(1.0, -1.9)],
		"japanese_house": [Vector2(2.2, -0.5), Vector2(2.2, -1.94), Vector2(0.0, -1.94), Vector2(-2.1, -1.94), Vector2(-1.5, -0.6)],
		"stone_tower_house": [Vector2(1.9, -0.4), Vector2(1.9, -2.05), Vector2(0.0, -2.05), Vector2(-2.55, -2.05), Vector2(-1.5, -0.6)],
		"timber_manor": [Vector2(2.65, 0.8), Vector2(2.65, -3.25), Vector2(1.85, -3.2), Vector2(1.75, -1.6), Vector2(0.4, -0.8)],
		"ship_house": [Vector2(1.6, 0.4), Vector2(1.6, -1.9), Vector2(0.4, -1.9), Vector2(-1.75, -1.9), Vector2(-1.2, -0.4)],
	}
	var path := "user://test_every_house.json"
	for id: String in Houses.data():
		DirAccess.remove_absolute(path)
		var world: Node3D = load("res://src/world/world.tscn").instantiate()
		world.save_path = path
		root.add_child(world)
		for i in 3:
			await process_frame
		world.inventory.move_into(id)
		world.go_to("yard")
		var yard: Area = world.area
		var at := Vector2(world.player.position.x, world.player.position.z)
		check(id + ": the player can stand at its front door", yard.pushed_out(at).distance_to(at) < 0.05
			and world.nearby_door().get("label") == "go inside")
		world.use()
		var home: Area = world.area
		at = Vector2(world.player.position.x, world.player.position.z)
		check(id + ": the door leads in, and back out", world.area_name == "home" and home.pushed_out(at).distance_to(at) < 0.05
			and world.nearby_door().get("label") == "go outside")
		var room: Array = home.furnish_room if home.furnish_room else home.room
		check(id + ": there is room for a bed", range(12).any(func(i: int) -> bool:
			return home.furnishings.fits("bed", Vector2(-1.8 + (i % 4) * 1.2, -0.6 + (i / 4) * 0.8), 0)) and room.size() == 4)
		check(id + ": it has stairs only if it has a floor above", up.has(id) == (home.floors.size() > 1))
		if up.has(id):
			var way: Array = up[id]
			for place: Vector2 in way:
				_walk_to(world, place)
			var end: Vector2 = way[-1]
			at = Vector2(world.player.position.x, world.player.position.z)
			check(id + ": the stairs lead up", home.level == 1 and at.distance_to(end) < 0.15
				and absf(world.player.position.y - home.floor_y(1)) < 0.05)
			check(id + ": furniture fits upstairs and is saved there", home.furnishings.fits("plant", end, 0)
				and world.inventory.place("home", "plant", end.x, end.y, 0, home.level)
				and Inventory.open(path).rooms.home[-1].get("floor") == 1)
			world.inventory.put_away("home", world.inventory.rooms.home.size() - 1)
			home.furnishings.refresh()
			for i in range(way.size() - 2, -1, -1):
				_walk_to(world, way[i])
			check(id + ": and down again", home.level == 0 and world.player.position.y < 0.05
				and Vector2(world.player.position.x, world.player.position.z).distance_to(way[0]) < 0.15)
		root.remove_child(world)
		world.queue_free()
	DirAccess.remove_absolute(path)


## Magic crystals from the Mumbles, and what Penny Hart sells for them and acorns: houses and a wider island.
func _estate() -> void:
	var path := "user://test_estate.json"
	DirAccess.remove_absolute(path)
	var mine := Inventory.open(path)
	check("a new player has no crystals and the island as it was", mine.island == 0
		and mine.how_many("crystal_small") == 0)
	for kind: String in ["murmur", "murmur", "hush", "grumble"]:
		mine.win_battle(kind)
	var gem := func(size: String) -> bool:
		var id := "crystal_" + size
		return Inventory.catalogue()[id].kind == "loot" and ResourceLoader.exists(Inventory.picture(id))
	check("each kind of Mumble drops a crystal of its size", mine.how_many("crystal_small") == 2
		and mine.how_many("crystal_medium") == 1 and mine.how_many("crystal_large") == 1
		and ["small", "medium", "large"].all(gem))
	check("and they are kept", Inventory.open(path).how_many("crystal_small") == 2)
	var listed := func(id: String) -> bool:
		var art := EstateBook.ART + id
		return Houses.data().has(id) and ResourceLoader.exists(art + ".png") and ResourceLoader.exists(art + "_inside.png")
	check("every house is for sale, with its pictures", Estate.data().houses.keys().size() == Houses.data().size()
		and Estate.data().houses.keys().all(listed))
	var yes := func(_id: String) -> bool: return true
	var no := func(_id: String) -> bool: return false
	var sale: Dictionary = await Estate.buy_house("the garden house", mine, yes)
	var had: int = mine.acorns  # what a new player starts with, and the four Mumbles gave
	check("what is short is told, acorns and crystals", not sale.sold
		and sale.still_missing == "%d acorns and 3 small magic crystals" % (500 - had)
		and mine.how_many("crystal_small") == 2 and mine.house == Houses.FIRST)
	mine.add("crystal_small", 3)
	sale = await Estate.buy_house("garden house", mine, yes)
	check("crystals alone do not buy a house", not sale.sold and sale.reason.ends_with("enough acorns")
		and not mine.buy_house("garden_house") and mine.how_many("crystal_small") == 5 and mine.acorns == had)
	mine.acorns = 10000
	mine.take("crystal_small")
	sale = await Estate.buy_house("garden house", mine, yes)
	check("nor do acorns alone", not sale.sold and sale.still_missing == "1 small magic crystal"
		and mine.acorns == 10000)
	mine.add("crystal_small")
	var indoors: int = mine.rooms.home.size()
	var stored: int = mine.how_many("bed")
	sale = await Estate.buy_house("garden house", mine, no)
	check("saying no to a house costs nothing", not sale.sold and mine.how_many("crystal_small") == 5 and mine.acorns == 10000
		and mine.house == Houses.FIRST and mine.rooms.home.size() == indoors)
	sale = await Estate.buy_house("garden house", mine, yes)
	check("a yes takes the crystals and moves in, the furniture to storage", sale.sold and mine.house == "garden_house"
		and mine.acorns == 9500 and mine.how_many("crystal_small") == 0 and mine.rooms.home.is_empty() and mine.how_many("bed") == stored + 1)
	check("the house is kept", Inventory.open(path).house == "garden_house")
	sale = await Estate.buy_house("garden house", mine, yes)
	check("the house lived in is not sold again", not sale.sold and "already" in sale.reason)
	check("only what is listed is sold", not (await Estate.buy_house("a castle", mine, yes)).sold
		and not mine.buy_house("starter"))
	check("a house is found as it is said", Estate.find("the ship one") == "ship_house"
		and Estate.find("the two-storey Japanese house") == "japanese_house" and Estate.find("the piano") == "")

	var outside: Array = mine.rooms.yard.duplicate(true)
	sale = await Estate.expand(mine, yes)
	check("a wider island takes crystals too", not sale.sold and mine.acorns == 9500 and mine.island == 0 and sale.has("still_missing"))
	mine.add("crystal_small", 4)
	mine.add("crystal_medium", 5)
	mine.add("crystal_large", 2)
	sale = await Estate.expand(mine, no)
	check("saying no to land costs nothing", not sale.sold and mine.island == 0 and mine.how_many("crystal_small") == 4)
	sale = await Estate.expand(mine, yes)
	check("a yes widens the island, and what stands on it stays", sale.sold and mine.island == 1
		and mine.acorns == 9100 and mine.how_many("crystal_small") == 0 and mine.how_many("crystal_medium") == 4 and mine.rooms.yard == outside)
	check("it widens twice and no more", (await Estate.expand(mine, yes)).sold and mine.island == 2
		and not (await Estate.expand(mine, yes)).sold and not mine.expand_island()
		and Estate.list(mine).island == "already as wide as it gets" and Inventory.open(path).island == 2)
	DirAccess.remove_absolute(path)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	root.add_child(world)
	await process_frame
	world.inventory.rooms.yard.clear()  # bare lawn, to see how far it goes
	for house: String in [Houses.FIRST, "ship_house"]:
		world.inventory.house = house
		var edges := []
		for level in 3:
			world.inventory.island = level
			world.go_to("home")
			world.go_to("yard")
			var yard: Area = world.area
			var south: float = 8.6 + YardArea.GROWN[level]
			edges.append(south)
			check("%s, island %d: the gate is at its edge and can be walked to" % [house, level],
				yard.pushed_out(Vector2(0, south)).distance_to(Vector2(0, south)) < 0.05
				and yard.pushed_out(Vector2(0, south + 1.5)).y < south + 1.0
				and yard.doors[1].at == YardArea.GATE + Vector2(0, YardArea.GROWN[level]))
			var lawn := Vector2(-(7.2 + YardArea.GROWN[level]), 0)
			check("%s, island %d: furniture fits out to the new edge" % [house, level],
				yard.furnishings.fits("bush", lawn, 0))
		check("each widening is further out", edges[0] < edges[1] and edges[1] < edges[2])
	root.remove_child(world)
	world.queue_free()


## Penny sells, asked aloud and by clicking.
func _estate_office() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var port := fake.start()
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "estate"
	root.add_child(world)
	await process_frame
	world.api.open(port, fake.token)
	var mine: Inventory = world.inventory
	var settle := func(done: Callable) -> void:
		var until := Time.get_ticks_msec() + 5000
		while not done.call() and Time.get_ticks_msec() < until:
			await process_frame
	var say := func(words: String) -> void:
		fake.heard = words
		var talk: Conversation = world.dialog.conversation
		await settle.call(func() -> bool: return not talk.messages.is_empty() and talk.state != Conversation.State.THINKING)
		var before := talk.messages.size()
		talk.press()
		await create_timer(0.1).timeout
		talk.release()
		await settle.call(func() -> bool: return talk.messages.size() >= before + 4 or world.card != null)
	var penny: Dictionary = world.area.people[0]
	world.talk_to(penny)
	await say.call("Show me the ship.")
	check("Penny opens her listings at the house asked for", world.book is EstateBook and world.book.picked == "ship_house")
	var book: EstateBook = world.book
	var need: Node = book.find_child("need_crystal_large", true, false)
	check("its price stands in crystals, and it cannot be had without them", need != null
		and need.find_child("count", true, false).text == "0/4" and book.find_child("do", true, false).disabled
		and book.find_child("acorns", true, false).find_child("amount", true, false).text == "2500")
	mine.acorns = 3000
	mine.add("crystal_medium", 6)
	mine.add("crystal_large", 4)
	await say.call("I want to buy the ship.")
	await settle.call(func() -> bool: return world.card != null)
	check("buying asks first", world.card != null and mine.house == Houses.FIRST and mine.acorns == 3000
		and world.card.find_child("need_crystal_medium", true, false) != null)
	world.card.answer(true)
	await settle.call(func() -> bool: return mine.house == "ship_house")
	check("a yes moves the player into the ship", mine.house == "ship_house" and mine.acorns == 500 and mine.how_many("crystal_large") == 0
		and mine.how_many("crystal_medium") == 0 and mine.rooms.home.is_empty())

	book.show_tab("island")
	check("the island is on its own tab", book.picked == Estate.LAND and book.find_child("do", true, false).disabled)
	mine.add("crystal_small", 4)
	mine.add("crystal_medium", 2)
	book.choose()
	await settle.call(func() -> bool: return world.card != null)
	check("and is asked about too", world.card != null and mine.island == 0)
	world.card.answer(true)
	await settle.call(func() -> bool: return mine.island == 1)
	check("and bought from the book", mine.island == 1 and mine.acorns == 100 and mine.how_many("crystal_small") == 0)
	world._end_talk()
	check("the listings shut with the talk", world.book == null and world.dialog == null)
	world.go_home()
	check("Home now goes to the new house, on the wider island", world.area.house == "ship_house" and world.area.island == 1)
	world.queue_free()
	fake.queue_free()
	await process_frame


## Up the stairs of a house with a floor above, furniture put out there, and down again.
func _upstairs() -> void:
	var path := "user://test_floors.json"
	DirAccess.remove_absolute(path)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = path
	root.add_child(world)
	for i in 3:
		await process_frame
	world.inventory.move_into("storybook_cottage")
	world.go_to("home")
	var home: Area = world.area
	check("a house with a loft starts on the ground floor", home.level == 0 and home.floors.size() == 2)
	for place: Vector2 in [Vector2(2.65, 2.0), Vector2(2.65, 0.15), Vector2(2.65, -1.9), Vector2(1.0, -1.9)]:
		_walk_to(world, place)
	check("the stairs lead up to the loft", home.level == 1 and absf(world.player.position.y - home.floor_y(1)) < 0.05
		and Vector2(world.player.position.x, world.player.position.z).distance_to(Vector2(1.0, -1.9)) < 0.15)
	_walk_to(world, Vector2(1.0, 1.0))
	check("its rail keeps the player up there", home.level == 1 and world.player.position.z < -1.2)
	check("furniture fits on the loft", home.furnishings.fits("plant", Vector2(0.4, -2.0), 0)
		and world.inventory.place("home", "plant", 0.4, -2.0, 0, home.level))
	home.furnishings.refresh()
	var at: int = world.inventory.rooms.home.size() - 1
	check("and stands up there", home.furnishings._nodes[at].position.y > 2.0 and home.level == 1)
	check("and not past the rail", not home.furnishings.fits("plant", Vector2(1.0, 0.5), 0))
	_walk_to(world, Vector2(2.65, -1.9))
	_walk_to(world, Vector2(2.65, 2.0))
	check("and the stairs lead down again", home.level == 0 and world.player.position.y < 0.05)
	check("what is upstairs is not in the way below", home.pushed_out(Vector2(0.4, -1.4)).distance_to(Vector2(0.4, -1.4)) < 0.01
		or home.furnishings.piece_hit(Vector3(0.4, 1.0, -2.0), Vector3.DOWN) != at)
	world.go_to("yard")
	world.go_to("home")
	var again: Area = world.area
	check("the save keeps which floor a piece is on", Inventory.open(path).rooms.home[0].get("floor") == 1
		and again.level == 0 and again.furnishings._nodes[0].position.y > 2.0)
	world.inventory.move_into("garden_house")
	check("moving takes what was upstairs too", world.inventory.rooms.home.is_empty())
	root.remove_child(world)
	world.queue_free()
	DirAccess.remove_absolute(path)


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
	var heard_sound := await api.score(started.id, "think", "θ")
	check("the lesson sound is judged", heard_sound.ok and heard_sound.sound.hits == 2 and not result.has("sound"))
	var sounded := await api.phonemize("hi there")
	check("the sounds of a line", sounded.ok and sounded.words.size() == 2 and sounded.words[0].phones == ["h", "aɪ"])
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
	await _everyone()
	await _talking()
	await _looks()
	await _furniture()
	await _outdoor()
	await _houses()
	await _upstairs()
	await _every_house()
	await _estate()
	await _estate_office()
	_sound_lessons()
	_mouths()
	await _farming()
	await _farm_visit()
	await _waterfall_visit()
	await _academy_visit()
	await _barracks_visit()
	await _gates()
	_fishing()
	_idiom_spells()
	_registering()
	_battles()
	await _transforming()
	await _casting_screen()
	await _fishing_screens()
	await _spell_screens()
	await _spell_effects()
	await _battle_screens()
	await _growing()
	await _feeding_back()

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

	var doorstep: Vector2 = world.area.doors[3].at  # the clothes shop's
	check("the square's paving is low", world.area.floor_height(world.area.spawn) < 0.06)
	check("a shop's doorstep is higher", is_equal_approx(world.area.floor_height(doorstep), 0.15))
	world.player.position = Vector3(doorstep.x, 0, doorstep.y)
	world.walk(Vector2.ZERO, false, 0.5)
	check("the player steps up on to it", absf(world.player.position.y - 0.15) < 0.01)
	world.player.position = Vector3(world.area.spawn.x, 0.15, world.area.spawn.y)
	world.walk(Vector2.ZERO, false, 0.5)
	check("and down again", world.player.position.y < 0.06)
	world.go_to("yard", YardArea.DOOR)
	check("arriving at the cottage door is on top of its step", absf(world.player.position.y - 0.22) < 0.01)
	world.go_to("town")
	await process_frame

	var arriving: float = world._distance
	var places: Array = []
	for distance: float in [4.0, arriving]:
		world._distance = distance
		for i in 90:
			world._process(1.0 / 60.0)
		var camera: Camera3D = world._camera
		var feet: Vector3 = camera.global_transform.affine_inverse() * world.player.position
		places.append(feet.y / (-feet.z * tan(deg_to_rad(camera.fov / 2.0))))  # -1 is the bottom edge
	check("zoomed right in, the player stays in the picture", places[0] > -0.8)
	check("and keeps their place in it", absf(places[0] - places[1]) < 0.1)

	var notch := InputEventMouseButton.new()
	notch.button_index = MOUSE_BUTTON_WHEEL_UP
	notch.pressed = true
	var was: Vector3 = world._camera.position
	var began: Vector3 = was
	var jump := 0.0
	var drift := 0.0
	world._unhandled_input(notch)
	for i in 60:
		world._process(1.0 / 60.0)
		var camera: Camera3D = world._camera
		var feet: Vector3 = camera.global_transform.affine_inverse() * world.player.position
		drift = maxf(drift, absf(feet.y / (-feet.z * tan(deg_to_rad(camera.fov / 2.0))) - places[1]))
		jump = maxf(jump, camera.position.distance_to(was))
		was = camera.position
	check("a notch of the wheel zooms in", was.distance_to(began) > 0.5)
	check("easing there, not jumping", jump < 0.2)
	check("with the player held still in the picture", drift < 0.02)
	world._distance = arriving
	for i in 90:
		world._process(1.0 / 60.0)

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


## Everyone can be met, and no two sound the same.
## Only the librarian is told the world's history; everyone else sends the player to him.
func _what_they_know() -> void:
	var quill := Prompt.system(Npc.load_file("res://data/npcs/quill.json"), "en")
	check("Mr. Quill knows the history", "seven great mages" in quill and not "ask Mr. Quill" in quill)
	for npc in Npc.everyone():
		var told := Prompt.system(npc, "zh")
		check("%s's prompt fits Engclaw" % npc.name, told.length() <= Prompt.MAX_SYSTEM)
		if npc.knows_world:
			continue
		check("%s sends what they do not know to Mr. Quill" % npc.name,
			"ask Mr. Quill at the library" in told and not "seven great mages" in told)
		check("Mr. Quill can point to %s" % npc.name, npc.name in quill)
		if not npc.phone.is_empty():
			check("%s fits Engclaw on the phone" % npc.name,
				Prompt.system(npc.on_the_phone(), "zh").length() <= Prompt.MAX_SYSTEM)


func _everyone() -> void:
	var voices := {}
	var waiting := {}  # name -> area, of those nobody has walked up to yet
	for npc in Npc.everyone():
		check("%s has something to say" % npc.name, npc.role != "" and npc.title != "")
		var id: String = npc.voice.get("id", "")
		var pitches: Array = voices.get_or_add(id, [])
		check("%s does not sound like anyone else" % npc.name, id != "" and pitches.all(func(other: float) -> bool:
			return absf(float(npc.voice.pitch) / other - 1.0) > 0.15))  # one voice twice only well apart
		pitches.append(float(npc.voice.pitch))
		var sent := float(npc.voice.speed) / float(npc.voice.pitch)
		check("%s's voice is one Engclaw can make" % npc.name, sent >= 0.5 and sent <= 1.5)
		waiting[npc.name] = str(npc.works.get("at", ""))
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	root.add_child(world)
	await process_frame
	var areas := {}
	for at: String in waiting.values():
		areas[at] = true
	for at: String in areas:
		world.go_to(at)
		await process_frame
		var floor_of := _walkable(world.area, world.area.spawn, 0.5 if at == "forest" else 0.2)  # it is huge
		for person: Dictionary in world.area.people:
			check("%s can be walked up to" % person.name, _within(floor_of, person.at, world.TALK_REACH - 0.3))
			waiting.erase(person.name)
	check("everyone is somewhere in the game: %s" % ", ".join(waiting.keys()), waiting.is_empty())
	world.queue_free()
	await process_frame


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

	var early := [false]  # words on screen before there is a voice for them
	var watch := func() -> void:
		early[0] = early[0] or (talk.state == Conversation.State.THINKING and talk.reply != "")
	talk.changed.connect(watch)
	await talk.greet()
	talk.changed.disconnect(watch)
	check("the caption waits for the voice", not early[0])
	check("the character greets with voice and words", talk.state == Conversation.State.SPEAKING and talk.reply.begins_with("Hi"))
	check("they speak with their own voice", fake.last_spoken.voice == npc.voice.id)
	await talk.say("Hello.")
	check("the player's sentence is said in their practice voice", not fake.last_spoken.has("voice"))

	var finn := Conversation.new(api, Npc.load_file("res://data/npcs/finn.json"))
	root.add_child(finn)
	await finn.greet()
	var pitch: float = finn.npc.voice.pitch
	check("a child's voice is raised, at the same pace", is_equal_approx(finn._player.pitch_scale, pitch)
		and absf(float(fake.last_spoken.speed) * pitch - float(finn.npc.voice.speed)) < 0.02)
	finn.leave()
	finn.queue_free()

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
	_what_they_know()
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
	check("a new bag holds the materials given at the start", world.bag.find_child("item_pumpkin", true, false) != null)
	world.bag.show_tab("loot")
	check("a tab with nothing in it says so", world.bag.find_child("empty", true, false) != null)
	world.use()
	check("E waits while the bag is open", world.dialog == null)
	await press.call(KEY_I)
	check("I closes it again", world.bag == null and bar.held == "")
	world.inventory.add("cappuccino", 2)
	world.inventory.add("melon", 3)
	await press.call(KEY_I)
	var screen: BagScreen = world.bag
	check("the first item is picked", screen.picked == "pumpkin")
	var shown: Array = screen.find_child("item_pumpkin", true, false).find_children("*", "TextureRect", true, false)
	check("a harvest shows its own plant", shown.any(func(x: TextureRect) -> bool:
		return x.texture.resource_path == "res://assets/ui/harvest/pumpkin.png"))
	screen.show_tab("farm")
	check("a tab shows only its kind", screen.picked == "pumpkin" and screen.find_child("item_cappuccino", true, false) == null)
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
	await tap.call(screen.find_child("item_melon", true, false))
	check("clicking an item picks it", screen.picked == "melon")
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
	check("Tab opens the map", world.map != null and world.map.here == "square" and world.map.picked == "farm")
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
	await tap.call(world.map.find_child("plate_farm", true, false))
	check("clicking a name picks it", world.map.picked == "farm")
	check("the player's home is not on the map", world.map.find_child("island_home", true, false) == null)
	await press.call(KEY_ESCAPE)
	check("Esc closes the map", world.map == null and bar.held == "")
	await press.call(KEY_TAB)
	await tap.call(world.map.find_child("close", true, false))
	check("the Close button closes the map", world.map == null)
	await press.call(KEY_TAB)
	await tap.call(world.map.find_child("go", true, false))
	check("Go there takes the player to the farm", world.area_name == "farm" and world.map == null)
	world.go_home()
	await process_frame
	await press.call(KEY_TAB)
	check("the map opens at home too, with the square picked", world.map.here == "home" and world.map.picked == "square")
	await press.call(KEY_ENTER)
	check("Enter goes to the square", world.area_name == "town" and world.map == null)
	world.go_to("cafe")
	await process_frame
	world.player.position = Vector3(spot.x, 0, spot.y)
	await press.call(KEY_O)
	world.use()
	await press.call(KEY_I)
	check("the bag stays shut while talking", world.bag == null)
	check("the task bar hides while talking", not bar.visible)
	await press.call(KEY_B)
	check("its keys do nothing then", bar.shown() == "friends" and world.spells == null)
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
	check("saying no costs nothing", not trade_result.sold and buyer.acorns == 50 and buyer.ids("food").is_empty() and offered == ["cappuccino"])
	trade_result = await shop.sell("cake", buyer, yes)
	check("only the menu is sold", not trade_result.sold and trade_result.has("menu"))
	trade_result = await shop.sell("cappuccino", buyer, yes)
	check("a yes buys it", trade_result.sold and trade_result.acorns_left == 32 and buyer.how_many("cappuccino") == 1)
	buyer.acorns = 5
	offered.clear()
	trade_result = await shop.sell("croissant", buyer, no)
	check("too few acorns are told, without asking", not trade_result.sold and buyer.acorns == 5 and offered.is_empty())

	_restaurant()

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
		check("a damaged save starts again: " + broken, fresh.acorns == 50 and fresh.ids("food").is_empty()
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
	var stays := true
	for i in 72:  # walk off in every direction: the fence stops the player on the island
		var far := yard.pushed_out(Vector2.from_angle(TAU * i / 72.0) * 40.0)
		stays = stays and far.length() < 10.0 and yard.pushed_out(far).distance_to(far) < 0.01
	check("the island cannot be walked off", stays)
	var round_the_house := true
	for place: Vector2 in [Vector2(-4, -3), Vector2(0, -6.2), Vector2(4, -3), Vector2(4, 1.8), Vector2(0, 8)]:
		round_the_house = round_the_house and yard.pushed_out(place).distance_to(place) < 0.01
	check("there is room all round the house", round_the_house)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(-TAU / 8.0 / 0.005, 0)
	var turns: Array = []
	for i in 8:
		fresh._unhandled_input(drag)
		turns.append(fresh._yaw)
	check("the camera turns all the way round the cottage", turns.min() < -2.3 and turns.max() > 2.3
		and absf(angle_difference(turns[-1], yard.start_view.x)) < 0.01)
	var cottage: Dictionary = yard.buildings[0]
	yard.clear_view(Vector3(0, 1.4, 0.3), Vector3(0, 6, -12))
	check("the cottage is cut away when it is in the way", cottage.cut)
	yard.clear_view(Vector3(0, 1.4, 0.3), Vector3(0, 6, 12))
	check("and whole again when it is not", not cottage.cut)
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
	# The menu on screen: opened by asking, and ordered from with a click.
	trade_talk.npc.handlers.show_book.call({})
	var menu: MenuBook = world.book
	check("the coffee menu opens with every drink", menu != null and menu._tiles.size() == 4)
	world.inventory.acorns = 100
	menu.pick("matcha")
	menu.choose()
	await settle.call(func() -> bool: return world.card != null)
	check("ordering from the menu asks first", world.card != null and world.inventory.acorns == 100)
	await key.call(KEY_ENTER)
	await settle.call(func() -> bool: return world.card == null)
	check("and a yes serves it", world.inventory.acorns == 80 and world.inventory.how_many("matcha") == 1)
	await key.call(KEY_ESCAPE)
	check("Esc shuts the menu and stays in the talk", world.book == null and world.dialog != null)
	world.inventory.acorns = 32
	await order.call("A croissant, please.")
	world._end_talk()
	for i in 10:
		await process_frame
	check("leaving buys nothing", world.card == null and world.inventory.acorns == 32)
	world.queue_free()


## Marco's dishes cost acorns and fish, and nothing is taken until the bill is confirmed.
func _restaurant() -> void:
	var kitchen := Shop.open("restaurant")
	var guest := Inventory.open("")
	guest.acorns = 100
	var yes := func(_id: String, _price: int) -> bool: return true
	var no := func(_id: String, _price: int) -> bool: return false
	var good := func(id: String) -> bool:
		if Inventory.catalogue()[id].kind != "food" or not ResourceLoader.exists(Inventory.picture(id)):
			return false
		return kitchen.fish[id].keys().all(func(one: String) -> bool: return not FishRun.fish_of(one).is_empty())
	check("every dish is food with a picture, and takes known fish",
		kitchen.prices.size() == 7 and kitchen.prices.keys().all(good))
	check("the menu names the fish", kitchen.menu().items[0] == {"name": "minnow fritters", "price": 10,
		"fish": {"morning minnow": 2}})
	check("no bill before an order", not (await kitchen.serve_bill(guest, yes)).sold)
	guest.add("carp")
	var answer := kitchen.take_order("fisher's pie", guest)
	check("a missing fish is named, and nothing is taken", not answer.ordered
		and answer.fish_missing == {"try-again catfish": 1} and guest.acorns == 100 and guest.how_many("carp") == 1)
	guest.add("catfish")
	answer = kitchen.take_order("the fisher's pie", guest)
	check("an order takes nothing yet", answer.ordered and guest.acorns == 100 and guest.how_many("carp") == 1)
	check("saying no keeps the fish", not (await kitchen.serve_bill(guest, no)).sold and guest.how_many("carp") == 1
		and guest.acorns == 100)
	kitchen.take_order("fisher's pie", guest)
	answer = await kitchen.serve_bill(guest, yes)
	check("paying takes both and serves the dish", answer.sold and guest.acorns == 70 and guest.how_many("carp") == 0
		and guest.how_many("catfish") == 0 and guest.how_many("fishers_pie") == 1)
	guest.add("trout")
	guest.acorns = 5
	answer = kitchen.take_order("lemon trout", guest)
	check("too few acorns are told", not answer.ordered and "acorns" in answer.reason and guest.how_many("trout") == 1)


## The barber and the boutique: what can be chosen, what it costs, what is kept.
func _looks() -> void:
	_parts_of_everyone()
	_knees()
	for outfit: Dictionary in Looks.offered("outfits"):
		check("the bag knows and draws the " + outfit.id, _in_bag(outfit.id, "outfit", {"outfit": outfit.id}))
	for thing: Dictionary in Looks.data().hands:
		if thing.id != "none":
			check("the bag knows and draws the " + thing.id, _in_bag(thing.id, "thing", {"hand": thing.id}))
	for thing: Dictionary in Looks.offered("accessories"):
		if thing.id != "none":
			check("the bag knows and draws the " + thing.id, _in_bag(thing.id, "thing", {"accessory": thing.id}))
	_faces()
	_skins()
	check("there are sixteen colours to dye clothes", Looks.data().palette.size() == 16)
	var things: Array = []
	for model: PackedScene in [Character.THINGS_MODEL, Character.WEAPONS_MODEL]:
		var made := model.instantiate()
		things.append_array(made.find_children("*", "MeshInstance3D", true, false).map(
			func(mesh: Node) -> String: return String(mesh.name)))
		made.free()
	check("every thing to hold has its model", Looks.data().hands.all(
		func(thing: Dictionary) -> bool: return thing.id == "none" or thing.id in things))

	# Every part with a colour of its own is one the model has.
	var unpainted := []
	for outfit: Dictionary in Looks.data().outfits:
		var painted := _materials("outfit/" + outfit.id)
		for part: Dictionary in outfit.parts:
			for material: String in part.paints:
				if material not in painted:
					unpainted.append(outfit.id + "/" + part.id + "/" + material)
	check("every part's colour is on the model: %s" % [unpainted], unpainted.is_empty())
	var held_model := Character.THINGS_MODEL.instantiate()
	var weapon_model := Character.WEAPONS_MODEL.instantiate()
	for thing: Dictionary in Looks.data().hands:
		var mesh: MeshInstance3D = held_model.find_child(thing.id, true, false)
		if mesh == null:
			mesh = weapon_model.find_child(thing.id, true, false)
		for part: Dictionary in thing.get("parts", []):
			var materials := range(mesh.mesh.get_surface_count()).map(func(s: int) -> String:
				return mesh.mesh.surface_get_material(s).resource_name.get_slice(".", 0))
			check("the %s of the %s is on its model" % [part.id, thing.id],
				(part.paints + part.get("tints", {}).keys()).all(func(m: String) -> bool: return m in materials))
	held_model.free()
	weapon_model.free()
	var dyed := Looks.start().merged({"outfit": "hoodie", "dyes": {"hoodie": {"hoodie": "purple"}}}, true)
	check("a chosen colour repaints its part and shades it", Looks.paint(dyed, "hoodie", "7fb0da") == "7d5aa6"
		and Looks.paint(dyed, "hoodie", "5d90bd") == Color("7d5aa6").darkened(0.22).to_html(false))
	check("a part in its own colour is left as modelled", Looks.paint(dyed, "hoodie", "c4a06a") == "")
	for colour: Dictionary in Looks.data().colours:
		check("there is hair of the colour " + colour.id,
			ResourceLoader.exists(Character.FOLDER + "hair_colours/%s.png" % colour.id))

	var odd := Looks.known({"hair": "mohawk", "colour": "rose", "outfit": "hoodie", "eyes": 7, "hand": "trident",
		"dyes": {"hoodie": {"hoodie": "gold", "shorts": "pink", "hat": "red"}, "toga": {"toga": "red"}}})
	check("what the game does not have falls back", odd.hair == "bob" and odd.colour == "rose" and odd.eyes == "blue"
		and odd.hand == "none" and odd.dyes == {"hoodie": {"shorts": "pink"}})
	check("ears show only with hair that leaves them out",
		"Ears_Head" not in Looks.hidden(Looks.whole(Looks.start().merged({"hair": "quiff"}, true)))
		and "Ears_Head" in Looks.hidden(Looks.whole(Looks.start())))

	# The barber.
	var inventory := Inventory.open("")
	var wardrobe := Wardrobe.new(inventory)
	var asked: Array[int] = []
	var yes := func(price: int) -> bool:
		asked.append(price)
		return true
	var no := func(_price: int) -> bool: return false
	var result: Dictionary = await wardrobe.apply_haircut(yes)
	check("nothing to cut is said so", not result.done and asked.is_empty())
	result = wardrobe.preview_hair({"style": "a ponytail", "eyes": "green", "colour": "Honey", "beard": "full"})
	check("what is named goes on show", wardrobe.showing.hair == "ponytail" and wardrobe.showing.eyes == "green"
		and wardrobe.showing.colour == "honey" and wardrobe.showing.beard == "full" and result.price == 0)
	check("on show is not yet theirs", inventory.look == Looks.start())
	result = wardrobe.preview_hair({"style": "mohawk"})
	check("an unknown style is explained", result.not_known.size() == 1 and "Bob" in result.choices.style and wardrobe.showing.hair == "ponytail")
	result = await wardrobe.apply_haircut(no)
	check("saying no keeps the old look", not result.done and inventory.look == Looks.start() and inventory.vouchers.size() == 2)
	result = await wardrobe.apply_haircut(yes)
	check("the welcome voucher pays the first visit", result.done and result.price == 0 and inventory.acorns == 50
		and inventory.look.hair == "ponytail" and not "haircut" in inventory.vouchers)
	wardrobe.preview_hair({"style": "bun"})
	result = await wardrobe.apply_haircut(yes)
	check("the next visit costs 50", result.done and inventory.acorns == 0 and inventory.look.hair == "bun" and asked == [0, 50])
	wardrobe.preview_hair({"style": "bob"})
	result = await wardrobe.apply_haircut(yes)
	check("too few acorns are told, without asking", not result.done and asked.size() == 2 and inventory.look.hair == "bun")

	# The boutique.
	inventory = Inventory.open("")
	wardrobe = Wardrobe.new(inventory)
	asked.clear()
	var buy := func(_part: String, price: int) -> bool:
		asked.append(price)
		return true
	var refuse := func(_part: String, _price: int) -> bool: return false
	result = wardrobe.list_clothes()
	check("Lulu has seven outfits and eight things to hold", result.clothes.size() == 7 and result.things_to_hold.size() == 8
		and result.colours.size() == 16 and "welcome voucher" in str(result.clothes[1].price))
	result = wardrobe.try_on({"item": "the hoodie", "colour": "Purple", "second_colour": "yellow"})
	check("trying on shows both colours for nothing", wardrobe.showing.outfit == "hoodie" and inventory.look.outfit == "cafe"
		and result.price == 0 and result.wearing_to_look == "purple hoodie, yellow shorts")
	result = wardrobe.try_on({"part": "shorts", "colour": "gray"})
	check("one part can be recoloured alone", result.wearing_to_look == "purple hoodie, grey shorts")
	result = wardrobe.try_on({"item": "tuxedo"})
	check("what the shop lacks is explained", result.has("error") and wardrobe.showing.outfit == "hoodie")
	result = wardrobe.try_on({"colour": "tartan"})
	check("so is a colour it lacks", result.has("error") and "Purple" in result.colours)
	result = await wardrobe.sell_clothes({"item": "smart jacket"}, buy)
	check("a jacket is too dear", not result.sold and result.price == 300 and inventory.acorns == 50 and asked.is_empty())
	result = await wardrobe.sell_clothes({"item": "hoodie", "colour": "coral"}, refuse)
	check("saying no sells nothing", not result.sold and inventory.ids("outfit").is_empty() and "outfit" in inventory.vouchers)
	result = await wardrobe.sell_clothes({"item": "hoodie", "colour": "coral"}, buy)
	check("the voucher gets the first hoodie", result.sold and inventory.acorns == 50 and inventory.look.outfit == "hoodie"
		and inventory.look.dyes.hoodie.hoodie == "coral" and not "outfit" in inventory.vouchers)
	check("the bag holds it and what they came in", inventory.ids("outfit") == ["cafe", "hoodie"])
	result = await wardrobe.sell_clothes({"item": "hoodie", "colour": "mint"}, refuse)
	check("another colour of what they own is free", result.sold and result.price == 0 and inventory.acorns == 50
		and inventory.look.dyes.hoodie.hoodie == "mint")
	result = await wardrobe.sell_clothes({"item": "Café dress"}, refuse)
	check("what they own they simply put on", result.sold and inventory.look.outfit == "cafe" and inventory.acorns == 50)
	wardrobe.try_on({"item": "hoodie"})
	check("an outfit comes back in the colours it was left in", wardrobe.showing.dyes.hoodie.hoodie == "mint")
	inventory.add("hoodie")
	check("an outfit is had once", inventory.how_many("hoodie") == 1)

	result = await wardrobe.sell_clothes({"item": "a teddy"}, buy)
	check("a teddy is too dear", not result.sold and result.price == 80)
	asked.clear()
	result = await wardrobe.sell_clothes({"item": "balloon"}, buy)
	check("a balloon is bought and held", result.sold and asked == [20] and inventory.acorns == 30
		and inventory.look.hand == "balloon" and inventory.ids("thing") == ["balloon"])
	result = await wardrobe.sell_clothes({"item": "lollipop"}, buy)
	check("one thing is in the hand at a time", result.sold and inventory.look.hand == "lollipop" and inventory.acorns == 20)
	result = await wardrobe.sell_clothes({"item": "balloon"}, refuse)
	check("an owned one is taken up again for nothing", result.sold and result.price == 0 and inventory.look.hand == "balloon")
	result = await wardrobe.sell_clothes({"item": "balloon", "colour": "blue"}, refuse)
	check("and recoloured for nothing", result.sold and result.price == 0 and result.item == "sky blue balloon"
		and inventory.look.dyes.balloon.balloon == "sky" and inventory.acorns == 20)
	result = wardrobe.try_on({"item": "teddy", "colour": "white", "second_colour": "navy"})
	check("a thing takes a colour for each part", result.wearing_to_look == "teddy bear: white fur, navy ribbon")
	result = wardrobe.try_on({"part": "ribbon", "colour": "pink"})
	check("a part named alone is the tried thing's", wardrobe.showing.dyes.teddy == {"fur": "white", "ribbon": "pink"})
	result = wardrobe.try_on({"colour": "black"})
	check("so is a colour alone", wardrobe.showing.dyes.teddy.fur == "black" and wardrobe.showing.dyes.hoodie.hoodie == "mint")
	var mixed := Looks.start().merged({"hand": "flowers", "dyes": {"flowers": {"flowers": "purple"}}}, true)
	check("one colour takes over the mixed flowers", Looks.paint(mixed, "flowers", "7aa6de") == "7d5aa6"
		and Looks.paint(mixed, "flowers", "ec86a4") == "7d5aa6" and Looks.paint(mixed, "flowers", "dcb98e") == ""
		and Looks.paint(Looks.start(), "flowers", "7aa6de") == "")

	# Brokk's weapons: sold at the forge and nowhere else.
	var buyer := Inventory.open("")
	var stall := Wardrobe.new(buyer, "forge")
	check("the forge has its eight weapons and no sweets", stall.hands().size() == 9
		and stall.list_clothes().weapons.size() == 8 and not stall.list_clothes().has("clothes"))
	check("the boutique sells no weapons", Wardrobe.new(buyer, "clothing").hands().size() == 9
		and Wardrobe.new(buyer, "clothing").try_on({"item": "sword"}).has("error"))
	result = stall.try_on({"item": "lollipop"})
	check("and the forge no lollipops", result.has("error") and "Sword" in result.weapons)
	result = stall.try_on({"item": "hoodie"})
	check("nor clothes", result.has("error"))
	result = await stall.sell_clothes({"item": "a war hammer"}, buy)
	check("a war hammer is too dear for a new player", not result.sold and result.price == 260 and buyer.acorns == 50)
	asked.clear()
	result = await stall.sell_clothes({"item": "a wand"}, refuse)
	check("saying no to a weapon costs nothing", not result.sold and buyer.acorns == 50 and buyer.look.hand == "none")
	result = await stall.sell_clothes({"item": "the wand"}, buy)
	check("a wand is bought and held", result.sold and asked == [50] and buyer.acorns == 0 and buyer.look.hand == "wand"
		and buyer.how_many("wand") == 1)
	check("the smith is told what is held", "Right now they hold: Wand." in stall.scene(false, ""))
	result = await stall.sell_clothes({"colour": "blue"}, refuse)
	check("a weapon of theirs changes colour for free", result.sold and result.price == 0
		and buyer.look.dyes.wand == {"runes": "sky"})
	check("its runes are painted to glow, not the cloth's blue", Looks.paint(buyer.look, "wand", "gem_rune") == "4fc3ff"
		and Looks.paint(Looks.start(), "wand", "gem_rune") == "")
	result = stall.try_on({"item": "staff", "colour": "red"})
	check("a colour alone is for runes and crystal", stall.showing.dyes.staff == {"runes": "red", "crystal": "red"})
	result = stall.try_on({"part": "crystal", "colour": "teal"})
	check("or for the part named", stall.showing.dyes.staff == {"runes": "red", "crystal": "teal"}
		and result.wearing_to_look == "staff with red runes and teal crystal")
	check("and nothing glows brown", stall.try_on({"colour": "brown"}).has("error"))
	check("every weapon is held in its own way", stall.hands().slice(1).all(
		func(one: Dictionary) -> bool: return HandHold.HOLDS.has(one.id)))

	# Kept after a restart.
	var path := "user://test-save.json"
	DirAccess.remove_absolute(path)
	var kept := Inventory.open(path)
	kept.set_look(kept.look.merged({"hair": "curls", "eyes": "violet", "beard": "goatee",
		"dyes": {"smart": {"tie": "pink"}}, "hand": "teddy"}, true))
	kept.use_voucher("haircut")
	var again := Inventory.open(path)
	check("the look is kept after a restart", again.look == kept.look and again.look.dyes.smart.tie == "pink"
		and again.look.hand == "teddy")
	check("a used voucher stays used", again.vouchers == ["outfit"])
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version": 1, "acorns": 7, "items": {}}')
	file.close()
	again = Inventory.open(path)
	check("an older save gets the start's look and both vouchers", again.acorns == 7 and again.look == Looks.start()
		and again.vouchers == ["haircut", "outfit"])
	DirAccess.remove_absolute(path)

	await _fittings()


## Whether the bag has an item of that kind, with a picture, that changes `wear` of the look.
## Skin tones: the player's choice, and the townsfolk's own.
func _skins() -> void:
	var tones := Looks.offered("skins")
	check("there are eight skin tones, and a new player is fair", tones.size() == 8 and Looks.start().skin == "fair")
	var old_save := Looks.start()
	old_save.erase("skin")
	check("a look saved before there were tones is fair", Looks.known(old_save).skin == "fair")

	var someone := Character.of(Looks.start())
	root.add_child(someone)
	# what the hand and the face are painted with
	var hand := func() -> Color:
		var mesh: MeshInstance3D = someone._body.filter(
			func(m: MeshInstance3D) -> bool: return String(m.name) == "Base_Hand1")[0]
		return mesh.get_surface_override_material(0).get_shader_parameter("colour")
	var shade := func() -> Vector3: return someone._faces[0].get_shader_parameter("shade")
	check("fair skin is as it was", hand.call() == Color(Character.WARM.fff1e8) and shade.call() == Vector3.ONE)
	for tone: Dictionary in tones.filter(func(t: Dictionary) -> bool: return t.has("skin")):
		someone.wear(Looks.start().merged({"skin": tone.id}, true))
		var face: Color = Color("fff1e8") * Character.PICTURE_TINT  # the player's picture, as shown
		var turned: Vector3 = shade.call()
		check("%s skin colours hand and face alike" % tone.id, hand.call() == Color(tone.skin)
			and Color(face.r * turned.x, face.g * turned.y, face.b * turned.z).to_html(false) == tone.skin)
	someone.wear(Looks.start().merged({"skin": "deep", "accessory": "freckles"}, true))
	check("freckles follow the skin", someone._faces[0].get_shader_parameter("mark_shade") != Vector3.ONE)
	someone.wear(Looks.start().merged({"skin": "deep", "accessory": "plaster"}, true))
	check("a plaster does not", someone._faces[0].get_shader_parameter("mark_shade") == Vector3.ONE)
	root.remove_child(someone)
	someone.free()

	# A townsperson's face is one picture, so it has to be painted in their tone.
	for file: String in DirAccess.get_files_at("res://data/npcs"):
		var look := Looks.whole(Npc.load_file("res://data/npcs/" + file).look)
		if look.face == "mia":
			continue
		var tone := Looks.entry("skin", look.skin)
		var wanted := Color(tone.get("skin", Character.WARM.fff1e8))
		for picture: String in [look.face, look.face + "_lids"]:
			var image: Image = load(Character.FOLDER + "faces/%s.png" % picture).get_image()
			if image.is_compressed():
				image.decompress()
			var shown := image.get_pixel(4, 4) * Character.PICTURE_TINT
			check("%s is painted as their hands are" % picture, absf(shown.r - wanted.r) < 0.03
				and absf(shown.g - wanted.g) < 0.03 and absf(shown.b - wanted.b) < 0.03)

	var inventory := Inventory.open("")
	var wardrobe := Wardrobe.new(inventory)
	var result := wardrobe.preview_hair({"skin": "brown skin"})
	check("Theo shows a skin tone", wardrobe.showing.skin == "brown" and result.showing.skin == "Brown"
		and inventory.look.skin == "fair")
	check("and keeps it with the visit", wardrobe.keep_haircut() == "" and inventory.look.skin == "brown")


## The layers of the player's face, and what goes on it.
func _faces() -> void:
	var missing := {}
	for list: String in ["eye_shapes", "brows", "mouths", "accessories"]:
		var part: String = {"eye_shapes": "eye_shape", "brows": "brows", "mouths": "mouth", "accessories": "accessory"}[list]
		for choice: Dictionary in Looks.offered(list):
			var look := Looks.whole(Looks.start().merged({part: choice.id}, true))
			var files: Array = Looks.worn(look).map(func(f: String) -> String: return f + ".glb")
			var features := Looks.features(look)
			files.append_array(features.values().filter(func(f: String) -> bool: return f != "").map(
				func(f: String) -> String: return "faces/%s.png" % f))
			for file: String in files:
				if not ResourceLoader.exists(Character.FOLDER + file):
					missing[file] = true
	check("every face choice has its picture or model: %s" % [missing.keys()], missing.is_empty())
	check("there are six of each, and six things for the face", Looks.offered("eye_shapes").size() == 6
		and Looks.offered("brows").size() == 6 and Looks.offered("mouths").size() == 6
		and Looks.offered("accessories").size() == 7)

	var path := "user://face_test.json"
	var saved := Inventory.open(path)
	saved.set_look(saved.look.merged({"eye_shape": "round", "brows": "arched", "mouth": "pout",
		"accessory": "sunglasses"}, true))
	var again: Dictionary = Inventory.open(path).look
	check("the face is kept after a restart", again.eye_shape == "round" and again.brows == "arched"
		and again.mouth == "pout" and again.accessory == "sunglasses")
	DirAccess.remove_absolute(path)
	var old_save := Looks.start()
	for key: String in ["eye_shape", "brows", "mouth", "accessory"]:
		old_save.erase(key)
	check("a look saved before there were face choices gets today's face", Looks.known(old_save) == Looks.start())

	var townsperson := Looks.whole(Npc.load_file("res://data/npcs/nana.json").look.merged(
		{"face": "player", "eye_shape": "gentle", "mouth": "open"}, true))
	check("a townsperson given the layered face takes the same choices",
		Looks.features(townsperson).eyes == "eyes/gentle" and Looks.features(townsperson).mouth == "mouths/open")

	var theirs := Looks.whole(Npc.load_file("res://data/npcs/nana.json").look.merged({"eye_shape": "sharp"}))
	check("a townsperson's face is one picture, but takes a mark", Looks.features(theirs).eyes == ""
		and Looks.features(theirs.merged({"accessory": "freckles"}, true)).mark == "marks/freckles")

	var someone := Character.of(Looks.start())
	root.add_child(someone)
	var put := func(material: ShaderMaterial, name: String) -> String:
		var picture: Texture2D = material.get_shader_parameter(name)
		return picture.resource_path.get_file() if picture else ""
	var face: ShaderMaterial = someone._faces[0]
	check("the start's face is put together from its layers", face.get_shader_parameter("layered")
		and put.call(face, "eyes_layer") == "bright.png" and put.call(face, "mouth_layer") == "neutral.png"
		and put.call(face, "mark_layer") == "")
	someone.wear(Looks.start().merged({"eye_shape": "sleepy", "brows": "stern", "mouth": "grin",
		"accessory": "plaster"}, true))
	check("another choice changes them", put.call(face, "eyes_layer") == "sleepy.png"
		and put.call(face, "brows_layer") == "stern.png" and put.call(face, "mouth_layer") == "grin.png"
		and put.call(face, "mark_layer") == "plaster.png")
	var follows := true
	for colour: Dictionary in Looks.offered("colours"):
		someone.wear(Looks.start().merged({"colour": colour.id}, true))
		var brow: Vector4 = face.get_shader_parameter("brow")
		follows = follows and Color(brow.x, brow.y, brow.z).to_html(false) == colour.brow
	check("the eyebrows take the hair's colour, whichever it is", follows)
	someone.wear(Looks.start().merged({"eye_shape": "sleepy", "brows": "stern", "mouth": "grin",
		"accessory": "plaster"}, true))
	someone._process(10.0)
	check("they blink with their own eyes", put.call(face, "eyes_layer") == "sleepy_shut.png")
	someone.wear(Looks.start().merged({"accessory": "sunglasses"}, true))
	check("glasses go on and a mark comes off", someone._put_on["extra/sunglasses"].all(
		func(mesh: MeshInstance3D) -> bool: return mesh.visible) and put.call(face, "mark_layer") == "")
	someone.wear(Looks.start())
	check("and glasses come off", someone._put_on["extra/sunglasses"].all(
		func(mesh: MeshInstance3D) -> bool: return not mesh.visible))
	root.remove_child(someone)
	someone.free()

	var inventory := Inventory.open("")
	inventory.acorns = 100
	var wardrobe := Wardrobe.new(inventory)
	var shown := wardrobe.preview_hair({"eye_shape": "happy closed", "eyebrows": "thick", "mouth": "cat smile"})
	check("Theo shows eyes, eyebrows and a mouth", wardrobe.showing.eye_shape == "happy"
		and wardrobe.showing.brows == "thick" and wardrobe.showing.mouth == "cat" and shown.price == 0)
	check("they are part of the visit", wardrobe.keep_haircut() == "" and inventory.look.mouth == "cat"
		and inventory.acorns == 100)
	var listed: Array = wardrobe.list_clothes().for_the_face
	check("Lulu lists what is for the face", listed.size() == 6)
	var tried := wardrobe.try_on({"item": "sunglasses"})
	check("sunglasses can be tried on", wardrobe.showing.accessory == "sunglasses" and tried.price == 60
		and tried.wearing_to_look == "sunglasses" and inventory.look.accessory == "none")
	check("and bought", wardrobe.keep_thing("accessory") == "" and inventory.acorns == 40
		and inventory.look.accessory == "sunglasses" and inventory.owns("accessory", "sunglasses"))
	wardrobe.show({"accessory": "none"})
	check("and taken off for nothing", wardrobe.keep_thing("accessory") == "" and inventory.acorns == 40
		and inventory.look.accessory == "none" and inventory.owns("accessory", "sunglasses"))


## The materials on the meshes of a part's file.
func _materials(file: String) -> Array:
	var model: Node = (load(Character.FOLDER + file + ".glb") as PackedScene).instantiate()
	var out := []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for n in mesh.mesh.get_surface_count():
			out.append(mesh.mesh.surface_get_material(n).resource_name.get_slice(".", 0))
	model.free()
	return out


## A knee bends as one piece: what is by it hangs on the thigh and the shin both, or the two come
## apart in the stride and what is inside shows. Trousers also leave no bare leg under them.
func _knees() -> void:
	var character := Character.of(Looks.start())
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var knee := skeleton.get_bone_global_rest(skeleton.find_bone("Shin1")).origin.y
	character.free()
	var files: Array = ["body"] + Looks.data().outfits.map(
		func(outfit: Dictionary) -> String: return "outfit/" + outfit.id)
	var stiff := []
	var bare := []
	for file: String in files:
		var model: Node = (load(Character.FOLDER + file + ".glb") as PackedScene).instantiate()
		var over_knee := false  # clothed there too, unlike between shorts and socks
		var up_thigh := false
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for s in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(s)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				var per := bones.size() / points.size()
				for i in points.size():
					var on := {}
					for j in range(i * per, (i + 1) * per):
						if weights[j] > 0.05:
							on[String(mesh.skin.get_bind_name(bones[j])).rstrip("-1")] = true
					if not (on.has("Thigh") or on.has("Shin")):
						continue
					var height := points[i].y - knee
					up_thigh = up_thigh or height > 20.0
					over_knee = over_knee or (height > 0.5 and height < 4.5)
					if absf(height) < 1.5:
						if not (on.has("Thigh") and on.has("Shin")) and file not in stiff:
							stiff.append(file)
		model.free()
		if file != "body" and over_knee and up_thigh:
			var hidden := Looks.hidden(Looks.whole(Looks.start().merged({"outfit": file.get_file()}, true)))
			if not ["Base_Thigh1", "Base_Thigh-1", "Base_Shin1", "Base_Shin-1"].all(
					func(part: String) -> bool: return part in hidden):
				bare.append(file.get_file())
	check("knees bend in one piece: %s" % [stiff], stiff.is_empty())
	check("trousers hide the bare leg: %s" % [bare], bare.is_empty())


## The player and the townsfolk are one kind of character, dressed by data.
func _parts_of_everyone() -> void:
	var looks: Array[Dictionary] = []
	for list: String in ["hair", "beard", "outfit"]:
		for choice: Dictionary in Looks.data()[Looks.LISTS[list]]:
			looks.append(Looks.start().merged({list: choice.id}, true))
	for extra: Dictionary in Looks.data().extras:
		looks.append(Looks.start().merged({"extras": [extra.id]}, true))
	var npcs := Npc.everyone()
	for npc in npcs:
		looks.append(npc.look)
	var missing := {}
	for look: Dictionary in looks:
		var whole := Looks.whole(look)
		for file in Looks.worn(whole):
			if not ResourceLoader.exists(Character.FOLDER + file + ".glb"):
				missing[file] = true
		if whole.colour != "" and not ResourceLoader.exists(Character.FOLDER + "hair_colours/%s.png" % whole.colour):
			missing["hair colour " + whole.colour] = true
	check("every part in the data has its model: %s" % [missing.keys()], missing.is_empty())

	var faceless := []
	for face: Dictionary in Looks.data().faces:
		for picture: String in [str(face.get("picture", "%s.png" % face.id)), "%s.png" % face.get("lids", "%s_lids" % face.id)]:
			if not ResourceLoader.exists(Character.FOLDER + "faces/" + picture):
				faceless.append(picture)
	check("every face has its pictures: %s" % [faceless], faceless.is_empty())

	var flat := []
	for list: String in ["hair", "beard"]:
		for choice: Dictionary in Looks.data()[Looks.LISTS[list]]:
			for material: String in choice.get("shades", {}):
				if material not in _materials("%s/%s" % [list, choice.id]):
					flat.append("%s/%s/%s" % [list, choice.id, material])
	check("flat hair colours that follow the hair colour are on the model: %s" % [flat], flat.is_empty())

	check("there are twenty-three townsfolk", npcs.size() == 23)
	var unmade := []
	for npc in npcs:
		var character := Character.of(npc.look)
		root.add_child(character)
		var worn: Array = character.find_children("*", "MeshInstance3D", true, false).filter(
			func(mesh: MeshInstance3D) -> bool: return mesh.visible)
		var bare := worn.filter(func(mesh: MeshInstance3D) -> bool:
			return range(mesh.mesh.get_surface_count()).any(
				func(n: int) -> bool: return mesh.get_surface_override_material(n) == null))
		character.play(npc.action)
		if worn.is_empty() or not bare.is_empty() or character.animation() != npc.action:
			unmade.append(npc.name)
		root.remove_child(character)
		character.free()
	check("every townsperson is made and painted from data: %s" % [unmade], unmade.is_empty())

	var someone := Character.of(npcs.filter(func(n: Npc) -> bool: return n.name == "Theo")[0].look)
	root.add_child(someone)
	someone.wear(Looks.start().merged({"hair": "rowan", "colour": "rose", "outfit": "bram", "hand": "teddy"}, true))
	var worn := Looks.worn(Looks.whole(someone.look))
	check("anyone can put on anyone's parts", worn == ["hair/rowan", "outfit/bram"]
		and worn.all(func(file: String) -> bool: return someone._put_on[file].all(
			func(mesh: MeshInstance3D) -> bool: return mesh.visible))
		and someone._put_on["hair/theo"].all(func(mesh: MeshInstance3D) -> bool: return not mesh.visible)
		and someone.find_child("hand", true, false) != null)
	root.remove_child(someone)
	someone.free()

	check("the townsfolk's own parts are not for the player",
		Looks.offered("hair").size() == 8 and Looks.offered("colours").size() == 6 and Looks.offered("beards").size() == 6
		and Looks.offered("outfits").size() == 7
		and Looks.known({"hair": "theo", "colour": "rowan", "outfit": "bram", "beard": "gus"}) == Looks.start())

	var places := {}
	for area: String in ["cafe", "barber", "clothing", "restaurant", "furniture", "estate", "seeds", "library",
			"forge"]:
		var folder := "res://assets/cafe/" if area == "cafe" else "res://assets/shops/"
		var file := folder + ("layout.json" if area == "cafe" else area + ".json")
		places[area] = JSON.parse_string(FileAccess.get_file_as_string(file)).staff.size()
	check("everyone who works has a place to stand", npcs.all(func(n: Npc) -> bool:
		return n.works.is_empty() or n.works.has("spot") or int(n.works.place) < places.get(n.works.at, 0)))


func _in_bag(id: String, kind: String, wear: Dictionary) -> bool:
	var item: Dictionary = Inventory.catalogue().get(id, {})
	return item.get("kind") == kind and item.get("wear") == wear and ResourceLoader.exists("res://assets/ui/bag/%s.png" % id)


## At the barber's and the boutique, by voice and by clicking.
func _fittings() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var port := fake.start()
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	world.api.open(port, fake.token)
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

	for shop: String in ["barber", "clothing"]:
		world.go_to(shop)
		await process_frame
		var person: Dictionary = world.area.people[0]
		var floor_of := _walkable(world.area, world.area.spawn, 0.2)
		check("%s can be walked up to" % person.name, _within(floor_of, person.at, world.TALK_REACH))

	world.go_to("barber")
	await process_frame
	var theo: Vector2 = world.area.people[0].at
	var spot: Vector2 = world.area.pushed_out(theo + Vector2(0, 1.2))
	world.player.position = Vector3(spot.x, 0, spot.y)
	world.use()
	check("E starts a talk with Theo, style book shut", world.dialog != null and world.book == null
		and Vector2(world.player.position.x, world.player.position.z).distance_to(spot) < 0.01)
	var talk: Conversation = world.dialog.conversation
	await settle.call(func() -> bool: return talk.state == Conversation.State.SPEAKING)
	var say := func(words: String) -> void:
		talk.messages.append({"role": "user", "content": words})
		talk._answer(talk._turn)  # not awaited: it may wait for the card
	await say.call("Can you show me the styles?")
	await settle.call(func() -> bool: return world.book != null)
	check("asking opens the style book", world.book != null and not world.book.clothes)
	await settle.call(func() -> bool: return talk.state == Conversation.State.SPEAKING)
	await key.call(KEY_ESCAPE)
	check("Esc shuts the book and the talk goes on", world.book == null and world.dialog != null
		and Vector2(world.player.position.x, world.player.position.z).distance_to(spot) < 0.01)
	await say.call("Show me the styles again.")
	await settle.call(func() -> bool: return world.book != null)
	world.book.find_child("choice_curls", true, false).pressed.emit()
	check("the barber can see what is picked in the book", "hairstyle Curls" in Prompt.system(talk.npc, "en")
		and "(before: Bob)" in Prompt.system(talk.npc, "en"))
	world.book.find_child("close", true, false).pressed.emit()
	check("Close shuts it and takes the style off", world.book == null and world.player.look == world.inventory.look)
	await say.call("Show me the styles once more.")
	await settle.call(func() -> bool: return world.book != null)
	await say.call("Could I have curls, and green eyes?")
	await settle.call(func() -> bool: return world.player.look.hair == "curls")
	check("asking shows it on the player", world.player.look.hair == "curls" and world.player.look.eyes == "green"
		and world.inventory.look.hair == "bob")
	await say.call("Cut it!")
	await settle.call(func() -> bool: return world.card != null)
	await settle.call(func() -> bool: return "voucher" in talk.reply)
	check("keeping it asks first", world.card != null and "voucher" in talk.reply)
	await key.call(KEY_ENTER)
	check("a yes keeps it", world.inventory.look.hair == "curls" and world.inventory.acorns == 50)

	world.book.show_tab("skin")
	world.book.find_child("choice_deep", true, false).pressed.emit()
	check("a click shows a skin tone", world.player.look.skin == "deep" and world.inventory.look.skin == "fair")
	world.book.find_child("choice_fair", true, false).pressed.emit()
	world.book.show_tab("beard")
	world.book.find_child("choice_full", true, false).pressed.emit()
	check("a click shows a beard", world.player.look.beard == "full" and world.inventory.look.beard == "none")
	await key.call(KEY_ENTER)
	check("Enter keeps it, for 50", world.inventory.look.beard == "full" and world.inventory.acorns == 0)
	world.book.find_child("choice_goatee", true, false).pressed.emit()
	check("without acorns the button is off", world.book.find_child("do", true, false).disabled)
	await key.call(KEY_ESCAPE)
	await key.call(KEY_ESCAPE)  # the book first, then the talk
	check("leaving takes off what was not paid for", world.book == null and world.wardrobe == null
		and world.player.look == world.inventory.look and world.player.look.beard == "full")
	check("and the player steps back", Vector2(world.player.position.x, world.player.position.z).distance_to(spot) < 0.01)

	world.go_to("clothing")
	await process_frame
	var lulu: Vector2 = world.area.people[0].at
	spot = world.area.pushed_out(lulu + Vector2(-1.0, 0.4))
	world.player.position = Vector3(spot.x, 0, spot.y)
	world.use()
	check("E starts a talk with Lulu, clothes not shown yet", world.dialog != null and world.book == null)
	await key.call(KEY_B)
	check("no key opens the rail", world.book == null)
	var stylist: Conversation = world.dialog.conversation
	await settle.call(func() -> bool: return stylist.state == Conversation.State.SPEAKING)
	stylist.messages.append({"role": "user", "content": "Show me the clothes, please."})
	stylist._answer(stylist._turn)
	await settle.call(func() -> bool: return world.book != null)
	check("asking Lulu opens the clothes rail", world.book != null and world.book.clothes)
	check("she can see what is worn", "Right now they are wearing: Café dress" in Prompt.system(stylist.npc, "en")
		and "they are not trying anything yet." in Prompt.system(stylist.npc, "en"))
	world.book.find_child("choice_sweater", true, false).pressed.emit()
	check("a click tries it on", world.player.look.outfit == "sweater" and world.inventory.look.outfit == "cafe")
	world.book.find_child("choice_hoodie", true, false).pressed.emit()
	await process_frame
	world.book.find_child("swatch_mint", true, false).pressed.emit()
	await process_frame
	world.book.find_child("part_shorts", true, false).pressed.emit()
	await process_frame
	world.book.find_child("swatch_pink", true, false).pressed.emit()
	await process_frame
	check("each part takes its own swatch", world.player.look.dyes.hoodie == {"hoodie": "mint", "shorts": "pink"})
	var seen := Prompt.system(stylist.npc, "en")
	check("she is told the new outfit is what they wear", "Right now they are wearing: Hoodie (mint hoodie, pink shorts)" in seen
		and "wearing: Café dress" not in seen)
	check("and that it is only being tried", "The Hoodie is only being tried on" in seen
		and "Before it they had Café dress" in seen)
	await stylist.say("Hello.")  # something recorded, for the feedback
	await stylist.press()
	await stylist.release()
	await settle.call(func() -> bool: return stylist.state == Conversation.State.SPEAKING)
	stylist._scored_take = ""  # as if the score had not been asked for ahead
	world.dialog.open_feedback()
	var advice := func() -> String: return world.dialog.find_child("advice", true, false).text
	check("the feedback opens at once, before there is a score", world.dialog.is_showing_feedback()
		and advice.call().begins_with("Listening"))
	check("the rail makes way for the feedback", not world.book.visible)
	await settle.call(func() -> bool: return not advice.call().begins_with("Listening"))
	check("and the score fills in", not advice.call().begins_with("Listening"))
	await key.call(KEY_ESCAPE)
	check("and comes back after it", world.book != null and world.book.visible and not world.dialog.is_showing_feedback())
	world.book.find_child("do", true, false).pressed.emit()
	await settle.call(func() -> bool: return world.card != null)
	check("buying asks first", world.card != null)
	await key.call(KEY_ENTER)
	await process_frame
	check("the hoodie is theirs and on", world.inventory.look.outfit == "hoodie" and world.inventory.how_many("hoodie") == 1)

	world.inventory.acorns = 100
	world.book.find_child("tab_hand", true, false).pressed.emit()
	await process_frame
	world.book.find_child("choice_umbrella", true, false).pressed.emit()
	for i in 3:
		await process_frame
	var hand: HandHold = world.player.find_child("hand", true, false)
	check("a click puts it in the hand, held out", hand != null and hand.active and hand.thing.visible
		and hand.thing.position.x < HandHold.GRIP.x and world.inventory.look.hand == "none")
	world.book.find_child("swatch_purple", true, false).pressed.emit()
	await process_frame
	check("a swatch colours what is in the hand", world.player.look.dyes.umbrella == {"canopy": "purple"})
	world.book.find_child("do", true, false).pressed.emit()
	await settle.call(func() -> bool: return world.card != null)
	await key.call(KEY_ENTER)
	await process_frame
	check("buying it keeps it there", world.inventory.look.hand == "umbrella" and world.inventory.acorns == 10
		and world.inventory.look.dyes.umbrella.canopy == "purple")
	world.book.find_child("choice_flowers", true, false).pressed.emit()
	await process_frame
	world.book.find_child("swatch_red", true, false).pressed.emit()
	await process_frame
	world.book.find_child("swatch_mixed", true, false).pressed.emit()
	await process_frame
	check("the mixed flowers can be had back", Looks.dyes(world.player.look, "flowers").flowers == "")
	world.book.find_child("choice_umbrella", true, false).pressed.emit()
	await process_frame

	var talking: Conversation = world.dialog.conversation
	await settle.call(func() -> bool: return talking.state == Conversation.State.SPEAKING)
	talking.messages.append({"role": "user", "content": "Can I see a purple hoodie with yellow shorts?"})
	talking._answer(talking._turn)
	await settle.call(func() -> bool: return world.player.look.dyes.get("hoodie", {}).get("shorts", "") == "yellow")
	check("colours can be asked for by voice", world.player.look.dyes.hoodie == {"hoodie": "purple", "shorts": "yellow"}
		and world.inventory.look.dyes.hoodie.hoodie == "mint")
	await key.call(KEY_ESCAPE)
	await key.call(KEY_ESCAPE)
	check("leaving keeps what was bought and no more", world.player.look == world.inventory.look)

	await key.call(KEY_I)
	world.bag.show_tab("thing")
	check("the thing held is in the bag", world.bag.picked == "umbrella")
	await key.call(KEY_ENTER)
	await process_frame
	check("it can be put away", world.inventory.look.hand == "none" and not hand.active and not hand.thing.visible)
	await key.call(KEY_ENTER)
	check("and held again", world.inventory.look.hand == "umbrella" and hand.active)

	world.bag.show_tab("outfit")
	check("the outfits are in the bag", world.bag.picked == "cafe")
	await key.call(KEY_ENTER)
	check("Wear puts the dress back on", world.inventory.look.outfit == "cafe" and world.player.look.outfit == "cafe")
	check("wearing is not using up", world.inventory.how_many("cafe") == 1)
	world.bag.pick("hoodie")
	await key.call(KEY_ENTER)
	check("and the hoodie again, in its colours", world.player.look.outfit == "hoodie"
		and world.player.look.dyes.hoodie.shorts == "pink")

	world.close_bag()
	world.go_to("forge")
	await process_frame
	var brokk: Vector2 = world.area.people[0].at
	var counter: Vector2 = world.area.pushed_out(brokk + Vector2(-0.4, 1.4))
	world.player.position = Vector3(counter.x, 0, counter.y)
	world.inventory.acorns = 200
	world.use()
	check("E starts a talk with Brokk, weapons not shown yet", world.dialog != null and world.book == null)
	var smith: Conversation = world.dialog.conversation
	var tell := func(words: String) -> void:
		smith.messages.append({"role": "user", "content": words})
		smith._answer(smith._turn)
	await settle.call(func() -> bool: return smith.state == Conversation.State.SPEAKING)
	await tell.call("Show me the weapons, please.")
	await settle.call(func() -> bool: return world.book != null)
	check("asking Brokk opens his weapons", world.book != null and world.book.weapons
		and world.book.find_child("choice_sword", true, false) != null
		and world.book.find_child("choice_lollipop", true, false) == null
		and Vector2(world.player.position.x, world.player.position.z).distance_to(Vector2(3.85, 1.85)) < 0.01)
	world.book.find_child("choice_bow", true, false).pressed.emit()
	for i in 3:
		await process_frame
	var grip: HandHold = world.player.find_child("hand", true, false)
	check("the bow goes in the other hand", grip != null and grip.id == "bow" and grip.thing.position.x > 0.0)
	world.book.find_child("choice_sword", true, false).pressed.emit()
	for i in 3:
		await process_frame
	check("a click puts the sword in the hand to try", grip != null and grip.active and grip.thing.mesh != null
		and world.player.look.hand == "sword" and world.inventory.look.hand == "umbrella")
	world.book.find_child("swatch_sky", true, false).pressed.emit()
	await process_frame
	check("a swatch colours its runes", world.player.look.dyes.sword == {"runes": "sky"})
	world.book.find_child("do", true, false).pressed.emit()
	await settle.call(func() -> bool: return world.card != null)
	await key.call(KEY_ENTER)
	await process_frame
	check("and buying it keeps it", world.inventory.look.hand == "sword" and world.inventory.acorns == 80
		and world.inventory.look.dyes.sword == {"runes": "sky"})
	await settle.call(func() -> bool: return smith.state == Conversation.State.SPEAKING)
	await tell.call("I want to buy the wand.")
	await settle.call(func() -> bool: return world.card != null)
	check("a weapon asked for by voice is confirmed first", world.card != null and world.inventory.acorns == 80)
	await key.call(KEY_ENTER)
	await settle.call(func() -> bool: return world.inventory.look.hand == "wand")
	check("then it is theirs", world.inventory.acorns == 30 and world.inventory.how_many("sword") == 1)
	await settle.call(func() -> bool: return smith.state == Conversation.State.SPEAKING)
	await tell.call("I will take the wand with pink runes.")
	await settle.call(func() -> bool: return world.inventory.look.dyes.wand.runes == "pink")
	check("a colour asked for by voice is kept, free", world.inventory.look.dyes.wand == {"runes": "pink"}
		and world.inventory.acorns == 30)
	await key.call(KEY_ESCAPE)
	await key.call(KEY_ESCAPE)
	check("leaving the forge's talk keeps what was bought", world.dialog == null and world.player.look == world.inventory.look)
	await key.call(KEY_I)
	world.bag.show_tab("thing")
	world.bag.pick("sword")
	await key.call(KEY_ENTER)
	await process_frame
	check("the sword can be taken up again from the bag", world.inventory.look.hand == "sword")

	for id: String in Inventory.catalogue():
		world.inventory.add(id)
	world.bag.show_tab("")
	await process_frame
	check("a full bag scrolls", world.bag.find_child("item_" + Inventory.catalogue().keys()[-1], true, false) != null)
	world.queue_free()


func _furniture() -> void:
	var layout: Dictionary = {}
	for path: String in Furniture.LAYOUTS:
		layout.merge(JSON.parse_string(FileAccess.get_file_as_string(path)))
	var catalogue := Inventory.catalogue()
	var listed: Array = catalogue.keys().filter(func(id: String) -> bool: return catalogue[id].kind == "furniture")
	check("every piece is described, modelled and pictured", listed.size() == layout.size() and listed.all(
		func(id: String) -> bool:
			return layout.has(id) and ResourceLoader.exists("res://assets/ui/bag/%s.png" % id) \
				and Furnishings.model(id) != null))
	check("Juno sells only what there is", Furniture.data().sold.keys().all(Furniture.is_piece))

	var mine := Inventory.open("")
	var outside: int = Furniture.data().rooms.yard.size()
	check("a new player has a furnished room and yard", mine.rooms.home.size() == 11 and mine.rooms.yard.size() == outside and outside > 50)
	check("and materials to start with", mine.how_many("pumpkin") == 4 and mine.how_many("lily") == 2)
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	check("each sound has a plant of its own", Inventory.catalogue().melon.name == "Melon"
		and not Inventory.catalogue().thistle.has("ipa") and Inventory.catalogue().size() == items.size() + 39 * 2 + FishRun.data().fish.size())
	var wanted := {}
	for id: String in Furniture.data().sold:
		for material: String in Furniture.materials_of(id):
			wanted[Farm.grown_from(material)] = true
	check("furniture asks for harvests only, and every sound is wanted", not wanted.has("")
		and wanted.size() == SoundRun.data().sounds.size())
	check("acorns and materials are both needed", not mine.buy_furniture("chair") and mine.how_many("chair") == 0)
	mine.acorns = 1000
	check("a piece is paid in both", mine.buy_furniture("sofa") and mine.acorns == 500 and mine.how_many("sofa") == 1
		and mine.how_many("melon") == 2 and mine.how_many("mango") == 2 and mine.how_many("tomato") == 2)
	mine.acorns = 2000
	check("and not without the materials", mine.buy_furniture("sofa") and not mine.buy_furniture("sofa")
		and mine.how_many("sofa") == 2 and mine.acorns == 1500)
	var yes := func(_id: String) -> bool: return true
	var no := func(_id: String) -> bool: return false
	var buyer := Inventory.open("")
	var sale: Dictionary = await Furniture.sell("a chair", buyer, yes)
	check("too few acorns are told", not sale.sold and sale.has("price"))
	buyer.acorns = 2000
	sale = await Furniture.sell("the chair", buyer, no)
	check("saying no to furniture costs nothing", not sale.sold and buyer.acorns == 2000 and buyer.how_many("pumpkin") == 4)
	sale = await Furniture.sell("chair", buyer, yes)
	check("a yes buys a piece", sale.sold and buyer.how_many("chair") == 1 and buyer.how_many("pumpkin") == 2)
	sale = await Furniture.sell("a piano", buyer, yes)
	check("only what is sold is sold", not sale.sold and sale.has("sold_here"))
	check("a piece is found as it is said", Furniture.find("the round rug", ["rug", "round_rug"]) == "round_rug"
		and Furniture.find("two chairs", ["chair"]) == "chair" and Furniture.find("armchair", ["chair"]) == "")
	var wants: Dictionary = Furniture.request_materials("bookshelf", Inventory.new())
	check("Juno says what a piece still needs", wants.still_missing == "4 carrots")

	var path := "user://test-furniture.json"
	DirAccess.remove_absolute(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version": 1, "acorns": 7, "items": {}}')
	file.close()
	var old := Inventory.open(path)
	check("a save from before furniture gets it once", old.rooms.home.size() == 11 and old.how_many("pumpkin") == 4)
	var was_saved := FileAccess.open(path, FileAccess.WRITE)
	was_saved.store_string('{"version": 1, "acorns": 7, "items": {"cotton": 5}, "rooms": {}}')
	was_saved.close()
	check("cotton from before sounds were kept becomes melons", Inventory.open(path).how_many("melon") == 5)
	was_saved = FileAccess.open(path, FileAccess.WRITE)
	was_saved.store_string('{"version": 1, "acorns": 7, "items": {"reeds_th": 2, "flower_fleece": 1, "flower_bed": 1}, "rooms": {}}')
	was_saved.close()
	var renamed := Inventory.open(path)
	check("a sound's material becomes its plant, and furniture stays", renamed.how_many("thistle") == 2
		and renamed.how_many("leek") == 1 and renamed.how_many("flower_bed") == 1)
	old.put_away("home", 0)
	check("a piece put away is stored", old.rooms.home.size() == 10 and old.how_many("bed") == 1)
	check("and can be put out", old.place("yard", "bed", 0.0, 4.0, 90) and old.how_many("bed") == 0)
	var again := Inventory.open(path)
	check("the rooms are kept after a restart", again.rooms.home.size() == 10 and again.rooms.yard.size() == outside + 1
		and again.rooms.yard[-1] == {"id": "bed", "x": 0.0, "z": 4.0, "turn": 90} and again.how_many("pumpkin") == 4)
	check("nothing stored cannot be placed", not again.place("home", "piano", 0, 0, 0) and not again.place("home", "sofa", 0, 0, 0))
	DirAccess.remove_absolute(path)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	root.add_child(world)
	await process_frame
	for room: String in Furnishings.ROOMS:
		world.go_to(room)
		var there: Furnishings = world.area.furnishings
		for i in there.pieces().size():
			var piece: Dictionary = there.pieces()[i]
			check("the %s starts where it can stand (%s)" % [piece.id, room],
				there.fits(piece.id, Vector2(piece.x, piece.z), piece.turn, i))
	world.go_to("home")
	var area: Area = world.area
	var home: Furnishings = area.furnishings
	check("furniture is walked round", area.pushed_out(Vector2(-2.5, -0.8)).distance_to(Vector2(-2.5, -0.8)) > 0.3)
	check("and sat on", area.seats.size() == 3)
	world.inventory.acorns = 5000
	world.inventory.add("chair", 4)
	check("a piece cannot stand on another", not home.fits("chair", Vector2(-2.5, -0.8), 0))
	check("or through a wall", not home.fits("chair", Vector2(3.2, 0), 0))
	check("or in the doorway", not home.fits("chair", HomeArea.DOOR, 0))
	check("but a rug goes under things", home.fits("round_rug", Vector2(-1.8, -0.8), 0))
	var right := Vector2.RIGHT
	for asked: Array in [["next to", "window"], ["left of", "window"], ["in front of", "dresser"], ["next to", "bed"],
			["in the middle of", "room"], ["next to", "left wall"], ["behind", "stool"]]:
		var spot := home.spot_for("chair", asked[0], asked[1], right)
		check("a chair finds a place %s the %s" % asked, not spot.has("error")
			and home.fits("chair", Vector2(spot.x, spot.z), spot.turn))
	var by_window := home.spot_for("chair", "next to", "window", right)
	check("next to the window is by the window", Vector2(by_window.x, by_window.z).distance_to(Vector2(0, -2.5)) < 1.3)
	var under := home.spot_for("round_rug", "under", "bed", right)
	check("a rug goes under the bed", not under.has("error") and Vector2(under.x, under.z).distance_to(Vector2(-2.5, -0.8)) < 1.0)
	check("a chair does not", home.spot_for("chair", "under", "bed", right).has("error"))
	check("an unknown place is said", home.spot_for("chair", "next to", "piano", right).has("error"))

	# By hand: the mouse's part, done by the calls it makes.
	var press := func(code: Key) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	await press.call(KEY_F)
	check("F starts arranging", world.arrange != null and not world._taskbar.visible)
	check("what is stored is shown", world.arrange.find_child("choice_chair", true, false) != null)
	world.pick_stored("chair")
	world.move_held(Vector2(-2.5, -0.8))
	check("a taken spot is refused", not world.put_down() and not world.holding.is_empty())
	world.move_held(Vector2(0, 0.5))
	await press.call(KEY_R)
	check("R turns the piece in hand", world.holding.turn == 45)
	check("a free spot takes it", world.put_down() and world.holding.is_empty() and world.inventory.how_many("chair") == 3
		and home.pieces()[-1].id == "chair" and area.seats.size() == 4)
	world.pick_up(home.pieces().size() - 1)
	world.move_held(Vector2(1.0, 0.5))
	await press.call(KEY_ESCAPE)
	check("Esc lets go where it was", world.arrange != null and world.holding.is_empty() and home.pieces()[-1].x == 0.0)
	world.pick_up(home.pieces().size() - 1)
	await press.call(KEY_X)
	check("X puts it away", world.inventory.how_many("chair") == 4 and home.pieces().size() == 11 and area.seats.size() == 3)
	await press.call(KEY_ESCAPE)
	check("Esc again is done", world.arrange == null and world._taskbar.visible)

	# The mouse itself: a click picks up, another puts down, and a drag only turns the view.
	await press.call(KEY_F)
	for i in 90:  # the view rises
		await process_frame
	var button := func(at: Vector2, down: bool) -> void:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame
	var stool: Vector2 = world._camera.unproject_position(Vector3(1.7, 0.4, 0.35))
	var clear: Vector2 = world._camera.unproject_position(Vector3(1.2, 0.0, 1.3))
	await button.call(stool, true)
	await button.call(stool, false)
	check("a click picks a piece up", not world.holding.is_empty() and world.holding.id == "stool")
	await button.call(clear, true)
	await button.call(clear, false)
	var moved: Dictionary = home.pieces().filter(func(p: Dictionary) -> bool: return p.id == "stool")[0]
	check("another puts it down", world.holding.is_empty() and Vector2(moved.x, moved.z).distance_to(Vector2(1.2, 1.3)) < 0.35)
	await button.call(clear + Vector2(80, 0), true)
	await button.call(clear + Vector2(200, 0), false)
	check("a drag picks up nothing", world.holding.is_empty())
	await press.call(KEY_F)

	# By voice: ringing Juno.
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	world.api.open(fake.start(), fake.token)
	var settle := func(until: Callable) -> void:
		for i in 300:
			if until.call():
				return
			await process_frame
	var say := func(words: String) -> void:
		fake.heard = words
		var talk: Conversation = world.dialog.conversation
		await settle.call(func() -> bool: return talk.state != Conversation.State.THINKING)
		var before := talk.messages.size()
		talk.press()
		await create_timer(0.1).timeout
		talk.release()
		await settle.call(func() -> bool: return talk.messages.size() >= before + 4)
	await press.call(KEY_F)
	world.call_juno()
	check("Juno answers the phone", world.dialog != null and world.arrange.calling)
	await say.call("Put the chair next to the window, please.")
	check("a piece is placed by voice", home.pieces().size() == 12 and home.pieces()[-1].id == "chair"
		and world.inventory.how_many("chair") == 3 and Vector2(home.pieces()[-1].x, home.pieces()[-1].z).distance_to(Vector2(0, -2.5)) < 1.3)
	var was := Vector2(home.pieces()[-1].x, home.pieces()[-1].z)
	await say.call("Move the chair in front of the dresser.")
	check("and moved", home.pieces().size() == 12 and Vector2(home.pieces()[-1].x, home.pieces()[-1].z) != was)
	await say.call("Put away the chair.")
	check("and put away", home.pieces().size() == 11 and world.inventory.how_many("chair") == 4)

	# Buying over the phone.
	world.inventory.acorns = 1000
	var sofas: int = world.inventory.how_many("sofa")
	for material: String in Furniture.materials_of("sofa"):
		world.inventory.add(material, 10)
	await say.call("I want to buy a sofa.")
	await settle.call(func() -> bool: return world.card != null)
	check("buying on the phone asks first", world.card != null and world.inventory.how_many("sofa") == sofas)
	world.card.answer(true)
	await settle.call(func() -> bool: return world.inventory.how_many("sofa") == sofas + 1)
	check("a yes buys it over the phone", world.inventory.how_many("sofa") == sofas + 1 and world.inventory.acorns == 500)
	await settle.call(func() -> bool: return world.dialog.conversation.state != Conversation.State.THINKING)
	await say.call("Show me the catalogue.")
	check("and shows her catalogue", world.book is FurnitureBook)
	world._end_talk()
	check("hanging up shuts it", world.book == null)
	check("hanging up leaves arranging on", world.dialog == null and world.arrange != null and not world.arrange.calling)
	world.go_to("yard")
	check("leaving the room ends arranging", world.arrange == null)

	# Buying at the furniture shop.
	world.go_to("furniture")
	await process_frame
	var juno: Dictionary = world.area.people[0]
	world.talk_to(juno)
	await say.call("Show me the catalogue.")
	check("Juno opens the catalogue", world.book is FurnitureBook)
	var book: FurnitureBook = world.book
	book.pick("parasol_table")
	var lacking: Node = book.find_child("need_soybean", true, false)
	check("what a piece takes stands beside its price", lacking != null
		and lacking.find_child("count", true, false).text == "0/2"
		and lacking.get_child(0).texture.resource_path == "res://assets/ui/harvest/soybean.png"
		and lacking.get_parent().get_child(0).find_child("amount", true, false).text == "400"
		and book.find_child("do", true, false).disabled)
	var hint: Node = lacking._make_custom_tooltip(lacking.tooltip_text)
	check("hovered, a material says what it is and how to get it",
		hint.get_children().map(func(x: Label) -> String: return x.text)
		== ["Soybean", "Grow it from the “oy” seed, sold by Barnaby.", "You have 0. This takes 2."])
	hint.free()
	book.pick("table")
	world.inventory.add("blueberry", 20)
	book.choose()
	await settle.call(func() -> bool: return world.card != null)
	check("buying asks first", world.card != null and world.inventory.how_many("table") == 0)
	var asked_for: Node = world.card.find_child("need_blueberry", true, false)
	check("and shows what it takes beside the price", asked_for != null
		and asked_for.find_child("count", true, false).text == "%d/4" % world.inventory.how_many("blueberry"))
	var coins: int = world.inventory.acorns
	world.card.answer(true)
	await settle.call(func() -> bool: return world.inventory.how_many("table") == 1)
	check("a yes buys it from the book", world.inventory.how_many("table") == 1 and world.inventory.acorns == coins - 200)
	world._end_talk()
	check("the book shuts with the talk", world.book == null and world.dialog == null)
	world.queue_free()
	fake.queue_free()
	await process_frame


## The yard's own things, which are pieces too: trees, paving and the plots to plant in.
func _outdoor() -> void:
	var buyer := Inventory.open("")
	buyer.acorns = 100
	check("a square of paving costs acorns only", buyer.buy_furniture("cobbles") and buyer.acorns == 80)
	check("and says so", Furniture.request_materials("a plot", buyer).needs == "no materials")
	check("the yard's own things are all sold", Furniture.data().rooms.yard.all(
		func(p: Array) -> bool: return Furniture.sold(p[0])))
	check("any tree answers to tree", Furniture.find("the tree", ["rock", "pine"]) == "pine")
	check("but its own name wins", Furniture.find("rose bush", ["bush", "rose_bush"]) == "rose_bush"
		and Furniture.find("plot", ["raised_bed", "plot"]) == "plot")
	check("Juno lists one kind at a time", Furniture.list(buyer, "ground").furniture.size() == 7
		and Furniture.list(buyer).furniture.size() == Furniture.data().sold.size())

	var path := "user://test-outdoor.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version": 1, "acorns": 7, "items": {}, "rooms": {"home": [], "yard": []}}')
	file.close()
	var old := Inventory.open(path)
	check("a yard saved before it had trees gets them", old.rooms.yard.any(
		func(p: Dictionary) -> bool: return p.id == "oak"))
	var count: int = old.rooms.yard.size()
	old.put_away("yard", 0)
	check("once", Inventory.open(path).rooms.yard.size() == count - 1)
	DirAccess.remove_absolute(path)

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	root.add_child(world)
	await process_frame
	world.go_to("yard")
	await process_frame
	var yard: Furnishings = world.area.furnishings
	var free := Vector2(-4.875, -1.875)  # open lawn
	var edged := func(what: String) -> Array:
		return yard._edging.filter(func(node: Node3D) -> bool: return node.name.begins_with(what))
	var kerbs: Array = edged.call("kerb")
	check("the path has kerb stones down its long sides, none across its end", kerbs.size() == 20
		and kerbs.all(func(node: Node3D) -> bool: return absf(node.position.x) > 0.75))
	check("grass grows round the field of six plots, not between them", edged.call("tuft").size() == 10)
	check("a tile keeps to the grid", Furnishings.snap("plot", Vector2(-5.1, -1.6)) == free
		and Furnishings.snap("oak", Vector2(-5.1, -1.6)) == Vector2(-5.1, -1.6))
	check("and there is lawn to lay one on", yard.fits("plot", free, 0))
	check("not on another tile", not yard.fits("cobbles", Vector2(0.375, 3.375), 0))
	check("nor inside the house", not yard.fits("plot", Vector2(0.375, -2.625), 0))
	check("a tree may stand on paving", yard.fits("bush", Vector2(1.125, 1.125), 0) or yard.fits("bush", Vector2(0.375, 4.875), 0))

	world.inventory.add("plot", 3)
	var press := func(key: Key) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = true
		root.push_input(event)
		await process_frame
	await press.call(KEY_F)
	world.pick_stored("plot")
	world.move_held(free + Vector2(0.2, -0.2))
	check("the held plot sits in its square", world.held_at == free)
	await press.call(KEY_R)
	check("and turns a quarter", world.holding.turn == 90)
	check("it goes down", world.put_down())
	check("with the next one already in hand", not world.holding.is_empty() and world.holding.id == "plot"
		and world.inventory.how_many("plot") == 2)
	world.move_held(free + Vector2(0.75, 0))
	check("which goes beside it", world.put_down())
	world.drop_held()
	check("and nothing stands on a plot", not yard.fits("bush", free, 0) and not yard.fits("rock", free, 0))

	var spot := yard.spot_for("plot", "next to", "plot", Vector2.RIGHT)
	check("by voice a plot goes on the grid too", spot.has("x")
		and Furnishings.snap("plot", Vector2(spot.x, spot.z)).is_equal_approx(Vector2(spot.x, spot.z)))

	# A tree between the camera and the player is cut from the picture, but not while arranging.
	var tree: Dictionary = world.area.buildings.filter(func(b: Dictionary) -> bool: return b.has("piece"))[0]
	var inside: Vector3 = tree.frame * (tree.boxes[0] as AABB).get_center()
	world.area.clear_view(inside + Vector3(0, -2, 0), inside)
	check("all is shown while arranging", tree.meshes.all(func(m: MeshInstance3D) -> bool: return m.visible))
	await press.call(KEY_F)
	tree = world.area.buildings.filter(func(b: Dictionary) -> bool: return b.has("piece"))[0]
	world.area.clear_view(inside + Vector3(0, -2, 0), inside)
	check("and out of the way otherwise", tree.meshes.size() > 0
		and tree.meshes.all(func(m: MeshInstance3D) -> bool: return not m.visible))

	var book := FurnitureBook.new(world.inventory, func(_id: String) -> bool: return false)
	root.add_child(book)
	book.show_tab("ground")
	check("the catalogue has a tab for paving and plots", book.find_child("choice_plot", true, false) != null
		and book.find_child("choice_chair", true, false) == null)
	book.pick("oak")
	check("and turns to a piece's own tab", book.tab == "plants" and book.find_child("choice_oak", true, false) != null)
	book.queue_free()
	world.queue_free()
	await process_frame


## The lesson rules answer as Engclaw's do: the cases are what its own code said.
func _sound_lessons() -> void:
	var cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/sound_cases.json"))
	var sounds: Array = SoundRun.data().sounds
	check("39 sounds", sounds.size() == 39)
	check("five families", ["pop", "hum", "hiss", "vowel", "glide"].all(func(f: String) -> bool:
		return sounds.any(func(s: Dictionary) -> bool: return s.family == f)))
	check("lines are judged as in Engclaw", cases.verdicts.all(func(c: Array) -> bool:
		return SoundRun.judge(c[0], c[1], {"total": c[2], "hits": c[3]}) == c[4]))
	check("stars are given as in Engclaw", cases.stars.all(func(c: Array) -> bool:
		return SoundRun.stars_for(int(c[0]), int(c[1]), int(c[2])) == int(c[3])))

	var run := SoundRun.new(cases.lesson.sound)
	var wrong := []
	for i in cases.lesson.script.size():
		var step: Dictionary = cases.lesson.script[i]
		match step.event.type:
			"start": run.start()
			"answer": run.answer(int(run.rounds[run.answers.size()].answer))
			"to-say": run.to_say()
			"attempt": run.attempt(step.event.verdict, step.event.score)
			"advance": run.advance()
			"later": run.later()
		var want: Dictionary = step.state
		if not (run.stage == want.stage and run.queue == want.queue and run.misses == int(want.misses)
				and run.attempts == int(want.attempts) and run.scores.size() == int(want.passed)
				and run.can_skip() == want.can_skip):
			wrong.append(i)
	check("a lesson runs step by step as in Engclaw: %s" % str(wrong), wrong.is_empty())
	var result := run.result()
	check("and ends the same", result.stars == int(cases.lesson.result.stars)
		and is_equal_approx(result.avg_score, cases.lesson.result.avg_score))

	for sound: Dictionary in sounds:
		var one := SoundRun.new(sound.id)
		if one.rounds.size() != 5 or not one.rounds.all(func(r: Dictionary) -> bool:
				return sound.pairs.any(func(p: Array) -> bool: return p[0] in r.words and p[1] in r.words)):
			check("listening rounds of " + sound.id, false)


## The mouth and tongue move as in Engclaw.
func _mouths() -> void:
	var cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/sound_cases.json"))
	var wrong := []
	for i in cases.movements.size():
		var case: Dictionary = cases.movements[i]
		var o: Dictionary = case.options
		var frames := Articulation.movement(case.phones, o.get("delayMs", -1.0), o.get("durationMs", -1.0),
			o.get("holdPhones", []), o.get("playId", 0) > 0)
		var same: bool = frames.size() == case.frames.size()
		for n in mini(frames.size(), case.frames.size()):
			var f: Dictionary = frames[n]
			var want: Array = case.frames[n]
			same = same and f.phone == want[0] and f.viseme == want[1] and is_equal_approx(f.ms, want[2]) \
				and is_equal_approx(f.pose.ty, want[3]) and is_equal_approx(f.pose.jaw, want[4])
		if not same:
			wrong.append(i)
	check("the mouth moves as in Engclaw: %s" % str(wrong), wrong.is_empty())
	var span := Articulation.voiced_span(PackedFloat32Array(cases.span.samples), cases.span.rate)
	check("silence round a voice is left out", is_equal_approx(span.delay_ms, cases.span.delay_ms)
		and is_equal_approx(span.duration_ms, cases.span.duration_ms))
	check("transcriptions are read as in Engclaw", cases.spelled.all(func(c: Array) -> bool:
		return Articulation.ipa_phones(c[0]) == c[1]))
	var data: Dictionary = SoundRun.data()
	check("every line of every lesson has its sounds", data.sounds.all(func(s: Dictionary) -> bool:
		return (s.words + [s.sentence]).all(func(line: String) -> bool:
			return data.lines.has(line) and data.lines[line].all(func(w: Dictionary) -> bool: return not w.sounds.is_empty()))))
	check("and each lesson's own sound can be drawn", data.sounds.all(func(s: Dictionary) -> bool:
		return not Articulation.ipa_phones(s.phone).is_empty()))


## Seeds, plots, the harvest and what survives a restart.
func _farm_visit() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	var names := func() -> Array: return world.area.people.map(func(p: Dictionary) -> String: return p.name)
	check("Moss has left the square", not names.call().has("Grandpa Moss"))
	var square := _walkable(world.area, world.area.spawn, 0.4)
	check("the arch to the farm can be walked to", _within(square, TownArea.TO_FARM, world.DOOR_REACH))
	world.player.position = Vector3(TownArea.TO_FARM.x, 0, TownArea.TO_FARM.y)
	world.use()
	check("it leads to Sproutsong Farm", world.area_name == "farm")
	var farm: Area = world.area
	check("Grandpa Moss is on his farm", names.call() == ["Grandpa Moss"])
	check("it is as big as the square", farm.room[1] - farm.room[0] >= 56 and farm.room[3] - farm.room[2] >= 46)
	var spots := _walkable(farm, farm.spawn, 0.5)
	check("and can be walked up to", _within(spots, farm.people[0].at, world.TALK_REACH))
	check("so can the way back", _within(spots, farm.doors[0].at, world.DOOR_REACH))
	check("and the barn yard, the orchard and the far side of the stream",
		[Vector2(17, 8), Vector2(-18, -10), Vector2(10, 14), Vector2(-8, 13)].all(
			func(p: Vector2) -> bool: return _within(spots, p, 1.0)))
	check("the fence holds the player in", spots.values().all(func(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, farm.rim) or p.distance_to(Walking._on_line(p, farm.rim)) < 0.01))
	check("the stream is not walked into", [Vector2(3.8, 13), Vector2(-1.5, 2.6), Vector2(8.1, -10.8)].all(
		func(p: Vector2) -> bool: return farm.pushed_out(p).distance_to(p) > 0.3))
	var decks := [Vector2(2.9, 7.9), Vector2(5.2, -7.77), Vector2(-6.57, -0.95), Vector2(3.39, -0.52)]
	check("but its four bridges are crossed", decks.all(func(p: Vector2) -> bool:
		return farm.pushed_out(p).distance_to(p) < 0.01 and farm.floor_height(p) > 0.05))
	check("the windmill's hill is not climbed by its sides", [Vector2(16.0, -10.1), Vector2(13.0, -10.45), Vector2(15.0, -19.3)].all(
		func(p: Vector2) -> bool: return farm.pushed_out(p).distance_to(p) > 0.2))
	check("but its path leads up to the windmill", _within(spots, Vector2(17.6, -14.9), 0.6)
		and farm.floor_height(Vector2(17.6, -14.9)) > 2.4 and farm.floor_height(Vector2(18.1, -9.4)) > 0.4
		and farm.floor_height(Vector2(18.1, -9.4)) < 1.0)
	var path: Array = farm._hill.path
	world.player.position = Vector3(path[0][0], 0, path[0][1])
	var steepest := 0.0
	for at: Array in path:  # walking along it, up the hill
		for i in 60:
			var here := Vector2(world.player.position.x, world.player.position.z)
			if here.distance_to(Vector2(at[0], at[1])) < 0.2:
				break
			var height := farm.floor_height(here)
			world.walk(Vector2(at[0], at[1]) - here, false, 1.0 / 60.0)
			steepest = maxf(steepest, absf(farm.floor_height(Vector2(world.player.position.x, world.player.position.z)) - height))
	check("and the player walks up it, with no jumps", world.player.position.y > 2.2 and steepest < 0.25
		and Vector2(world.player.position.x, world.player.position.z).distance_to(Vector2(path[-1][0], path[-1][1])) < 0.5)
	check("there are no plots to plant in there", farm.furnishings == null)
	var sails: float = farm._sails.rotation.z
	var paddles: float = farm._wheel.rotation.x
	farm._process(1.0)
	check("the windmill and the water wheel turn", farm._sails.rotation.z > sails and farm._sails.get_child_count() > 0
		and farm._wheel.rotation.x < paddles and farm._wheel.get_child_count() > 0)
	var tree: Dictionary = farm.buildings[FarmArea.TREE]
	farm.clear_view(Vector3(-1.5, 1.8, -9), Vector3(-1.5, 6, 8))
	check("the great tree is cut away when it is in the way", tree.cut)
	farm.clear_view(Vector3(-1.5, 1.8, 6), Vector3(-1.5, 8, 20))
	check("and whole again when it is not", not tree.cut)
	world.player.position = Vector3(farm.doors[0].at.x, 0, farm.doors[0].at.y)
	world.use()
	check("the gate leads back to the square", world.area_name == "town"
		and Vector2(world.player.position.x, world.player.position.z).distance_to(TownArea.FROM_FARM) < 0.5)
	world.toggle_map()
	world.map.pick("farm")
	world.map.go()
	check("the map goes to the farm", world.area_name == "farm" and world.map == null)
	world.toggle_map()
	check("and knows the player is there", world.map.here == "farm" and world.map.picked == "square")
	world.queue_free()
	await process_frame


## The square's other three arches, each walked through and back again, and the barracks' way on to Hushwood.
func _gates() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	var square := _walkable(world.area, world.area.spawn, 0.4)
	for way: Array in [[TownArea.TO_ACADEMY, "academy", TownArea.FROM_ACADEMY], [TownArea.TO_WATERFALL, "waterfall", TownArea.FROM_WATERFALL],
			[TownArea.TO_BARRACKS, "barracks", TownArea.FROM_BARRACKS]]:
		check("the arch to the %s can be walked to" % way[1], _within(square, way[0], world.DOOR_REACH))
		world.player.position = Vector3(way[0].x, 0, way[0].y)
		world.use()
		check("it leads to the %s" % way[1], world.area_name == way[1])
		world.player.position = Vector3(world.area.doors[0].at.x, 0, world.area.doors[0].at.y)
		world.use()
		check("and the way back from the %s comes out under it" % way[1], world.area_name == "town"
			and Vector2(world.player.position.x, world.player.position.z).distance_to(way[2]) < 0.5)
	check("no arch of the square leads to the forest", world.area.doors.all(func(d: Dictionary) -> bool: return d.to != "forest"))
	world.go_to("barracks")
	var yard := _walkable(world.area, world.area.spawn, 0.25)
	check("the barracks' west gate can be walked to", _within(yard, BarracksArea.FOREST_GATE, world.DOOR_REACH))
	world.player.position = Vector3(BarracksArea.FOREST_GATE.x, 0, BarracksArea.FOREST_GATE.y)
	world.use()
	check("it leads to Hushwood", world.area_name == "forest")
	world.player.position = Vector3(world.area.doors[0].at.x, 0, world.area.doors[0].at.y)
	world.use()
	check("and Hushwood's way out comes back to the barracks' gate", world.area_name == "barracks"
		and Vector2(world.player.position.x, world.player.position.z).distance_to(BarracksArea.FROM_FOREST) < 0.5)
	world.queue_free()
	await process_frame


## The knights' barracks: there by the map, round the yard and up to the keep, and home by the gate.
func _barracks_visit() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	world.toggle_map()
	world.map.pick("barracks")
	world.map.go()
	check("the map goes to the knights' barracks", world.area_name == "barracks" and world.map == null)
	world.toggle_map()
	check("and knows the player is there", world.map.here == "barracks" and world.map.picked == "square")
	world.close_map()
	var barracks: Area = world.area
	check("the barracks is as big as the square", barracks.room[1] - barracks.room[0] >= 40 and barracks.room[3] - barracks.room[2] >= 32)
	var knights: Array = barracks.people.map(func(p: Dictionary) -> String: return p.name)
	knights.sort()
	check("Rowan, Bram and Ivy are at the barracks", knights == ["Bram", "Ivy", "Rowan"])
	check("and can be walked up to", barracks.people.all(func(p: Dictionary) -> bool:
		return _within(_walkable(barracks, barracks.spawn, 0.25), p.at, 1.0)))
	var yard := _walkable(barracks, barracks.spawn, 0.25)
	for place: Array in [["gate", barracks.doors[0].at], ["keep door", Vector2(0, -10.6)], ["spell circle", Vector2(-13, -7)],
			["forge", Vector2(11.1, 10.7)], ["campfire", Vector2(11.2, -3.4)], ["archery range", Vector2(-10.6, 9.4)]]:
		check("the barracks' %s can be walked to" % place[0], _within(yard, place[1], 0.5))
	check("the player cannot walk off the island", not _within(yard, Vector2(-23, 0), 1.0))
	check("the keep stands on a terrace", barracks.floor_height(Vector2(0, -10)) > 1.4 and barracks.floor_height(Vector2(0, 0)) == 0.0)
	var step: float = barracks.floor_height(Vector2(0, -7.6))
	check("with a stair up to it", step > 0.3 and step < 1.2)
	check("the spell circle steps up to its pedestal", barracks.floor_height(Vector2(-13, -6.5)) > 0.4)
	for person: Dictionary in barracks.people:
		if person.name == "Ivy":
			world.talk_to(person)
	var ivy: Npc = world.dialog.conversation.npc
	var checked: Dictionary = await ivy.run_tool("check_idiom", {"idiom": "break the ice", "type": "support"})
	check("talking with Ivy, the game answers her spell tools", checked.get("ok") == true
		and not (await ivy.run_tool("register_spell", {"idiom": "break the ice", "type": "support"})).registered)
	world._end_talk()
	await _forge_visit(world)
	barracks = world.area
	world.player.position = Vector3(barracks.doors[0].at.x, 0, barracks.doors[0].at.y)
	world.use()
	check("the gate leads back to the square", world.area_name == "town")
	world.queue_free()
	await process_frame


## Brokk's forge: in by its door at the barracks, up to his counter, round the room and out again.
func _forge_visit(world: Node3D) -> void:
	var door: Dictionary = world.area.doors[1]
	check("the forge door can be walked to",
		_within(_walkable(world.area, world.area.spawn, 0.25), door.at, world.DOOR_REACH))
	world.player.position = Vector3(door.at.x, 0, door.at.y)
	world.use()
	await process_frame
	check("the door leads into the forge", world.area_name == "forge")
	var forge: Area = world.area
	var at := Vector2(world.player.position.x, world.player.position.z)
	check("arrives on free ground in the forge", forge.pushed_out(at).distance_to(at) < 0.01 and world.nearby_door().is_empty())
	var floor_of := _walkable(forge, at, 0.15)
	check("Brokk is in his forge", forge.people.size() == 1 and forge.people[0].name == "Brokk")
	check("and can be talked to over the counter", _within(floor_of, forge.people[0].at, world.TALK_REACH))
	for place: Array in [["anvil", Vector2(-3.35, -0.8)], ["weapon wall", Vector2(0.6, -3.4)], ["trying spot", Vector2(3.85, 1.85)],
			["work bench", Vector2(-4.1, 0.35)]]:
		check("the forge's %s can be walked up to" % place[0], _within(floor_of, place[1], 0.4))
	check("its bench seats can be reached", range(forge.seats.size()).all(func(i: int) -> bool:
		return _within(floor_of, Vector2(forge.seats[i][0], forge.seats[i][1]), world.SEAT_REACH)))
	world.toggle_map()
	check("the map knows the forge is at the barracks", world.map.here == "barracks")
	world.close_map()
	world.player.position = Vector3(forge.doors[0].at.x, 0, forge.doors[0].at.y)
	world.use()
	await process_frame
	at = Vector2(world.player.position.x, world.player.position.z)
	check("and its door leads back out to the barracks", world.area_name == "barracks"
		and at.distance_to(door.at) < 2.0 and world.nearby_door().is_empty())


## The Coven Academia: there by the map, up the stairs and over the rope bridges, and home again.
func _academy_visit() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	world.toggle_map()
	world.map.pick("academy")
	world.map.go()
	check("the map goes to the Coven Academia", world.area_name == "academy" and world.map == null)
	world.toggle_map()
	check("and knows the player is there", world.map.here == "academy" and world.map.picked == "square")
	world.close_map()
	world.set_process(false)
	var school: Area = world.area
	var arrived: Vector3 = world.player.position
	check("the Coven Academia's three benches seat two each", school.seats.size() == 6)
	for i in school.seats.size():
		# walks up to the seat from in front of the bench, as a player would
		var seat: Array = school.seats[i]
		var middle := Vector2(seat[0], seat[1])
		var front := Vector2.from_angle(PI / 2.0 - seat[2])
		world.player.position = world._on_floor(school.pushed_out(middle + front * 1.5))
		for step in 90:
			world.walk(-front, false, 1.0 / 60.0)
		world.use()
		check("seat %d of the Academia's benches can be sat on from the front" % i,
			world.seat == i and world.player.animation() == "Sit")
		world.walk(front, false, 1.0 / 60.0)
	world.player.position = arrived
	var seen := {"jump": 0.0}
	# walks straight at each place in turn, as a player holding the keys would
	var walk := func(places: Array) -> Vector3:
		for to: Vector2 in places:
			for i in 600:
				var here := Vector2(world.player.position.x, world.player.position.z)
				if here.distance_to(to) < 0.3:
					break
				var before: float = world.player.position.y
				world.walk(to - here, false, 1.0 / 60.0)
				seen.jump = maxf(seen.jump, absf(world.player.position.y - before))
		return world.player.position
	var at := func(p: Vector3, x: float, z: float, height: float) -> bool:
		return Vector2(p.x, p.z).distance_to(Vector2(x, z)) < 0.4 and absf(p.y - height) < 0.15
	var lower: Array = [Vector2(16, 4.6), Vector2(11, 5.6), Vector2(6, 5.2), Vector2(0, 5.4), Vector2(-0.6, 4.2), Vector2(-0.2, 3.3)]
	for turn in [0, 30, 60, 90, 120, 150, 170]:
		lower.append(Vector2(1.2 + 2.5 * sin(deg_to_rad(turn)), 0.8 + 2.5 * cos(deg_to_rad(turn))))
	check("the curved stair leads up to the first floor", at.call(walk.call(lower + [Vector2(0.9, -1.65)]), 0.9, -1.65, 6.0))
	var rails := true
	var start: Vector3 = walk.call([Vector2(-1.0, 0.2)])  # the middle of the floor
	for turn in 8:
		world.player.position = start
		for i in 60:
			world.walk(Vector2.from_angle(TAU * turn / 8.0), true, 1.0 / 60.0)
			rails = rails and world.player.position.y > 5.5
	check("and its rails keep the player from falling", rails)
	world.player.position = start
	var upper := [Vector2(0.8, 0.2), Vector2(1.8, 0.2), Vector2(3.2, 0.2), Vector2(4.5, -0.55), Vector2(5.1, -2.0),
		Vector2(4.9, -3.3), Vector2(3.8, -3.9), Vector2(2.8, -3.5), Vector2(2.0, -2.8)]
	check("the next stair goes on to the top", at.call(walk.call(upper), 2.0, -2.8, 10.6))
	check("a rope bridge crosses to the east tower",
		at.call(walk.call([Vector2(2.6, -1.4), Vector2(5.8, -2.1), Vector2(9.0, -2.9), Vector2(10.2, -2.4)]), 10.2, -2.4, 10.6))
	var back := upper.duplicate()
	back.reverse()
	walk.call([Vector2(9.0, -2.9), Vector2(2.7, -1.35)] + back)
	check("and another to the west tower",
		at.call(walk.call([Vector2(-4.2, 0.5), Vector2(-6.8, -1.1), Vector2(-9.0, -2.55), Vector2(-10.2, -2.3)]), -10.2, -2.3, 9.0))
	walk.call([Vector2(-8.9, -2.5), Vector2(-4.4, 0.45), Vector2(0.9, -1.65)])
	lower.reverse()
	check("the way down ends on the grass", at.call(walk.call(lower), 16.0, 4.6, 0.0))
	check("no step of it is a jump", seen.jump < 0.3)
	school.walker = Vector3.ZERO
	check("there is no climbing on to the first floor from the ground", school.floor_height(Vector2(-3, 0)) == 0.0)
	world.player.position = Vector3(school.doors[0].at.x, 0, school.doors[0].at.y)
	world.use()
	check("the bridge leads back to the square", world.area_name == "town")
	world.queue_free()
	await process_frame


## The Transform spell, short of the key and its screen.
func _transforming() -> void:
	check("a name is found in what was heard", Shapeshift.find("A chair!").id == "chair"
		and Shapeshift.find("um, couch").id == "sofa")
	check("the longest name wins", Shapeshift.find("an apple tree").id == "apple_tree")
	check("part of a word is not a name", Shapeshift.find("chairman").is_empty())
	check("me changes back", Shapeshift.find("Me.").id == Shapeshift.BACK)
	check("the score sets how long it lasts", [80, 79, 65, 50, 49].map(func(n: int) -> float:
		return snappedf(Shapeshift.seconds(n, false), 0.1)) == [300.0, 210.0, 210.0, 120.0, 30.0])
	check("another is changed for seconds", [90, 70, 55, 10].map(func(n: int) -> float:
		return snappedf(Shapeshift.seconds(n, true), 0.1)) == [5.0, 3.5, 2.0, 0.5])

	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	world.set_process(false)
	var me: Character = world.player
	check("it has to be learned first", world.cast_transform(me, "chair", 90).reason == "not learned")
	world.inventory.knows_transform = true
	for one: Dictionary in Shapeshift.data().things:
		var cast: Dictionary = world.cast_transform(me, one.names[0], 90)
		check("can turn into " + one.id, cast.done and cast.id == one.id and me.form != null
			and me.form.get_child(0) != null)
	world.cast_transform(me, "chair", 90)
	check("an unknown word changes nothing", world.cast_transform(me, "spaceship", 90).reason == "unknown"
		and me.form.get_meta("thing").id == "chair")
	var from := me.position
	world.walk(Vector2.RIGHT, false, 0.5)
	check("a changed player walks", me.position.x > from.x and me.form != null)
	world._wear_off(299.0)
	check("it lasts its time", me.form != null)
	world._wear_off(2.0)
	check("and then wears off", me.form == null and world.changed.is_empty())
	world.cast_transform(me, "chair", 30)
	check("a weak word still works, briefly", world.changed[me] == 30.0)
	world.cast_transform(me, "me", 20)
	check("saying me changes back", me.form == null)
	world.cast_transform(me, "theo", 90)
	world.walk(Vector2.RIGHT, false, 0.1)
	check("a townsperson's shape walks too", me.form.get_child(0).animation() == "Walk")
	world.cast_transform(me, "oak", 90)
	var tall: float = me.form.get_child(0).scale.y
	world.go_to("cafe")
	await process_frame
	check("big things are shrunk indoors, and stay through doors", me.form != null and me.form.get_child(0).scale.y < tall)

	world.go_to("town")
	await process_frame
	var person: Dictionary = world.area.people[0]
	var other: Character = person.character
	me.position = Vector3(person.at.x, 0, person.at.y + 1.0)
	world._process(1.0)
	var camera: Camera3D = world._camera
	check("the pointer picks a character", world.character_at(camera.unproject_position(
		other.global_position + Vector3(0, 0.6, 0))) == other)
	check("and the player when on nobody", world.character_at(Vector2(2, 2)) == me)
	var place := other.position
	var animation := other.animation()
	var cast: Dictionary = world.cast_transform(other, "teapot", 90)
	check("another is changed", cast.seconds == 5.0 and other.form != null)
	check("and cannot be talked to", world.nearby_npc().get("character") != other)
	world.talk_to(person)
	check("not even by name", world.dialog == null)
	world._wear_off(5.1)
	check("then they are as before", other.form == null and other.position == place
		and other.animation() == animation and world.nearby_npc().get("character") == other)
	world.cast_transform(me, "chair", 90)
	world.talk_to(person)
	check("talking changes the player back", me.form == null)
	check("it is not cast while talking", world.cast_transform(me, "chair", 90).reason == "busy")
	world.queue_free()
	await process_frame


func _fishing() -> void:
	var fish: Array = FishRun.data().fish
	var verbs := []
	for one: Dictionary in fish:
		check("%s's verbs are found in their sentences" % one.name,
			one.phrases.all(func(p: Dictionary) -> bool: return FishRun.verb_at(p).size() == FishRun.words(p.verb).size()))
		check("%s has 3 or 4 phrasal verbs with a meaning and a sentence" % one.name, one.phrases.size() in [3, 4]
			and one.price > 0 and one.phrases.all(func(p: Dictionary) -> bool:
				return p.meaning != "" and FishRun.words(p.sentence).has(p.verb.get_slice(" ", p.verb.get_slice_count(" ") - 1))))
		verbs.append_array(one.phrases.map(func(p: Dictionary) -> String: return p.verb))
	check("no phrasal verb is on two fish", verbs.all(func(v: String) -> bool: return verbs.count(v) == 1))
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/waterfall/layout.json"))
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var bites := {}
	for spot: Dictionary in places.spots:
		for i in 200:
			var id := FishRun.bite(spot.fish, random)
			bites[id] = bites.get(id, 0) + 1
	check("every place has its fish, and the rare one bites now and then",
		bites.size() == 8 and not bites.has("") and bites.koi > 20 and bites.koi < 140)

	var run := FishRun.new("minnow")
	check("a weak try keeps the fish on the line", not run.attempt(40, "I wake up at seven.")
		and run.step == 0 and run.misses == 1 and not run.landed())
	check("so does a wrong particle, however high it scores", not run.attempt(95, "I wake at seven.")
		and not run.attempt(95, "I wake on at seven.") and run.step == 0)
	check("digits and punctuation do not matter", run.attempt(90, "i wake up at 7") and run.step == 1 and run.misses == 0)
	check("a fish on the line has no stars", run.stars() == 0)
	for line: String in ["I get up right away.", "Put on your coat.", "Let’s head out now."]:
		run.attempt(80, line)
	check("saying all of its sentences lands it", run.landed() and run.phrase().is_empty() and run.stars() == 2)

	var path := "user://test_fish.json"
	DirAccess.remove_absolute(path)
	var inventory := Inventory.open(path)
	check("a fish on the line is not caught", inventory.catch_fish(FishRun.new("koi")).is_empty())
	var got := inventory.catch_fish(run)
	var again := Inventory.open(path)
	check("a catch is in the bag and the fish book after a restart", got.first and got.stars == 2
		and again.how_many("minnow") == 1 and again.ids("fish") == ["minnow"]
		and again.fish_book.minnow == {"count": 1, "stars": 2})
	check("and is not new the next time", not again.catch_fish(run).first and again.fish_book.minnow.count == 2)
	DirAccess.remove_absolute(path)


## Fishing and the spell book, played against the fake Engclaw.
func _casting_screen() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	world.api.open(fake.start(), fake.token)
	await process_frame
	var casting: CastingScreen = world.casting
	var me: Character = world.player
	var frames := func() -> void:
		for i in 3:
			await process_frame
	var settled := func() -> void:
		var until := Time.get_ticks_msec() + 5000
		while casting.casting() and Time.get_ticks_msec() < until:
			await process_frame
	var key := func(pressed: bool) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_Q
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames.call()
	var say := func(heard: String, score: int) -> void:
		fake.heard = heard
		fake.score = score
		await key.call(true)
		await key.call(false)
		await settled.call()
		await frames.call()
	var text := func() -> String:
		return " ".join(casting.find_child("card", true, false).find_children("*", "Label", true, false)
			.filter(func(l: Label) -> bool: return not l.is_queued_for_deletion())
			.map(func(l: Label) -> String: return l.text))
	await say.call("a chair", 90)
	check("Q does nothing before the spell is learned", me.form == null and not casting.showing())
	world.inventory.knows_transform = true
	await key.call(true)
	check("holding Q listens, on yourself", casting.state == "listening" and "on yourself" in text.call()
		and not world._hint.visible)
	fake.heard = "a chair"
	fake.score = 86
	await key.call(false)
	await settled.call()
	await frames.call()
	check("letting go casts what was said", me.form != null and me.form.get_meta("thing").id == "chair")
	check("and shows the score and how long", "86" in text.call() and "chair" in text.call()
		and "5 minutes · say “me”" in text.call())
	var timer: Control = casting.find_child("timer", true, false)
	check("the time left is shown", timer.visible)
	await say.call("share", 90)
	check("an unknown word says what was heard", me.form.get_meta("thing").id == "chair"
		and "I heard: “share”" in text.call())
	await say.call("", 90)
	check("silence says so", me.form.get_meta("thing").id == "chair" and casting.state == "message")
	fake.mistakes = [{"position": 0, "word": "teapot", "expected": "t", "heard": "d"}]
	await say.call("teapot", 30)
	check("a weak score works briefly, with a hint", me.form.get_meta("thing").id == "teapot"
		and world.changed[me] < 31.0 and "/t/ came out as /d/" in text.call())
	fake.mistakes = []
	await say.call("me", 90)
	check("me changes back, and the timer goes", me.form == null and not timer.visible)
	var other: Dictionary = world.area.people[0]
	world.player.position = world._on_floor(other.at + Vector2(0, 1.0))
	fake.heard = "a pumpkin"
	fake.score = 90
	world.start_casting(other.character)
	await frames.call()
	check("another is named while listening", "on " + other.name in text.call())
	await casting.release()
	var until := Time.get_ticks_msec() + 3000
	while get_nodes_in_group(SpellFx.GROUP).filter(func(fx: Node) -> bool: return fx.has_node("light")).is_empty() \
			and Time.get_ticks_msec() < until:
		await process_frame
	check("the spell flies to them before they change", casting.casting() and other.character.form == null)
	await settled.call()
	await frames.call()
	check("and is changed", other.character.form != null and me.form == null and other.name in text.call()
		and "5 seconds" in text.call())
	await key.call(true)
	world.toggle_bag()
	await frames.call()
	check("opening a screen drops the cast", not casting.casting() and not casting.showing())
	await key.call(false)
	world.queue_free()
	fake.queue_free()
	await process_frame


func _fishing_screens() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "waterfall"
	root.add_child(world)
	world.api.open(fake.start(), fake.token)
	var inv: Inventory = world.inventory
	var settle := func(done: Callable) -> void:
		for i in 600:
			if done.call():
				return
			await process_frame
	var key := func(code: Key, pressed := true) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	await process_frame
	var spot: Dictionary = world.area.spots[0]
	world.player.position = world._on_floor(Vector2(spot.at[0], spot.at[1]))
	await process_frame
	await process_frame
	check("a step by the water offers to fish", world.nearby_spot() == 0
		and world._hint.text == "E: fish here — Sunny Shallows")
	var view: float = world._yaw
	await key.call(KEY_E)
	var screen: FishingScreen = world.fishing
	check("E casts the line", screen != null and world._yaw != view and not world._taskbar.visible)
	screen.cast("minnow")  # the rare one may have bitten
	var title := func() -> String: return screen.find_child("title", true, false).text
	check("an unknown fish is only a shadow", title.call() == "Something’s biting…" and not screen.known
		and screen.find_child("gap0", true, false) == null)
	var at: Vector3 = world.player.position
	await key.call(KEY_W)
	check("the player stands still while fishing", world.player.position == at)
	await key.call(KEY_W, false)

	var say := func() -> void:
		await key.call(KEY_V)
		await key.call(KEY_V, false)
		await settle.call(func() -> bool: return world.fishing.recorder.busy == "")
		await process_frame
	fake.score = 90
	fake.heard = "I wake at seven."
	await say.call()
	check("a missing particle keeps the fish, and says which", screen.run.step == 0 and screen.run.misses == 1
		and screen.find_child("heard", true, false).text == "I heard: “I wake at seven.” — say “up” too.")
	fake.heard = ""
	await say.call()
	check("silence is no try at all", screen.run.misses == 1 and screen.find_child("error", true, false) != null)
	var lines := ["I wake up at 7.", "I get up right away.", "Put on your coat.", "Let's head out now."]
	for i in 4:
		fake.heard = lines[i]
		await say.call()
		check("sentence %d passes" % (i + 1), screen.run.step == i + 1 and screen.waiting())
		if i == 0:
			check("and the fish is known by name", title.call() == "Morning Minnow")
		if i < 3:
			await key.call(KEY_ENTER)
	check("the fourth lands it, and it is in the bag at once", inv.how_many("minnow") == 1 and inv.fish_book.minnow.stars == 3)
	await key.call(KEY_ENTER)
	check("then the catch is shown", screen.showing and screen.find_child("name", true, false).text == "Morning Minnow")
	await key.call(KEY_ENTER)
	screen.cast("minnow")
	check("a fish caught before hides its verb", screen.known and screen.find_child("gap0", true, false) != null
		and screen.find_child("gap1", true, false) != null)
	await key.call(KEY_ESCAPE)
	check("Esc lets it go and gives the view back", world.fishing == null and world._taskbar.visible
		and world._yaw == view and inv.how_many("minnow") == 1)

	await key.call(KEY_B)
	var book: SpellBook = world.spells
	check("B opens the spell book at the fish caught", book != null and book.picked == "minnow"
		and book.find_child("count", true, false).text == "1 of 8" and book.find_child("line3", true, false) != null)
	fake.score = 40
	fake.heard = "I get up right away."
	await key.call(KEY_2)
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return world.spells.recorder.busy == "")
	await process_frame
	check("a sentence is practised, and nothing changes", book.tried.line == 1 and not book.tried.passed
		and book.find_child("tried", true, false) != null and inv.fish_book.minnow == {"count": 1, "stars": 3})
	await book.play(1)
	check("and heard", fake.last_spoken.text == "I get up right away.")
	book.pick("koi")
	await process_frame
	check("an uncaught fish keeps its sentences", book.find_child("line0", true, false) == null
		and book.find_child("name", true, false).text == "???" and "any place" in book.find_child("where", true, false).text)
	book.pick("pike")
	check("and says where to try", book.find_child("where", true, false).text == "Try Mill Pool.")
	await key.call(KEY_ESCAPE)
	check("Esc shuts the book", world.spells == null)
	world.queue_free()
	fake.queue_free()
	await process_frame


func _waterfall_visit() -> void:
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "town"
	root.add_child(world)
	await process_frame
	var names := func() -> Array: return world.area.people.map(func(p: Dictionary) -> String: return p.name)
	check("Gus has left the square", not names.call().has("Gus"))
	world.toggle_map()
	world.map.pick("waterfall")
	world.map.go()
	check("the map goes to the waterfall", world.area_name == "waterfall" and world.map == null)
	var falls: Area = world.area
	check("Gus is by his cabin", names.call() == ["Gus"])
	check("the waterfall is as big as the square", falls.room[1] - falls.room[0] >= 56 and falls.room[3] - falls.room[2] >= 46)
	check("it has seven places, each with its own fish", falls.spots.size() == 7
		and falls.spots.map(func(s: Dictionary) -> String: return s.fish).reduce(
			func(seen: Array, fish: String) -> Array: return seen if seen.has(fish) else seen + [fish], []).size() == 7)
	var ground := _walkable(falls, falls.spawn, 0.3)
	check("Gus can be walked up to", _within(ground, falls.people[0].at, world.TALK_REACH - 0.3))
	check("so can the way back", _within(ground, falls.doors[0].at, world.DOOR_REACH))
	for spot: Dictionary in falls.spots:
		var at := Vector2(spot.at[0], spot.at[1])
		check("%s is walked up to, at the water" % spot.name, _within(ground, at, 0.4)
			and falls.floor_height(at) > 0.05 and falls.pushed_out(at).distance_to(at) < 0.01)
	check("the fence holds the player in", ground.values().all(func(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, falls.rim) or p.distance_to(Walking._on_line(p, falls.rim)) < 0.01))
	check("there is a way behind the big fall", _within(ground, Vector2(0, -9.3), 0.4)
		and falls.floor_height(Vector2(0, -9.3)) > 4.0)
	check("the camera turns all the way round", falls.yaw_limits == Vector2(-PI, PI))
	var chest := Vector3(0, falls.floor_height(Vector2(0, -9.3)) + 0.8, -9.3)
	var look := chest + Vector3(0, 2.0, 0)
	check("and tips to see over the cliffs from behind", falls.sight_pitch(look, chest, 0.0, 0.5, 19.0) == 0.5
		and falls.sight_pitch(look, chest, PI, 0.5, 19.0) > 0.8)
	var sunk := []
	for ramp: Dictionary in falls._ramps.filter(func(r: Dictionary) -> bool: return r.has("steps")):
		for i in 200:
			var t := (i + 0.5) / 200.0
			var tread: float = lerpf(ramp.za, ramp.zb, (floorf(t * ramp.steps) + 1.0) / ramp.steps)
			if falls.floor_height(ramp.a.lerp(ramp.b, t)) < tread - 0.001:
				sunk.append(ramp.a.lerp(ramp.b, t))
	check("the stairs are walked on top of their steps %s" % [sunk.slice(0, 3)], sunk.is_empty())
	check("the water is not walked into", [Vector2(0, 3), Vector2(-15.8, -6.2), Vector2(-9.2, 17.8), Vector2(0, -17.6),
		Vector2(-10, 21)].all(func(p: Vector2) -> bool: return falls.pushed_out(p).distance_to(p) > 0.2))
	world.toggle_map()
	check("and the map knows the player is there", world.map.here == "waterfall" and world.map.picked == "square")
	world.toggle_map()
	var wheel: float = falls._wheel.rotation.x
	var fish: Vector3 = falls._fish[0].position
	falls._process(1.0)
	check("the mill wheel turns", falls._wheel.rotation.x < wheel and falls._wheel.get_child_count() > 0)
	check("fish shadows swim at every place", falls._fish.size() == 7 * WaterfallArea.SHADOWS
		and falls._fish[0].position != fish)
	world.player.position = Vector3(falls.doors[0].at.x, 0, falls.doors[0].at.y)
	world.use()
	check("the gate leads back to the square", world.area_name == "town")
	world.queue_free()
	await process_frame


func _farming() -> void:
	var catalogue := Inventory.catalogue()
	var seeds: Array = catalogue.keys().filter(Farm.is_seed)
	check("a seed for every sound", seeds.size() == 39)
	check("every plant is modelled and pictured at each growth", SoundRun.data().sounds.all(func(x: Dictionary) -> bool:
		return ResourceLoader.exists(Inventory.picture(Farm.harvest_of(x.id))) and range(1, 6).all(func(n: int) -> bool:
			var model := Farm.crop_model(x.id, n)
			var made := model != null
			if made:
				model.free()
			return made and ResourceLoader.exists(Farm.crop_picture(x.id, n)))))
	check("every lesson sound has a tip and a material", SoundRun.data().sounds.all(func(x: Dictionary) -> bool:
		return Farm.tip(x.phone) != "" and catalogue.has(Farm.harvest_of(x.id))))
	check("a sound is found however it is asked for", ["th", "θ", "think", "a “th” seed"].all(
		func(said: String) -> bool: return SeedTrade.find_sound(said) == "th")
		and SeedTrade.find_sound("sh") == "sh" and SeedTrade.find_sound("banana") == "comma" and SeedTrade.find_sound("piano") == "")

	var path := "user://test-farm.json"
	DirAccess.remove_absolute(path)
	var inv := Inventory.open(path)
	var yard: Array = inv.rooms.yard
	var plot := -1
	for i in yard.size():
		if Farm.can_hold(yard[i].id):
			plot = i
			break
	check("the yard has a plot", plot >= 0)
	check("nothing is planted without a seed", not inv.plant("yard", plot, "seed_th"))
	inv.add("seed_th", 2)
	check("a seed goes in a plot, and out of the bag", inv.plant("yard", plot, "seed_th")
		and inv.how_many("seed_th") == 1 and yard[plot].crop.sound == "th")
	check("one plant to a plot", not inv.plant("yard", plot, "seed_th"))
	check("a planted plot is not put away", not inv.put_away("yard", plot) and yard[plot].has("crop"))
	inv.move("yard", plot, yard[plot].x + 0.1, yard[plot].z, 90)
	check("but it can be moved", yard[plot].has("crop"))
	check("nothing to harvest at first", inv.harvest("yard", plot).is_empty())

	var run := SoundRun.new("th")
	run.start()
	for i in run.rounds.size():
		run.answer(int(run.rounds[i].answer))
	run.to_say()
	run.attempt("passed", 90)
	inv.tend("yard", plot, run)
	inv.set_show_mouth(false)
	var again := Inventory.open(path)
	var back := SoundRun.from_dict("th", again.rooms.yard[plot].crop.run)
	check("the plant is where it was after a restart", back.stage == "say" and back.said() == 1
		and back.line() == run.line() and back.growth() == run.growth() and not again.show_mouth)
	while run.stage != "done":
		if run.line_done():
			run.advance()
		else:
			run.attempt("passed", 90)
	inv.tend("yard", plot, run)
	var got := inv.harvest("yard", plot)
	check("the sentence brings the harvest", got.stars == 3 and got.count == 4 and got.material == "thistle"
		and inv.how_many("thistle") == 4 and inv.how_many("strawberry") == 4 and not inv.rooms.yard[plot].has("crop"))
	check("and the sound is mastered", Inventory.open(path).mastered == {"th": 3})
	var shorter := SoundRun.new("th", RandomNumberGenerator.new(), true)
	shorter.start()
	check("a mastered seed skips listening, with two words", shorter.stage == "say" and shorter.words == 2)
	var money := inv.acorns
	check("the harvest can be sold", inv.sell("thistle", 3) and inv.acorns == money + 30 and inv.how_many("thistle") == 1)
	check("but not more than there is", not inv.sell("thistle", 10) and not inv.sell("seed_th"))

	# never stuck: a free seed when there is no other way to plant
	var poor := Inventory.open("")
	poor.acorns = 5
	check("a new player with too few acorns gets a free seed", SeedTrade.price(poor) == 0)
	poor.add("seed_p")
	check("not while they hold one", SeedTrade.price(poor) == 30)
	poor.plant("yard", plot, "seed_p")
	check("nor while one is growing", SeedTrade.price(poor) == 30)

	var asked := []
	var yes := func(id: String, price: int) -> bool:
		asked.append([id, price])
		return true
	var buyer := Inventory.open("")
	var sold := await SeedTrade.sell_seed("the think seed", buyer, yes)
	check("Barnaby sells a seed once the player says yes", sold.sold and buyer.acorns == 20
		and buyer.how_many("seed_th") == 1 and asked == [["seed_th", 30]])
	var short := await SeedTrade.sell_seed("sh", buyer, yes)
	check("too few acorns are told, without asking", not short.sold and asked.size() == 1)
	var no := func(_material: String, _count: int, _price: int) -> bool: return false
	var which := await SeedTrade.buy_harvest("vegetables", 2, buyer, no)
	check("when it is not clear which plant, Barnaby asks", not which.bought and which.player_has.size() >= 3
		and "4 pumpkins" in which.player_has)
	var kept := await SeedTrade.buy_harvest("pumpkins", 2, buyer, no)
	check("nothing is sold unless they say so", not kept.bought and kept.reason == "the player decided not to sell"
		and buyer.how_many("pumpkin") == 4)
	var bought := await SeedTrade.buy_harvest("my lilies", 0, buyer,
		func(_material: String, _count: int, _price: int) -> bool: return true)
	check("Barnaby buys all of one plant", bought.bought and bought.count == 2 and buyer.acorns == 40)
	check("a plant is found by its name or its sound", SeedTrade.find_harvest("my th thistles") == "th"
		and SeedTrade.find_harvest("watermelons") == "w" and SeedTrade.find_harvest("a melon") == "m"
		and SeedTrade.find_harvest("the treasure flowers") == "zh" and SeedTrade.find_harvest("sh") == "sh")
	check("one of a thing is said as one", Farm.amount("thistle", 1) == "1 thistle" and Farm.amount("leek", 2) == "2 leeks")
	check("Moss knows what is growing", Lessons.check_crop(poor).crops.size() == 1
		and Lessons.explain_plot(poor).empty_plots == Lessons.check_crop(poor).empty_plots)
	for file: String in ["barnaby", "moss"]:
		var npc := Npc.load_file("res://data/npcs/%s.json" % file)
		for tool: Dictionary in npc.tools:
			check("%s's %s is something the game can do" % [file, tool.name], tool.name in
				["show_book", "list_seeds", "sell_seed", "buy_harvest", "explain_plot", "check_crop"])


## The whole loop in the game: plant, listen, say, harvest, and the seed counter.
## Learning from Ivy, the spell book's Idioms chapter and practice in the barracks yard.
func _spell_screens() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "barracks"
	root.add_child(world)
	world.api.open(fake.start(), fake.token)
	var inv: Inventory = world.inventory
	var settle := func(done: Callable) -> void:
		for i in 600:
			if done.call():
				return
			await process_frame
	var key := func(code: Key, pressed := true) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	await process_frame

	await key.call(KEY_B)
	var book: SpellBook = world.spells
	await _tap(book.find_child("mark_Idioms", true, false))
	check("the Idioms tab opens its chapter, empty at first", book.chapter == "Idioms"
		and book.find_child("none", true, false) != null and book.find_child("talk", true, false) == null)
	await _tap(book.find_child("mark_Fish", true, false))
	check("and Fish goes back", book.chapter == "Fish" and book.find_child("line0", true, false) == null
		and book.find_child("count", true, false).text == "0 of 8")
	await key.call(KEY_ESCAPE)

	world.player.position = world._on_floor(world.YARD + Vector2(0, 1.5))
	await process_frame
	await process_frame
	check("the training yard offers practice", world.in_yard() and world._hint.text == "E: practise spells")
	await key.call(KEY_E)
	check("with no spell yet, it says where to get one", world.practice != null
		and world.practice.find_child("none", true, false) != null)
	await key.call(KEY_ESCAPE)

	# Learning one from Ivy: the tools show the cards.
	for person: Dictionary in world.area.people:
		if person.name == "Ivy":
			world.player.position = world._on_floor(person.at + Vector2(0.8, 0.8))
			world.talk_to(person)
	var ivy: Npc = world.dialog.conversation.npc
	await ivy.run_tool("check_idiom", {"idiom": "break the ice", "type": "support", "meaning": "help people start talking"})
	check("an idiom Ivy takes shows at the side, not yet the player's", world.spell_card != null
		and not world.spell_card.learned and world.spell_card.find_child("idiom", true, false).text == "break the ice")
	check("and the card says what is still to do", "sentence" in world.spell_card.find_child("next", true, false).text)
	world.dialog.conversation.take_id = "own"
	world.dialog.conversation.heard = "I told a joke to break the ice at work."
	await ivy.run_tool("register_spell", {"idiom": "break the ice", "type": "support",
		"meaning": "help people start talking", "animation": "lantern"})
	await process_frame
	var learned: SpellCard = world.spell_card
	check("registering shows the new spell and the strength rolled", inv.spells.size() == 1 and learned != null
		and learned.learned and learned.find_child("stat", true, false).text == str(inv.spells[0].stat))
	await key.call(KEY_B)
	check("B goes from the card to the spell in the book", world.dialog == null and world.spell_card == null
		and world.spells != null and world.spells.chapter == "Idioms"
		and world.spells.find_child("name", true, false).text == "break the ice")
	book = world.spells
	fake.score = 82
	fake.heard = "Break the ice."
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return world.spells.recorder.busy == "")
	await process_frame
	check("it is practised in the book", "Well said!" in book.find_child("tried", true, false).text)
	await key.call(KEY_ESCAPE)

	inv.add_spell({"idiom": "hit the nail on the head", "meaning": "be exactly right", "type": "strike", "stat": 342,
		"animation": "hammer"})
	world.player.position = world._on_floor(world.YARD + Vector2(0, 1.5))
	var view: float = world._yaw
	world.start_practice()
	await process_frame
	var screen: PracticeScreen = world.practice
	check("practice puts the ring under whom the spell is for", screen.spell().idiom == "break the ice"
		and world._target.visible and world._target.position.distance_to(world.player.position) < 0.1
		and not world._taskbar.visible)
	var say := func() -> void:
		await key.call(KEY_V)
		await key.call(KEY_V, false)
		await settle.call(func() -> bool: return world.practice.recorder.busy == "")
		await process_frame
	var numbers := func() -> Array: return world.get_children().filter(
		func(node: Node) -> bool: return node is Label3D and not node.is_queued_for_deletion())
	var effects := func() -> Array: return world.get_children().filter(
		func(node: Node) -> bool: return node is IdiomFx and not node.is_queued_for_deletion())
	fake.score = 91
	fake.heard = "break the ice"
	await say.call()
	var stat: int = inv.spells[0].stat
	check("a Support spell said well heals the player in full", screen.last.power == stat
		and screen.find_child("on", true, false) != null and numbers.call().size() == 1
		and numbers.call()[0].text == "+%d" % stat
		and absf(numbers.call()[0].position.x - world.player.position.x) < 1.0)
	check("and its animation plays on them", effects.call().size() == 1
		and effects.call()[0].position.distance_to(world.player.position) < 0.1
		and effects.call()[0].scale == Vector3.ONE)
	await key.call(KEY_2)
	check("another spell, aimed at a dummy", screen.picked == 1 and screen.last.is_empty()
		and world._target.position.distance_to(world.player.position) > 2.0)
	fake.score = 38
	fake.heard = "hit the neck on the head"
	await say.call()
	check("a weak try fizzles and says what was heard", screen.last.fizzled and screen.last.power == 103
		and "fizzled" in screen.find_child("note", true, false).text
		and "neck" in screen.find_child("heard", true, false).text
		and numbers.call().size() == 1 and numbers.call()[0].text == "103")
	check("with a small animation on the dummy", effects.call().size() == 1
		and effects.call()[0].position.distance_to(world.player.position) > 2.0
		and is_equal_approx(effects.call()[0].scale.x, IdiomFx.FIZZLED))
	fake.score = 88
	fake.heard = "hit the head"
	await say.call()
	check("a word left out is named", screen.last.power == 274 and "nail" in screen.find_child("note", true, false).text)
	await key.call(KEY_P)
	await key.call(KEY_R)
	await settle.call(func() -> bool: return fake.last_spoken.get("text", "") == "hit the nail on the head")
	check("it can be heard", fake.last_spoken.text == "hit the nail on the head")
	var at: Vector3 = world.player.position
	await key.call(KEY_W)
	check("the player stands still while practising", world.player.position == at)
	await key.call(KEY_W, false)
	await key.call(KEY_ESCAPE)
	check("Esc ends practice and gives the view back", world.practice == null and world._taskbar.visible
		and not world._target.visible and world._yaw == view)
	world.queue_free()
	fake.queue_free()
	await process_frame


## Every animation a spell can have draws something, runs from start to end and fades out.
func _spell_effects() -> void:
	var named: Array = []
	for type: String in ["strike", "guard", "support", "tactics"]:
		named.append_array(Idioms.animations(type).map(func(one: Dictionary) -> String: return one.id))
	check("each animation in the data has its effect", named.size() == 20 and named.size() == IdiomFx.ALL.size()
		and named.all(func(id: String) -> bool: return id in IdiomFx.ALL))
	var blank: Array = []
	var left: Array = []
	for id: String in IdiomFx.ALL:
		var fx := IdiomFx.make(root, id, Vector3.ZERO, 1.45, Vector3(0, 0, 3))
		var parts := fx.find_children("*", "GeometryInstance3D", true, false)
		if parts.is_empty():
			blank.append(id)
		for i in 11:
			fx.at_time(i / 10.0)
		for part: GeometryInstance3D in parts:
			var material := part.material_override
			var solid: float = material.albedo_color.a if material is StandardMaterial3D \
				else float((material as ShaderMaterial).get_shader_parameter("fade"))
			if solid > 0.01 and id not in left:
				left.append(id)
		fx.queue_free()
	check("all of them draw something %s" % [blank], blank.is_empty())
	check("and have faded out at the end %s" % [left], left.is_empty())
	var gone := IdiomFx.play(root, "hammer", Vector3.ZERO, 1.45, Vector3(0, 0, 3))
	var ref: WeakRef = weakref(gone)
	await create_timer(IdiomFx.SECONDS + 0.4).timeout
	check("an effect takes itself away", ref.get_ref() == null)
	await process_frame


## Clicks the middle of a control.
func _tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()  # the click may replace the node
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = root.get_final_transform() * at
		Input.parse_input_event(click)
		for i in 3:
			await process_frame


func _growing() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""  # the tests never touch the player's save
	world.first_area = "yard"
	root.add_child(world)
	world.api.open(fake.start(), fake.token)
	var inv: Inventory = world.inventory
	var settle := func(done: Callable) -> void:
		for i in 600:
			if done.call():
				return
			await process_frame
	var key := func(code: Key, pressed := true) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	await process_frame
	var pieces: Array = world.area.furnishings.pieces()
	var plot := -1
	for i in pieces.size():
		if pieces[i].id == "plot":
			plot = i
			break
	var at := Vector2(pieces[plot].x, pieces[plot].z)
	world.player.position = world._on_floor(at + Vector2(0, -0.6))
	await process_frame
	check("E at an empty plot offers to plant", world.nearby_plot() == plot and world._hint.text == "E: plant a seed")
	await key.call(KEY_E)
	check("with no seed, it says where to get one", world.planting != null
		and world.planting.find_child("plant", true, false) == null)
	await key.call(KEY_ESCAPE)
	check("Esc shuts it", world.planting == null)

	inv.add("seed_th", 2)
	await key.call(KEY_E)
	await key.call(KEY_ENTER)
	var lesson: LessonScreen = world.lesson
	check("planting opens the lesson", lesson != null and lesson.run.stage == "meet" and inv.how_many("seed_th") == 1
		and world.area.furnishings._nodes[plot].get_node_or_null("crop") != null)
	check("the sound is met with the mouth shown", lesson.panel.visible)
	await key.call(KEY_ENTER)
	check("then comes listening", lesson.run.stage == "listen")
	# the card's background reaches round everything on it, and it stays in the middle
	var framed := func() -> bool:
		var card: Control = world.lesson._card
		return card.size.is_equal_approx(card.get_combined_minimum_size()) \
			and card.get_global_rect().get_center().distance_to(card.get_viewport_rect().get_center()) < 2.0
	var loose := []
	for i in 5:
		for frame in 3:
			await process_frame
		if not framed.call():
			loose.append(i + 1)
		var want: int = lesson.run.rounds[i].answer
		await key.call(KEY_1 if want == 0 else KEY_2)
		await settle.call(func() -> bool: return world.lesson.picked < 0)
	check("the card holds every listening question: not %s" % str(loose), loose.is_empty())
	check("five words heard, then saying them", lesson.run.stage == "say" and not lesson.run.line_done())

	var say := func() -> void:
		var open: LessonScreen = world.lesson
		await open.press()
		for i in 3:
			await process_frame
		await open.release()
		await settle.call(func() -> bool: return open.busy == "")
	fake.miss_sound = true
	fake.score = 46
	fake.heard = "Sink."
	fake.mistakes = [{"position": 0, "word": "think", "expected": "θ", "heard": "s"}]
	await say.call()
	for frame in 3:
		await process_frame
	check("and the card holds a missed word with its mouth", framed.call())
	var advice: Label = lesson.find_child("advice", true, false)
	check("a missed sound is explained, with the mouth", lesson.last.verdict == "sound" and advice.text == "“th” sounded like “s”."
		and lesson.panel.visible and not lesson.run.line_done())
	var heard: Label = lesson.find_child("heard", true, false)
	check("what was heard is shown", heard != null and heard.text == "I heard: “sink”")
	var sounds: Control = lesson._top.find_child("compared", true, false)
	check("and the sounds it was, beside the sounds to make", sounds.get_meta("say").contains("θ")
		and sounds.get_meta("heard") == sounds.get_meta("say").replace("θ", "s"))
	lesson._player.stream = null
	await key.call(KEY_P)
	await settle.call(func() -> bool: return world.lesson._player.stream != null)
	check("P plays the player's own recording", lesson._player.stream != null and lesson.take != ""
		and lesson.find_child("mine", true, false) != null)
	await key.call(KEY_T)
	check("T puts the mouth away, and that is kept", not lesson.panel.visible and not inv.show_mouth)
	await key.call(KEY_T)
	await say.call()
	var waiting := lesson.run.line()
	check("after two misses the word can wait", lesson.run.can_skip() and lesson.find_child("later", true, false) != null)
	await key.call(KEY_L)
	check("and another comes", lesson.run.line() != waiting)
	await key.call(KEY_ESCAPE)
	check("Esc leaves the lesson", world.lesson == null)
	await key.call(KEY_E)
	lesson = world.lesson
	check("and E takes it up where it was", lesson != null and lesson.run.stage == "say" and lesson.run.line() != waiting)

	fake.miss_sound = false
	fake.score = 90
	fake.mistakes = []
	check("a new line starts with no recording", lesson.take == "" and lesson._top.find_child("mine", true, false) == null)
	await key.call(KEY_V)
	await settle.call(func() -> bool: return world.lesson._recording != "")
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return world.lesson.busy == "")
	check("holding V records and judges", lesson.last.get("verdict") == "passed")
	for i in 20:
		if lesson.run.stage == "done":
			break
		if lesson.run.line_done():
			await key.call(KEY_ENTER)
		else:
			await say.call()
	check("the sentence brings the harvest", lesson.harvested.get("count") == 4 and inv.how_many("thistle") == 4
		and world.area.furnishings._nodes[plot].get_node_or_null("crop") == null)
	for frame in 3:
		await process_frame
	check("and the card fits the harvest", framed.call())
	await key.call(KEY_ENTER)
	lesson = world.lesson
	await key.call(KEY_ENTER)
	check("planting again is shorter: no listening, two words", lesson != null and lesson.run.stage == "say"
		and lesson.run.words == 2 and inv.how_many("seed_th") == 0)
	await key.call(KEY_ESCAPE)

	fake.fail_with = "MODEL_MISSING"
	await key.call(KEY_E)
	lesson = world.lesson
	await say.call()
	check("an Engclaw without its models says so", lesson.error == Conversation.explain("MODEL_MISSING"))
	fake.fail_with = ""
	await key.call(KEY_ESCAPE)

	world.start_arranging()
	await process_frame
	world.holding = {"id": "plot", "index": plot, "turn": 0.0}
	world._ghost = Node3D.new()
	world.add_child(world._ghost)
	world.put_held_away()
	check("arranging says why a planted plot stays", inv.rooms.yard[plot].has("crop")
		and world.arrange.said == "Harvest the plant first.")
	world.stop_arranging()

	world.go_to("seeds")
	await process_frame
	var merchant: Vector2 = world.area.people[0].at
	var spot: Vector2 = world.area.pushed_out(merchant + Vector2(0, 1.2))
	world.player.position = world._on_floor(spot)
	world.use()
	var talk: Conversation = world.dialog.conversation
	await settle.call(func() -> bool: return talk.state == Conversation.State.SPEAKING)
	var tell := func(words: String) -> void:
		talk.messages.append({"role": "user", "content": words})
		talk._answer(talk._turn)  # not awaited: it may wait for the card
	await tell.call("Can you show me the seeds?")
	await settle.call(func() -> bool: return world.book != null)
	check("asking opens the seed counter", world.book is SeedBook)
	world.book.show_family("hiss")
	var button: Node = world.book.find_child("choice_th", true, false)
	check("a seed is shown by its plant and a word with its sound", button != null
		and button.find_child("plant", true, false).texture.resource_path == "res://assets/ui/harvest/thistle.png"
		and button.find_children("*", "Label", true, false)[0].text == "think")
	world.book.pick("s")
	inv.acorns = 100
	world.book.find_child("do", true, false).pressed.emit()
	await settle.call(func() -> bool: return world.card != null)
	world.card.answer(true)
	await settle.call(func() -> bool: return inv.how_many("seed_s") == 1)
	check("a clicked seed is bought after a yes", inv.acorns == 70 and inv.how_many("seed_s") == 1)
	await settle.call(func() -> bool: return talk.state != Conversation.State.THINKING)
	world.book.show_tab(true)
	check("the harvest he buys is listed by plant", world.book.find_child("sell_thistle", true, false) != null
		and world.book.find_child("sell_strawberry", true, false) != null)
	await settle.call(func() -> bool: return talk.state != Conversation.State.THINKING)
	await tell.call("I want to sell my vegetables.")
	var asks := func() -> bool:
		return talk.messages[-1].role == "assistant" and str(talk.messages[-1].content).begins_with("Which one?")
	await settle.call(asks)
	check("asked for something unclear, he asks which", world.card == null and inv.how_many("thistle") == 4)
	await settle.call(func() -> bool: return talk.state != Conversation.State.THINKING)
	await tell.call("I want to sell my thistles.")
	await settle.call(func() -> bool: return world.card != null)
	world.card.answer(true)
	await settle.call(func() -> bool: return inv.how_many("thistle") == 0)
	check("and the harvest sold by saying so", inv.how_many("thistle") == 0 and inv.how_many("strawberry") == 4
		and inv.acorns == 110)
	root.remove_child(world)
	world.queue_free()
	root.remove_child(fake)
	fake.queue_free()
	await process_frame


## The feedback on what was said to a character: the words to fix, how to make them, and both voices.
func _feeding_back() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var api := LocalApi.new()
	root.add_child(api)
	api.open(fake.start(), fake.token)
	fake.heard = "I would like something warm."
	fake.wrong_words = ["something"]
	fake.mistakes = [{"position": 3, "word": "something", "expected": "θ", "heard": "t"}]
	fake.sounds_of = {"something": ["s", "ʌ", "m", "θ", "ɪ", "ŋ"], "warm": ["w", "ɔː", "m"]}
	var dialog := Dialog.new(Conversation.new(api, Npc.load_file("res://data/npcs/mia.json")))
	dialog.inventory = Inventory.open("")
	root.add_child(dialog)
	var talk := dialog.conversation
	var settle := func(done: Callable) -> void:
		for i in 600:
			if done.call():
				return
			await process_frame
	await settle.call(func() -> bool: return talk.state == Conversation.State.SPEAKING)
	await talk.press()
	await talk.release()
	await settle.call(func() -> bool: return talk.state == Conversation.State.SPEAKING)
	dialog.open_feedback()
	await settle.call(func() -> bool: return dialog._panel.visible and not dialog._panel.words.is_empty())
	var tip: Label = dialog._panel.find_child("tip", true, false)
	check("feedback opens the mouth on the word to fix", dialog._panel.words[0].word == "something"
		and tip.text == "“something”: the “th” in the middle sounded like “t”.")
	check("and holds the sound", dialog._panel.shown() == ["θ"] and dialog._panel.missed == "θ")
	var compare := func() -> Control: return dialog._feedback.find_child("compare", true, false).get_node_or_null("compared")
	check("the sounds heard are set beside the sounds of the word", compare.call() != null
		and compare.call().get_meta("heard") == "/sʌmtɪŋ/" and compare.call().get_meta("say") == "/sʌmθɪŋ/")
	dialog.pick_word(4)
	await process_frame
	check("another word can be looked at", dialog._panel.words[0].word == "warm." and dialog._panel.missed == ""
		and dialog._panel.shown().size() == 3)
	var clip := await talk.play_mine()
	check("the player can hear their own recording", clip != null)
	dialog.hear()
	await settle.call(func() -> bool: return dialog._panel.is_moving())
	check("hearing it moves the mouth", dialog._panel.is_moving())
	dialog.toggle_mouth()
	check("hidden is remembered", not dialog._panel.visible and not dialog.inventory.show_mouth
		and dialog._mouth_button.visible)
	dialog.close_feedback()
	dialog.open_feedback()
	await settle.call(func() -> bool: return dialog._mouth_button.visible)
	await settle.call(func() -> bool: return compare.call() != null)
	check("and it stays away until asked for, but what was heard is still shown", not dialog._panel.visible
		and compare.call() != null)
	dialog.toggle_mouth()
	await settle.call(func() -> bool: return not dialog._panel.words.is_empty())
	check("then it comes back", dialog._panel.visible and dialog._panel.words[0].word == "something")
	dialog.close_feedback()
	talk.heard = "I would like something warm, and then something cold. ".repeat(12).strip_edges()
	dialog.open_feedback()
	await settle.call(func() -> bool: return dialog._panel.visible and not dialog._panel.words.is_empty())
	for frame in 4:
		await process_frame
	var tall: float = dialog._feedback.get_child(0).size.y
	check("a long sentence keeps the card on the screen: %d" % tall, tall + 24 <= 800)
	dialog.leave()
	dialog.queue_free()
	fake.queue_free()
	api.queue_free()
	await process_frame


func _idiom_spells() -> void:
	check("forms of an idiom are one", Idioms.key_of("Spill the beans") == Idioms.key_of("spilled the beans")
		and Idioms.key_of("spill the beans") == Idioms.key_of("Spilling the beans."))
	check("whoever's it is", Idioms.key_of("have someone's back") == Idioms.key_of("have my back"))
	check("irregular forms too", Idioms.key_of("break the ice") == Idioms.key_of("broke the ice")
		and Idioms.key_of("lie low") == Idioms.key_of("lying low"))
	check("and different idioms are not", Idioms.key_of("break the ice") != Idioms.key_of("break a leg"))
	check("a sentence of one's own", Idioms.used_in("break the ice", "I told a joke to break the ice.")
		and Idioms.used_in("spill the beans", "Tom spilled all the beans yesterday"))
	check("the idiom alone is not", not Idioms.used_in("break the ice", "break the ice")
		and not Idioms.used_in("break the ice", "I like ice cream a lot"))
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var inside := true
	for type: Dictionary in Idioms.rules().types:
		for i in 200:
			var stat := Idioms.roll(type.id, random)
			inside = inside and stat >= int(type.min) and stat <= int(type.max)
	check("a stat is rolled inside its range", inside)
	var line := "spill the beans"
	check("80 and above gives it all", Idioms.power(line, 342, 80, "Spill the beans.") == 342)
	check("a missed word takes a fifth", Idioms.power(line, 342, 91, "spill the") == 274)
	check("a middling score gives that share", Idioms.power(line, 342, 50, line) == 171
		and Idioms.power(line, 342, 79, line) == 270)
	check("below 50 it fizzles", Idioms.power(line, 342, 49, line) == 103 and Idioms.fizzled(49)
		and not Idioms.fizzled(50))
	check("each type has animations to choose from", Idioms.rules().types.all(func(type: Dictionary) -> bool:
		return Idioms.animations(type.id).size() >= 5))
	check("guard and support are for the whole team", Idioms.for_team("guard") and Idioms.for_team("support"))
	check("strike and tactics are for a monster", not Idioms.for_team("strike") and not Idioms.for_team("tactics"))
	var fallback := Idioms.animation("guard", "no_such", "x")
	check("an unknown animation falls back to one of the type",
		Idioms.animations("guard").any(func(one: Dictionary) -> bool: return one.id == fallback))

	var path := "user://test_spells.json"
	DirAccess.remove_absolute(path)
	var inventory := Inventory.open(path)
	var spell := {"idiom": "spill the beans", "meaning": "tell a secret", "type": "tactics", "stat": 30,
		"animation": "cards"}
	check("a spell is kept", inventory.add_spell(spell) and inventory.spells.size() == 1)
	check("and never rolled again", not inventory.add_spell(spell.merged({"idiom": "spilled the beans", "stat": 50}, true)))
	check("the save keeps it", Inventory.open(path).spells == inventory.spells)
	DirAccess.remove_absolute(path)


## Ivy's two tools, as the game answers them.
func _registering() -> void:
	var inventory := Inventory.open("")
	var said := {"take": "1", "text": "I want to learn let the cat out of the bag"}
	var desk := Registration.new(inventory, func() -> Dictionary: return said)
	var asked := {"idiom": "Let the cat out of the bag", "type": "tactics", "meaning": "tell a secret",
		"animation": "smoke"}
	check("registering needs the check first", not desk.register(asked).registered)
	check("one word is no idiom", not desk.check({"idiom": "cat", "type": "tactics"}).ok)
	check("nor a type there is not", not desk.check({"idiom": "break the ice", "type": "fire"}).ok)
	var checked := desk.check(asked)
	check("a new idiom gets its type's animations", checked.ok and checked.animations == Idioms.animations("tactics"))
	check("the sentence comes after the check", not desk.register(asked).registered)
	said.take = "2"
	said.text = "let the cat out of the bag"
	check("the idiom alone will not do", not desk.register(asked).registered and inventory.spells.is_empty())
	said.take = "3"
	said.text = "Sam let the cat out of the bag about the party"
	check("asking about it again is allowed", desk.check(asked).ok)
	var done := desk.register(asked.merged({"stat": 9999}))
	var kind := Idioms.type_of("tactics")
	check("then it is registered, with the game's own stat", done.registered and inventory.spells.size() == 1
		and inventory.spells[0].stat >= int(kind.min) and inventory.spells[0].stat <= int(kind.max)
		and inventory.spells[0].animation == "smoke")
	check("and not twice", not desk.check(asked).ok and not desk.register(asked).registered)
	var ivy := Npc.load_file("res://data/npcs/ivy.json")
	check("Ivy can check and register", ivy.has_tool("check_idiom") and ivy.has_tool("register_spell"))
	check("and what she is told fits the chat's limits", ivy.role.length() < 6000
		and ivy.tools.all(func(tool: Dictionary) -> bool: return tool.description.length() <= 1000))


## Casts a Strike of `stat` until the fight is over, and a shield on the turns it is muddled.
func _fight(kind: String, stat: int, score := 90.0) -> Battle:
	var battle := Battle.new(kind)
	var blow := {"idiom": "spill the beans", "type": "strike", "stat": stat}
	var other := {"idiom": "hold your ground", "type": "guard", "stat": 150}
	for i in 60:
		if battle.cast(blow, score, blow.idiom).is_empty():
			battle.cast(other, score, other.idiom)
		battle.strike()
		if battle.over():
			break
	return battle


func _battles() -> void:
	var line := "spill the beans"
	var spell := func(type: String, stat: int, idiom := "") -> Dictionary:
		return {"idiom": idiom if idiom != "" else line, "type": type, "stat": stat}
	var turn := func(battle: Battle, type: String, stat: int) -> Dictionary:
		battle.cast(spell.call(type, stat), 90, line)
		return battle.strike()
	check("only a Strike spell can win", not Battle.ready_with([spell.call("guard", 200)])
		and Battle.ready_with([spell.call("guard", 200), spell.call("strike", 200)]))

	var battle := Battle.new("grumble")
	check("a fight starts whole, with the first skill known", battle.phase == Battle.TURN
		and battle.hp == 1000 and battle.monster_hp == 1400 and battle.next_attack().name == "Rock toss")
	check("the Mumble waits for a spell", battle.strike().is_empty())
	var cast := battle.cast(spell.call("strike", 300), 90, line)
	check("a strike takes the Mumble's health", cast.power == 300 and battle.monster_hp == 1100)
	check("one spell a turn", battle.cast(spell.call("strike", 300), 90, line).is_empty())
	var did := battle.strike()
	check("then the Mumble hits", did.name == "Rock toss" and did.damage == 130 and battle.hp == 870)
	check("and the next turn has the next skill", battle.phase == Battle.TURN and battle.turn == 1
		and battle.next_attack().name == "Stone skin")
	did = turn.call(battle, "tactics", 50)
	check("stone skin does no damage, and tactics wait for a blow", did.damage == 0 and battle.hardened
		and battle.weaken == 50)
	cast = battle.cast(spell.call("strike", 300), 90, line)
	check("the next Strike does half", cast.halved and cast.power == 150 and battle.monster_hp == 950)
	did = battle.strike()
	check("winding up does no damage", did.kind == "charge" and did.damage == 0 and not battle.hardened
		and battle.winding)
	did = turn.call(battle, "support", 400)
	check("healing stops at full health, and tactics weaken the big blow", did.name == "Log slam"
		and did.damage == 170 and battle.hp == 830 and battle.weaken == 0 and not battle.winding)
	did = turn.call(battle, "guard", 300)
	check("a shield takes the blow first", did.blocked == 130 and did.damage == 0 and battle.shield == 170)

	var murmur := Battle.new("murmur")
	turn.call(murmur, "strike", 200)
	did = turn.call(murmur, "strike", 200)
	check("Muddle seals the idiom just said", did.kind == "muddle" and murmur.sealed == line
		and murmur.cast(spell.call("strike", 200), 90, line).is_empty())
	check("another idiom still comes out", not murmur.cast(spell.call("guard", 150, "hold your ground"), 90,
		"hold your ground").is_empty())
	did = murmur.strike()
	check("Moss nap heals it, and the seal is gone", did.healed == 90 and murmur.monster_hp == 290
		and murmur.sealed == "")
	var alone := Battle.new("murmur")
	alone.can_seal = false
	turn.call(alone, "strike", 200)
	turn.call(alone, "strike", 200)
	check("whoever has one spell is never muddled out of it", alone.sealed == "")

	var hush := Battle.new("hush")
	turn.call(hush, "strike", 200)
	hush.cast(spell.call("guard", 400), 90, line)
	var shield := hush.shield
	did = hush.strike()
	check("thorns go through a shield", did.kind == "pierce" and did.damage == 140 and hush.shield == shield)
	var drained := Battle.new("hush")
	turn.call(drained, "strike", 400)
	turn.call(drained, "strike", 200)
	var had := drained.monster_hp
	drained.cast(spell.call("support", 150), 90, line)
	did = drained.strike()
	check("a drain takes health for the Mumble", did.kind == "drain" and did.healed == 140
		and drained.monster_hp == had + 140)
	drained = Battle.new("hush")
	turn.call(drained, "strike", 400)
	turn.call(drained, "strike", 200)
	drained.cast(spell.call("guard", 400), 90, line)
	did = drained.strike()
	check("and a shield starves it", did.damage == 0 and did.healed == 0)

	var weak := Battle.new("murmur")
	var tried := weak.cast(spell.call("strike", 300), 30, "mumble")
	check("a fizzle still does a little", tried.fizzled and tried.power == 90 and weak.monster_hp == 510)

	for kind: String in Battle.data().mumbles:
		check("the weakest strike, said well, beats a %s" % kind,
			_fight(kind, int(Idioms.type_of("strike").min)).phase == Battle.WON)
	check("a Grumble beats whoever only fizzles", _fight("grumble", 200, 20.0).phase == Battle.LOST)
	var over := _fight("murmur", 500)
	check("a fight that is over takes no more turns", over.over()
		and over.cast(spell.call("strike", 300), 90, line).is_empty() and over.strike().is_empty())

	var inventory := Inventory.open("")
	_meals_and_weapons()
	var acorns := inventory.acorns
	var spells := inventory.spells.duplicate()
	_fight("grumble", 200, 20.0)
	check("losing costs nothing", inventory.acorns == acorns and inventory.spells == spells)
	check("winning gives acorns", inventory.win_battle("hush") == 20 and inventory.acorns == acorns + 20)

func _meals_and_weapons() -> void:
	var path := "user://test_health.json"
	DirAccess.remove_absolute(path)
	check("each dish, drink and weapon says what it does", Shop.data().restaurant.keys().all(
		func(id: String) -> bool: return Inventory.effect_of(id).begins_with("Heals "))
		and ["espresso", "cappuccino", "matcha"].all(
		func(id: String) -> bool: return Inventory.effect_of(id) == "Spells +10% in your next fight.")
		and Looks.data().hands.filter(func(one: Dictionary) -> bool: return Inventory.effect_of(one.id) != "").size() == 8
		and Inventory.effect_of("croissant") == "")
	var cafe := MenuBook.new("Coffee menu", Shop.open("cafe"), Inventory.open(""), Callable())
	root.add_child(cafe)
	cafe.pick("espresso")
	var does: Label = cafe.find_child("does", true, false)
	check("the menu shows a drink's effect", does.visible and does.text == "Spells +10% in your next fight.")
	cafe.pick("croissant")
	check("and nothing for what has none", not does.visible)
	cafe.queue_free()
	var inventory := Inventory.open(path)
	check("a new player has full health and no boost", inventory.hp == 1000 and not inventory.boosted
		and not inventory.armed())
	for id: String in ["lemon_trout", "espresso", "espresso", "sword", "croissant"]:
		inventory.add(id)
	check("a dish is not wasted on full health", not inventory.consume("lemon_trout")
		and inventory.how_many("lemon_trout") == 1)
	inventory.set_hp(400)
	check("health is kept in the save", Inventory.open(path).hp == 400)
	check("a dish heals", inventory.consume("lemon_trout") and inventory.hp == 700
		and inventory.how_many("lemon_trout") == 0)
	check("a drink waits for the next fight, one at a time", inventory.consume("espresso") and inventory.boosted
		and not inventory.consume("espresso") and Inventory.open(path).boosted and inventory.hp == 700)
	inventory.use_boost()
	check("and is spent", not inventory.boosted)
	check("a weapon counts only in the hand", not inventory.armed())
	inventory.set_look(inventory.look.merged({"hand": "sword"}, true))
	check("held, it does", inventory.armed())
	inventory.set_hp(0)
	check("whoever is beaten comes round with half their health", inventory.hp == 500)
	var battle := Battle.new("grumble")
	battle.boost = 10
	battle.weapon = 10
	var strike := {"idiom": "spill the beans", "type": "strike", "stat": 300}
	check("drink and weapon add up on a Strike, the drink alone on the rest",
		battle.cast(strike, 90, strike.idiom).power == 360 and battle.strengthened("guard", 300) == 330)
	DirAccess.remove_absolute(path)


func _battle_screens() -> void:
	var fake := FakeEngclaw.new()
	root.add_child(fake)
	var world: Node3D = load("res://src/world/world.tscn").instantiate()
	world.save_path = ""
	world.first_area = "forest"
	root.add_child(world)
	world.api.open(fake.start(), fake.token)
	var inv: Inventory = world.inventory
	var settle := func(done: Callable) -> void:
		var until := Time.get_ticks_msec() + 5000
		while not done.call() and Time.get_ticks_msec() < until:
			await process_frame
	var key := func(code: Key, pressed := true) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await process_frame
	await process_frame
	var forest: ForestArea = world.area
	var count := forest.mumbles.size()
	var find := func(kind: Mumble.Kind) -> Mumble:
		for one: Mumble in forest.mumbles:
			if one.kind == kind:
				return one
		return null
	var stand_by := func(foe: Mumble) -> void:
		var at := Vector2(foe.position.x, foe.position.z)
		forest.walker = foe.position
		world.player.position = world._on_floor(at + Vector2(1.6, 0))
		for i in 3:
			await process_frame

	var murmur: Mumble = find.call(Mumble.Kind.MURMUR)
	await stand_by.call(murmur)
	check("with no Strike spell, a Mumble says where to get one", world.nearby_mumble() == murmur
		and "Strike" in world._hint.text)
	await key.call(KEY_E)
	check("and E starts nothing", world.fight == null)
	inv.add_spell({"idiom": "add fuel to the fire", "meaning": "make it worse", "type": "strike", "stat": 342,
		"animation": "fire_burst"})
	inv.add_spell({"idiom": "hold your ground", "meaning": "stand firm", "type": "guard", "stat": 260,
		"animation": "stone_wall"})
	await process_frame
	check("with one, E offers the fight", world._hint.text == "E: fight the Murmur")
	await key.call(KEY_E)
	var screen: BattleScreen = world.fight
	check("the fight begins", screen != null and screen.battle.kind == "murmur" and not world._taskbar.visible
		and not world._purse.visible and not world._hint.visible and not world._ring.visible)
	var stood: Vector3 = world.player.position
	check("the player has stepped back to face it", absf(Vector2(stood.x - murmur.position.x,
		stood.z - murmur.position.z).length() - 3.0) < 0.2)
	check("the trees are cleared for it", forest.clearing.z > 0.0)
	check("health hangs over each head, and Leave is at the top right", screen.find_child("you", true, false) != null
		and screen.find_child("foe", true, false).find_child("hp", true, false).text == "600 / 600"
		and screen.find_child("close", true, false).get_global_rect().position.y < 40)
	check("the screen is practice's: the Strike spell is in hand, and the skill is told", screen is PracticeScreen
		and screen.spell().type == "strike" and screen.find_child("card", true, false) != null
		and screen.find_child("spell0", true, false) != null
		and screen.find_child("next", true, false).text == "The Murmur is about to use Burr toss: 120 damage")
	var at_heads := screen.heads
	screen.heads = func() -> Array: return [Vector2(400, 300), Vector2(900, 200)]
	await process_frame
	var over_foe: Control = screen.find_child("foe", true, false)
	var over_you: Control = screen.find_child("you", true, false)
	check("each health hangs over its own head", over_you.get_global_rect().end.is_equal_approx(
		Vector2(400 + over_you.size.x / 2.0, 300)) and over_foe.get_global_rect().end.is_equal_approx(
		Vector2(900 + over_foe.size.x / 2.0, 200)))
	screen.heads = at_heads
	await key.call(KEY_B)
	check("no book opens in a fight", world.spells == null)
	await key.call(KEY_W)
	for i in 20:
		await process_frame
	await key.call(KEY_W, false)
	check("and there is no walking", world.player.position.distance_to(stood) < 0.01)

	screen.pause = 0.3
	fake.fail_with = "MODEL_MISSING"
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return screen.recorder.busy == "" and screen.error != "")
	check("a recording that fails takes no turn", screen.battle.turn == 0 and screen.battle.phase == Battle.TURN
		and screen.find_child("error", true, false) != null)
	fake.fail_with = ""

	fake.score = 91
	fake.heard = "add fuel to the fire"
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return not screen.last.is_empty())
	check("a spell said well strikes the Mumble in full", screen.battle.monster_hp == 600 - 342
		and screen.find_child("result", true, false) != null and screen.battle.hp == 1000)
	check("and its animation plays on the Mumble", world.get_children().any(func(node: Node) -> bool:
		return node is IdiomFx and node.position.distance_to(murmur.position) < 0.1))
	await key.call(KEY_2)
	check("nothing is picked while the blow comes", screen.spell().type == "strike" and not screen.last.is_empty())
	await settle.call(func() -> bool: return not screen.blow.is_empty())
	check("then the Mumble strikes, and the result stays up with what it did", screen.battle.hp == 880
		and screen.battle.turn == 1 and screen.find_child("result", true, false) != null
		and screen.find_child("blow", true, false).text == "The Murmur used Burr toss! You took 120 damage."
		and screen.find_child("next", true, false).text
		== "Next: Muddle, 60 damage, and you cannot say the same idiom twice running")
	await key.call(KEY_2)
	check("a number then picks the next spell", screen.spell().type == "guard" and screen.last.is_empty()
		and screen.find_child("spell1", true, false) != null)
	fake.heard = "hold your ground"
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return screen.battle.turn == 2 and screen.find_child("muddled", true, false) != null)
	check("Muddle is told, and its idiom is greyed out with another in hand", screen.battle.sealed == "hold your ground"
		and screen.battle.hp == 880 and screen.battle.shield == 200 and screen.last.is_empty()
		and screen.spell().idiom != "hold your ground" and screen.find_child("spell1", true, false).modulate.a < 1.0
		and screen.find_child("you", true, false).find_child("shield", true, false).tooltip_text == "Shield 200")
	var mine: Control = screen.find_child("you", true, false)
	var pictures: Control = mine.find_child("effects", true, false)
	check("each effect is a picture under the health box, outside it", pictures.get_parent() == mine
		and pictures.get_index() > mine.get_node("box").get_index() and pictures.get_child_count() == 2
		and pictures.get_children().all(func(one: TextureButton) -> bool: return one.texture_normal != null)
		and screen.find_child("foe", true, false).find_child("effects", true, false) == null
		and screen.find_child("detail", true, false) == null)
	(pictures.find_child("shield", true, false) as TextureButton).pressed.emit()
	await process_frame
	check("clicking one tells what it does", screen.find_child("detail", true, false) != null
		and screen.find_child("detail", true, false).find_child("about", true, false).text.begins_with("Takes damage"))
	(screen.find_child("you", true, false).find_child("muddled", true, false) as TextureButton).pressed.emit()
	await process_frame
	check("another shows its own instead", screen.shown_effect == "you/muddled"
		and "hold your ground" in screen.find_child("detail", true, false).find_child("about", true, false).text)
	(screen.find_child("you", true, false).find_child("muddled", true, false) as TextureButton).pressed.emit()
	await process_frame
	check("and clicking it again shuts it", screen.shown_effect == ""
		and screen.find_child("detail", true, false) == null)
	await key.call(KEY_2)
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	check("the sealed idiom cannot be said", screen.recorder.busy == "" and screen.battle.turn == 2
		and screen.find_child("error", true, false) != null)
	await key.call(KEY_1)
	screen.battle.monster_hp = 500
	fake.heard = "add fuel to the fire"
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return screen.find_child("blow", true, false) != null and screen.battle.turn == 3)
	check("Moss nap gives the Murmur health back", screen.battle.monster_hp == 500 - 342 + 90
		and screen.find_child("blow", true, false).text == "The Murmur used Moss nap! It got 90 health back.")

	await key.call(KEY_ESCAPE)
	check("Esc leaves the fight, at no cost", world.fight == null and world._taskbar.visible and world._purse.visible
		and forest.clearing == Vector3.ZERO and forest.mumbles.size() == count
		and forest.mumbles.all(func(one: Mumble) -> bool: return one.visible))

	await stand_by.call(murmur)
	var acorns := inv.acorns
	world.start_fight(murmur)
	screen = world.fight
	screen.pause = 0.3
	screen.battle.monster_hp = 100
	var spot := Vector2(murmur.position.x, murmur.position.z)
	fake.heard = "add fuel to the fire"
	await key.call(KEY_V)
	await key.call(KEY_V, false)
	await settle.call(func() -> bool: return screen.ended)
	check("the last blow wins", screen.battle.phase == Battle.WON and screen.find_child("won", true, false) != null
		and screen.find_child("foe", true, false) == null
		and inv.acorns == acorns + 10 and inv.how_many("crystal_small") == 1
		and screen.find_child("crystal", true, false) != null
		and world.get_tree().get_nodes_in_group(CrystalDrop.GROUP).size() == 1
		and screen.find_child("casts", true, false).text
		== "Casts: 1 · average score 91 · best: “add fuel to the fire” 91")
	check("the beaten Mumble is gone and can be walked through", forest.mumbles.size() == count - 1
		and not murmur in forest.mumbles and forest.pushed_out(spot).distance_to(spot) < 0.05)
	await key.call(KEY_E)
	check("E goes back to the forest", world.fight == null)
	check("and the crystal is gone from the ground, being in the bag",
		world.get_tree().get_nodes_in_group(CrystalDrop.GROUP).is_empty())
	await settle.call(func() -> bool: return not murmur.visible)
	check("and it has come apart", not murmur.visible)

	var grumble: Mumble = find.call(Mumble.Kind.GRUMBLE)
	var lose := func() -> void:
		var now: BattleScreen = world.fight
		now.pause = 0.3
		now.battle.hp = 1
		await key.call(KEY_V)
		await key.call(KEY_V, false)
		await settle.call(func() -> bool: return now.ended)
	await stand_by.call(grumble)
	acorns = inv.acorns
	world.start_fight(grumble)
	await lose.call()
	screen = world.fight
	check("a blow that takes the last health loses, and costs nothing", screen.battle.phase == Battle.LOST
		and screen.find_child("lost", true, false) != null and inv.acorns == acorns and inv.spells.size() == 2
		and grumble in forest.mumbles)
	await key.call(KEY_R)
	check("R fights it again, with the half health a beaten player has", world.fight != null and world.fight != screen
		and world.fight.battle.hp == 500 and inv.hp == 500 and world.fight.battle.monster_hp == 1400)
	await lose.call()
	await key.call(KEY_E)
	var fire: Array = forest.layout.fire
	check("E wakes the player by the camp's fire", world.fight == null
		and Vector2(world.player.position.x, world.player.position.z).distance_to(Vector2(fire[0], fire[2])) < 3.5)

	await stand_by.call(grumble)
	world.start_fight(grumble)
	world.go_to("town")
	await process_frame
	check("leaving the forest ends a fight", world.fight == null and world._taskbar.visible)

	world.queue_free()
	fake.queue_free()
	await process_frame
