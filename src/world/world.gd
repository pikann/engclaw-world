## The game: the player, the follow camera, and moving between areas.
## WASD or arrows walk, Shift runs, E uses a door or a seat, drag turns, wheel zooms.
extends Node3D

var _areas := {"town": TownArea, "cafe": CafeArea, "home": HomeArea, "yard": YardArea}
const WALK := 1.5
const RUN := 2.8
const CLIMB := 18.0  # how quickly the player steps up on to a kerb or a doorstep, and down again
const SEAT_REACH := 0.8
const DOOR_REACH := 0.9
const TALK_REACH := 1.8
## Where the player stands to be looked at while choosing a new look, and the camera's turn there.
const FITTING := {"barber": Vector3(-0.6, 1.0, 0.35), "clothing": Vector3(1.1, 2.6, 0.3)}

var area: Area
var area_name := ""
var player: Character
var seat := -1
var dialog: Dialog  # set while the player is talking with someone
var bag: BagScreen  # set while the bag is open
var map: MapScreen  # set while the map is open
var card: ConfirmCard  # set while the player is asked to buy something
var wardrobe: Wardrobe  # set while the player is choosing a new look
var book: LookBook      # its pictures, once they are asked for
var _shop := ""          # whose wardrobe it is
var _before := {}       # where the player and the camera were before
var _listener := {}     # who is being talked with, and which way they faced before
var save_path := Inventory.SAVE  # "" keeps nothing
var first_area := ""  # where to begin; "" lets the save decide
var inventory: Inventory
var _purse: PanelContainer
var api: LocalApi
var _stood_at := Vector3.ZERO
var _ring := MeshInstance3D.new()
var _camera := Camera3D.new()
var _hint := Label.new()
var _taskbar := Taskbar.new()
var _yaw := 0.42
var _pitch := 0.6
var _distance := 9.0  # where the zoom is set
var _zoom := 9.0      # where the camera is, easing towards it
var _look_at := Vector3.ZERO


func _ready() -> void:
	var samples := "--sample-bag" in OS.get_cmdline_user_args()  # for looking only: never saved
	inventory = Inventory.open("" if samples else save_path)
	if samples:
		inventory.fill_with_samples()
	player = Character.of(inventory.look)
	add_child(player)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.3
	var yellow := StandardMaterial3D.new()
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	yellow.albedo_color = Color("ffd23f")
	torus.material = yellow
	_ring.mesh = torus
	_ring.scale.y = 0.15
	add_child(_ring)
	_camera.fov = 34
	_camera.near = 0.2  # finer depth far off, so details close to a wall do not flicker
	add_child(_camera)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -56
	_hint.offset_right = -510  # clear of the task bar
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_outline_color", Color("1b1830"))
	_hint.add_theme_constant_override("outline_size", 8)
	var layer := CanvasLayer.new()
	layer.add_child(_hint)
	add_child(layer)
	add_child(_taskbar)
	_taskbar.chosen.connect(func(id: String) -> void:
		if id == "home":
			go_home()
		elif id == "map":
			toggle_map()
		else:
			toggle_bag())
	_purse = PanelContainer.new()
	_purse.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 24, Vector3(16, 4, 4))))
	var coins := Style.acorns(str(inventory.acorns))
	_purse.add_child(coins)
	_purse.position = Vector2(20, 20)
	layer.add_child(_purse)
	inventory.changed.connect(func() -> void:
		coins.get_node("amount").text = str(inventory.acorns)
		_dress())
	api = Connection.open(self)
	# A new player wakes up at home.
	go_to(first_area if first_area != "" else ("home" if inventory.is_new else "town"))


## Switches area, putting the player at `at` (or the area's own start).
func go_to(name: String, at: Variant = null, facing := PI) -> void:
	_end_talk()
	close_bag()
	close_map()
	if area:
		remove_child(area)
		area.queue_free()
	area_name = name
	area = _areas[name].new() if _areas.has(name) else ShopArea.new(name)
	add_child(area)
	seat = -1
	var spot: Vector2 = area.spawn if at == null else at
	player.position = _on_floor(spot)
	player.rotation.y = facing
	player.play("Idle", 0.0)
	_yaw = area.start_view.x
	_pitch = area.start_view.y
	_distance = area.start_view.z
	_zoom = _distance
	_look_at = player.position + Vector3(0, area.look_height, 0)


## One frame of movement. `wish` is a direction on the ground, in world space.
func walk(wish: Vector2, running: bool, delta: float) -> void:
	if wish == Vector2.ZERO:
		if seat < 0:
			player.play("Idle")
			_step(delta)
		return
	if seat >= 0:
		_stand_up()
	wish = wish.normalized()
	var p := area.pushed_out(Vector2(player.position.x, player.position.z) + wish * (RUN if running else WALK) * delta)
	player.position = Vector3(p.x, player.position.y, p.y)
	_step(delta)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(wish.x, wish.y), 1.0 - exp(-14.0 * delta))
	player.play("Run" if running else "Walk")


## Where the player stands at `spot`, on whatever floor is there.
func _on_floor(spot: Vector2) -> Vector3:
	return Vector3(spot.x, area.floor_height(spot), spot.y)


## Moves the player up or down towards the floor under them.
func _step(delta: float) -> void:
	var height := area.floor_height(Vector2(player.position.x, player.position.z))
	player.position.y = lerpf(player.position.y, height, 1.0 - exp(-CLIMB * delta))


## The door within reach, or {}.
func nearby_door() -> Dictionary:
	for door in area.doors:
		if seat < 0 and Vector2(player.position.x, player.position.z).distance_to(door.at) < DOOR_REACH:
			return door
	return {}


func nearby_seat() -> int:
	var best := -1
	var reach := SEAT_REACH
	for i in area.seats.size():
		var d := Vector2(area.seats[i][0] - player.position.x, area.seats[i][1] - player.position.z).length()
		if d < reach and not area.taken.has(i):
			best = i
			reach = d
	return best


## The nearest character within reach, or {}.
func nearby_npc() -> Dictionary:
	var best := {}
	var reach := TALK_REACH
	for person in area.people:
		var d := Vector2(player.position.x, player.position.z).distance_to(person.at)
		if seat < 0 and d < reach:
			best = person
			reach = d
	return best


func talk_to(person: Dictionary) -> void:
	close_bag()
	close_map()
	var npc := Npc.load_file(person.file)
	var away: Vector2 = person.at - Vector2(player.position.x, player.position.z)
	player.rotation.y = atan2(away.x, away.y)
	player.play("Idle")
	var character: Character = person.character
	_listener = {"character": character, "facing": character.rotation.y,
		"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	character.rotation.y = atan2(-away.x, -away.y)  # they turn to the player
	if area_name == "town":  # out in the open the camera comes in, over the player's shoulder
		_yaw = wrapf(character.rotation.y + 0.65, -PI, PI)
		_pitch = 0.25
		_distance = 5.5
	_give_tools(npc)
	dialog = Dialog.new(Conversation.new(api, npc))
	dialog.closed.connect(_end_talk)
	dialog.feedback_shown.connect(func(shown: bool) -> void:
		if book:
			book.visible = not shown)  # the book would cover it
	add_child(dialog)
	_taskbar.visible = false


## A character can do what the tools in their data name. What a tool does is the game's: it fixes the
## prices and asks the player, whoever the character is.
func _give_tools(npc: Npc) -> void:
	var shop := Shop.open(npc.shop) if npc.has_tool("get_menu") or npc.has_tool("sell_item") else null
	var can := {
		"get_menu": func(_arguments: Dictionary) -> Dictionary: return shop.menu(),
		"sell_item": func(arguments: Dictionary) -> Dictionary:
			return await shop.sell(str(arguments.get("item", "")), inventory, ask_to_buy),
		"show_book": func(_arguments: Dictionary) -> Dictionary:
			_open_book()
			return {"open": true, "next": "Advise them: suggest one choice that suits what they have on, and say why. Do not ask what they want."},
		"preview_hair": func(arguments: Dictionary) -> Dictionary:
			_open_book()  # they asked to see something on themselves
			return wardrobe.preview_hair(arguments),
		"apply_haircut": func(_arguments: Dictionary) -> Dictionary: return await wardrobe.apply_haircut(ask_to_cut),
		"list_clothes": func(_arguments: Dictionary) -> Dictionary: return wardrobe.list_clothes(),
		"try_on": func(arguments: Dictionary) -> Dictionary:
			_open_book()
			return wardrobe.try_on(arguments),
		"sell_clothes": func(arguments: Dictionary) -> Dictionary:
			return await wardrobe.sell_clothes(arguments, ask_to_wear),
	}
	for tool: Dictionary in npc.tools:
		if can.has(tool.name):  # one the game has not got yet is answered as such
			npc.handlers[tool.name] = can[tool.name]
	if FITTING.has(npc.shop):  # the player tries things on themselves there
		_open_wardrobe(npc)


func _open_wardrobe(npc: Npc) -> void:
	wardrobe = Wardrobe.new(inventory)
	wardrobe.changed.connect(_dress)
	_shop = npc.shop
	npc.context = func() -> String:
		return wardrobe.scene(npc.shop == "clothing", book.tab if book else "") if wardrobe else ""


## Opens the shop's book of choices and has the player step out to try them. Only the character opens
## it, when the player asks them.
func _open_book() -> void:
	if wardrobe == null or book:
		return
	book = LookBook.new(wardrobe, _shop == "clothing", ask_to_wear)
	book.closed.connect(_close_book)
	book.visible = not dialog.is_showing_feedback()
	add_child(book)
	dialog.set_book(_close_book)
	# Step out to where the whole of them can be seen, facing the camera.
	_before = {"position": player.position, "facing": player.rotation.y, "yaw": _yaw, "pitch": _pitch, "distance": _distance}
	var spot: Vector3 = FITTING[_shop]
	var at := area.pushed_out(Vector2(spot.x, spot.y))
	player.position = _on_floor(at)
	player.rotation.y = spot.z
	_yaw = spot.z
	_pitch = 0.12
	_distance = 4.6
	_zoom = _distance


func _close_wardrobe() -> void:
	if wardrobe == null:
		return
	_close_book()
	wardrobe = null
	_dress()  # what was not paid for comes off


## Shuts the book: what was not paid for comes off, and the player steps back.
func _close_book() -> void:
	if book == null:
		return
	wardrobe.revert()
	dialog.set_book(Callable())
	remove_child(book)
	book.queue_free()
	book = null
	player.position = _before.position
	player.rotation.y = _before.facing
	_yaw = _before.yaw
	_pitch = _before.pitch
	_distance = _before.distance
	_zoom = _distance


## Puts on the player what is on show, or else what is theirs.
func _dress() -> void:
	var look := wardrobe.showing if wardrobe else inventory.look
	if player.look != look:
		player.wear(look)


func _end_talk() -> void:
	if dialog == null:
		return
	dialog.conversation.leave()
	_listener.character.rotation.y = _listener.facing
	if area_name == "town":  # the camera came in for this talk
		_yaw = _listener.yaw
		_pitch = _listener.pitch
		_distance = _listener.distance
	if card:
		card.answer(false)
	_close_wardrobe()
	remove_child(dialog)
	dialog.queue_free()
	dialog = null
	_taskbar.visible = true


func toggle_bag() -> void:
	if bag:
		close_bag()
		return
	if dialog:
		return
	close_map()
	bag = BagScreen.new(inventory, api)
	bag.closed.connect(close_bag)
	add_child(bag)
	_taskbar.held = "bag"
	if seat < 0:
		player.play("Idle")


func close_bag() -> void:
	if bag == null:
		return
	remove_child(bag)
	bag.queue_free()
	bag = null
	_taskbar.held = ""


func toggle_map() -> void:
	if map:
		close_map()
		return
	if dialog:
		return
	close_bag()
	map = MapScreen.new("home" if area_name in ["home", "yard"] else "square")
	map.closed.connect(close_map)
	map.travel.connect(func(place: String) -> void:
		if place == "home":
			go_home()
		else:
			go_to("town"))
	add_child(map)
	_taskbar.held = "map"
	_purse.visible = false  # the map's window covers its corner
	if seat < 0:
		player.play("Idle")


func close_map() -> void:
	if map == null:
		return
	remove_child(map)
	map.queue_free()
	map = null
	_taskbar.held = ""
	_purse.visible = true


## The Home button: in front of the player's own door.
func go_home() -> void:
	if dialog == null:
		go_to("yard", YardArea.AT_DOOR, 0.0)


## The confirm card for something from the menu.
func ask_to_buy(id: String, price: int) -> bool:
	var item: Dictionary = Inventory.catalogue()[id]
	var name: String = item.name.to_lower()
	var article := "an" if name.left(1) in ["a", "e", "i", "o", "u"] else "a"
	return await _ask(id, "Buy %s %s?" % [article, name], item.about, price, "Buy", name)


## The confirm card for a new hairstyle, beard or face.
func ask_to_cut(price: int) -> bool:
	return await _ask("scissors", "Keep this new look?", "Your hair and face as you see them now.", price,
		"Do it", "haircut")


## The confirm card for what is on show, `part` being "outfit", "hand" or "accessory".
func ask_to_wear(part: String, price: int) -> bool:
	if wardrobe == null:
		return false
	var id: String = wardrobe.showing[part]
	var item: Dictionary = Inventory.catalogue()[id]
	var name: String = item.name.to_lower()
	return await _ask(id, "%s the %s?" % ["Take" if price == 0 else "Buy", name], item.about, price,
		"Take it" if price == 0 else "Buy", name)


## Shows the confirm card while the character asks, and waits for the answer.
func _ask(picture: String, title: String, about: String, price: int, yes_word: String, item: String) -> bool:
	if dialog == null or card:
		return false
	card = ConfirmCard.new(load("res://assets/ui/bag/%s.png" % picture), title, about, price, inventory.acorns, yes_word)
	card.aside = book != null  # the new look stays in sight
	card.answered.connect(func(_yes: bool) -> void: card = null)
	add_child(card)
	var talk := dialog
	talk.set_asking(true)
	talk.conversation.ask_about(item, price)  # not awaited
	var yes: bool = await card.answered
	if is_instance_valid(talk):
		talk.conversation.stop_asking()
		talk.set_asking(false)
	return yes


## The E key: talk, stand up, use a door, or sit down.
func use() -> void:
	if dialog or bag or map:
		return
	if not nearby_npc().is_empty():
		talk_to(nearby_npc())
		return
	if seat >= 0:
		_stand_up()
		return
	var door := nearby_door()
	if not door.is_empty():
		go_to(door.to, door.get("spawn"), door.facing)
		return
	var i := nearby_seat()
	if i < 0:
		return
	_stood_at = player.position
	seat = i
	area.taken[i] = true
	player.sit_on(area.seats[i])


func _stand_up() -> void:
	area.taken.erase(seat)
	seat = -1
	player.position = _stood_at
	player.play("Idle", 0.15)


func _key(code: Key) -> bool:
	return Input.is_physical_key_pressed(code)


func _process(delta: float) -> void:
	var x := float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
	var z := float(_key(KEY_S) or _key(KEY_DOWN)) - float(_key(KEY_W) or _key(KEY_UP))
	if dialog == null and bag == null and map == null:  # the player stands still while a screen is open
		walk(Vector2(x, z).rotated(-_yaw), _key(KEY_SHIFT), delta)  # relative to the camera
	_ring.position = player.position + Vector3(0, 0.015, 0)
	_ring.visible = seat < 0
	var door := nearby_door()
	var person := nearby_npc()
	_hint.visible = dialog == null and bag == null and map == null
	if not person.is_empty():
		_hint.text = "E: talk to " + person.name
	elif seat >= 0:
		_hint.text = "E: stand up"
	elif not door.is_empty():
		_hint.text = "E: " + door.label
	elif nearby_seat() >= 0:
		_hint.text = "E: sit down"
	else:
		_hint.text = "WASD: walk   Shift: run   drag: turn   scroll: zoom"
	var height := _aim_height()
	_zoom = lerpf(_zoom, _distance, 1.0 - exp(-12.0 * delta))
	if book == null:
		_look_at.y += _aim_height() - height  # the aim moves with the zoom, not behind it
	# At a fitting the player stands left of the middle, beside the book.
	var goal := player.position + (Vector3(cos(_yaw) * 0.45, 0.2, -sin(_yaw) * 0.45) if book else Vector3(0, _aim_height(), 0))
	if dialog and book == null and area_name == "town":  # on whoever is speaking, above the talk screen
		goal = _listener.character.position + Vector3(0, 0.15, 0)
	_look_at = _look_at.lerp(goal, 1.0 - exp(-6.0 * delta))
	var back := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.look_at_from_position(_look_at + back * _zoom, _look_at)
	area.clear_view(_look_at, _camera.position)


## How high above the player's feet the camera aims. An area that aims high, to take in its roofs, comes
## down as the camera zooms in, so the player keeps their place in the picture.
func _aim_height() -> float:
	var near := minf(0.6, area.look_height)
	return clampf(area.look_height * _zoom / area.start_view.z, near, area.look_height)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			use()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw = clampf(wrapf(_yaw - event.relative.x * 0.005, -PI, PI), area.yaw_limits.x, area.yaw_limits.y)
		_pitch = clampf(_pitch + event.relative.y * 0.004, 0.25, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(4.0, _distance - 0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(20.0, _distance + 0.6)
