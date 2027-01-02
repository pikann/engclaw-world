## The game: the player, the follow camera, and moving between areas.
## WASD or arrows walk, Shift runs, E uses a door or a seat, Q held casts a learned spell, drag turns, wheel zooms.
extends Node3D

var _areas := {"town": TownArea, "cafe": CafeArea, "home": HomeArea, "yard": YardArea, "farm": FarmArea, "waterfall": WaterfallArea,
	"academy": AcademyArea, "barracks": BarracksArea, "forest": ForestArea}
const OPEN_AIR := ["town", "farm", "waterfall", "academy", "barracks", "forest"]  # where people are talked with out of doors
const WALK := 1.5
const RUN := 2.8
const CLIMB := 18.0  # how quickly the player steps up on to a kerb or a doorstep, and down again
const SEAT_REACH := 0.8
const DOOR_REACH := 0.9
const TALK_REACH := 1.8
const PLOT_REACH := 0.75
const FOE_REACH := 3.2     # from a Mumble's middle, to start a fight with it
## How far from each kind a fight begins, and how tall it stands, for the spells that fall on it.
const STANDOFF := {Mumble.Kind.MURMUR: 3.0, Mumble.Kind.HUSH: 3.8, Mumble.Kind.GRUMBLE: 4.3}
const FOE_TALL := {Mumble.Kind.MURMUR: 0.6, Mumble.Kind.HUSH: 1.8, Mumble.Kind.GRUMBLE: 2.2}
## The camera in a fight, as in practice: behind the player, who stands to the left of the Mumble ("turn"),
## aimed under the ground to clear the card ("aim", per metre of distance). Farther off for the big ones.
const FIGHT_VIEW := {"turn": 0.35, "pitch": 0.42, "aim": -0.05, "clearing": 7.0, "crowd": 9.0}
const FOE_VIEW := {Mumble.Kind.MURMUR: 8.0, Mumble.Kind.HUSH: 10.5, Mumble.Kind.GRUMBLE: 12.0}
const BY_THE_FIRE := Vector2(2.4, 0.6)  # from the camp's fire: where one wakes after losing
const SPOT_REACH := 0.8   # from the step of a fishing place
const YARD := Vector2(0, 1.0)  # the barracks' training yard: its middle
const YARD_REACH := 5.6
const PRACTICE_SPOT := Vector2(-0.9, 0.3)  # where one stands to practise, facing the dummies
const DUMMY := Vector2(0, -3.2)           # the one the spells are tried on
const DUMMY_TALL := 1.45
const PRACTICE_VIEW := {"yaw": 0.0, "pitch": 0.42, "distance": 9.5, "aim": -0.4}  # aim: under the ground, to clear the panel
const TALK_TURNS: Array[float] = [0.65, -0.65, 1.15, -1.15]  # of the camera from whoever one talks with, out of doors
## The view while fishing, from the way the place faces: turned a little, above and behind.
const FISHING_VIEW := {"turn": -0.75, "pitch": 0.54, "distance": 7.0, "ahead": 1.1}
const FISHING_TURNS := {"Gus's Hut": 0.75}  # where a wall would be in the way, the other side
## Where the player stands to be looked at while choosing a new look, and the camera's turn there.
const FITTING := {"barber": Vector3(-0.6, 1.0, 0.35), "clothing": Vector3(1.1, 2.6, 0.3),
	"forge": Vector3(3.85, 1.85, -0.24)}

var area: Area
var area_name := ""
var player: Character
var seat := -1
var dialog: Dialog  # set while the player is talking with someone
var bag: BagScreen  # set while the bag is open
var map: MapScreen  # set while the map is open
var card: ConfirmCard  # set while the player is asked to buy something
var wardrobe: Wardrobe  # set while the player is choosing a new look
var book: CanvasLayer   # the shop's pictures, once they are asked for: a LookBook or a FurnitureBook
var arrange: ArrangeScreen  # set while the player is arranging their furniture
var lesson: LessonScreen  # set while the player is growing a plant
var planting: PlantPanel  # set while the player is choosing a seed
var fishing: FishingScreen  # set while the player is fishing
var spells: SpellBook    # set while the spell book is open
var practice: PracticeScreen  # set while the player practises spells in the yard
var fight: BattleScreen    # set while the player fights a Mumble
var _foe: Mumble           # the one being fought
var spell_card: SpellCard     # set while a spell being learned from Ivy is on show
var _target := MeshInstance3D.new()  # under whoever a practised spell is for
## The characters the Transform spell is on, the player among them: Character -> seconds left.
var changed := {}
var casting: CastingScreen
var _mark := MeshInstance3D.new()  # under whoever the spell is for, when that is not the player
var _plot := -1           # the plot it goes in
var _plot_tag := PanelContainer.new()  # over the nearest plant: what it is and what it needs next
var _tag_title := Style.label("", 17)
var _tag_next := Style.label("", 13, Style.SOFT)
var holding := {}        # the piece in hand while arranging: {"id", "index" (-1 from storage), "turn"}
var held_at := Vector2.ZERO  # where on the floor it is held
var _ghost: Node3D       # its see-through double
var _grab := Vector2.ZERO    # from the pointer to the middle of the held piece
var _pan := Vector2.ZERO     # how far the view has been moved while arranging
var _pressed_at := Vector2.INF  # where the mouse button went down, to tell a click from a drag
var _arrange_button: Button
var _shop := ""          # whose wardrobe it is
var _menu: Shop          # what is on sale in the talk, for its menu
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
var _lift := 0.0  # tilt added while the ground hides the player
var _distance := 9.0  # where the zoom is set
var _zoom := 9.0      # where the camera is, easing towards it
var _look_at := Vector3.ZERO


func _ready() -> void:
	Style.dress_tooltips()
	var samples := "--sample-bag" in OS.get_cmdline_user_args()  # for looking only: never saved
	var shown := ""  # a house to look at, with `-- --house=garden_house`: never saved
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--house="):
			shown = argument.get_slice("=", 1)
	inventory = Inventory.open("" if samples or shown != "" else save_path)
	if samples:
		inventory.fill_with_samples()
	inventory.move_into(shown)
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
	_plot_tag.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 18, Vector3(16, 6, 6))))
	var tag := VBoxContainer.new()
	tag.add_theme_constant_override("separation", 3)
	_plot_tag.add_child(tag)
	_tag_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(_tag_title)
	tag.add_child(_tag_next)
	var grow := HBoxContainer.new()
	grow.alignment = BoxContainer.ALIGNMENT_CENTER
	grow.add_child(Style.key("E"))
	grow.add_child(Style.label("Grow", 14))
	tag.add_child(grow)
	_plot_tag.visible = false
	layer.add_child(_plot_tag)
	_taskbar.chosen.connect(func(id: String) -> void:
		if id == "home":
			go_home()
		elif id == "map":
			toggle_map()
		elif id == "spells":
			toggle_spells()
		else:
			toggle_bag())
	_purse = PanelContainer.new()
	_purse.add_theme_stylebox_override("panel", Style.shadowed(Style.box(Style.CREAM, 24, Vector3(16, 4, 4))))
	var coins := Style.acorns(str(inventory.acorns))
	_purse.add_child(coins)
	var health := Style.label("", 16, Style.RED)  # shown when there is something to heal
	health.name = "health"
	var show_health := func() -> void:
		health.text = "HP %d / %d" % [inventory.hp, Inventory.max_hp()]
		health.visible = inventory.hp < Inventory.max_hp()
	show_health.call()
	inventory.changed.connect(show_health)
	coins.add_child(health)
	_purse.position = Vector2(20, 20)
	layer.add_child(_purse)
	_arrange_button = Style.button([Style.label("Arrange", 16), Style.key("F")], Style.CREAM, 24, Vector3(16, 5, 5), 3)
	_arrange_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_arrange_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_arrange_button.offset_right = -20
	_arrange_button.offset_top = 20
	_arrange_button.pressed.connect(start_arranging)
	layer.add_child(_arrange_button)
	inventory.changed.connect(func() -> void:
		coins.get_node("amount").text = str(inventory.acorns)
		_dress())
	api = Connection.open(self)
	casting = CastingScreen.new(api, player)
	casting.said.connect(_on_said)
	add_child(casting)
	var mark: MeshInstance3D = _ring.duplicate()
	var purple := yellow.duplicate()
	purple.albedo_color = CastingScreen.MARK
	mark.mesh = torus.duplicate()
	mark.mesh.material = purple
	_mark = mark
	_mark.visible = false
	add_child(_mark)
	_target.mesh = _mark.mesh
	_target.visible = false
	add_child(_target)
	# A new player wakes up at home.
	go_to(first_area if first_area != "" else "yard" if shown != "" else ("home" if inventory.is_new else "town"))


## Switches area, putting the player at `at` (or the area's own start).
func go_to(name: String, at: Variant = null, facing := PI) -> void:
	for one: Character in changed.keys():
		if one != player:  # they are left behind, and the area with them
			changed.erase(one)
	if casting:
		casting.drop()  # whoever it was for may be left behind
	get_tree().call_group(SpellFx.GROUP, "hide")
	stop_arranging()
	_end_talk()
	close_bag()
	close_map()
	close_farm()
	stop_fishing()
	stop_practice()
	stop_fight()
	close_spells()
	if area:
		remove_child(area)
		area.queue_free()
	area_name = name
	area = _areas[name].new() if _areas.has(name) else ShopArea.new(name)
	area.house = inventory.house
	area.island = inventory.island
	add_child(area)
	if name in Furnishings.ROOMS:
		area.furnishings = Furnishings.new(area, name, inventory)
		area.add_child(area.furnishings)
	seat = -1
	var spot: Vector2 = area.pushed_out(area.spawn if at == null else at)
	player.position = _on_floor(spot)
	player.rotation.y = facing
	player.play("Idle", 0.0)
	_yaw = area.start_view.x
	_pitch = area.start_view.y
	_distance = area.start_view.z
	_zoom = _distance
	_look_at = player.position + Vector3(0, area.look_height, 0)
	if changed.has(player):  # big things are smaller indoors, and whole again outside
		_shape(player, player.form.get_meta("thing"))


## Why the spell cannot be cast now: "" when it can.
func cannot_cast() -> String:
	if not inventory.knows_transform:
		return "not learned"
	if dialog or bag or map or spells or lesson or planting or fishing or practice or fight or arrange or card:
		return "busy"
	return ""


## The character a pointer at `screen` is on: the nearest one there, else the player.
func character_at(screen: Vector2) -> Character:
	var from := _camera.project_ray_origin(screen)
	var way := _camera.project_ray_normal(screen)
	var best := player
	var nearest := INF
	for one: Character in [player] + area.find_children("*", "Node3D", true, false).filter(
			func(node: Node) -> bool: return node is Character and not node.get_parent().name == "form"):
		var feet := _feet(one)
		var near := Geometry3D.get_closest_points_between_segments(from, from + way * 100.0,
			feet + Vector3(0, 0.15, 0), feet + Vector3(0, one.height(), 0))
		if near[0].distance_to(near[1]) < 0.32 and from.distance_to(near[0]) < nearest:
			nearest = from.distance_to(near[0])
			best = one
	return best


## Q goes down: the spell is for `target`, the player when the pointer is on no one else.
func start_casting(target: Character) -> void:
	if cannot_cast() != "":
		return
	casting.press(target, "" if target == player else _name_of(target))


func _name_of(one: Character) -> String:
	for person in area.people:
		if person.character == one:
			return person.name
	return "them"


## Marks whoever the pointer is on (or whoever is being cast at), and keeps the spell's timer.
func _draw_casting() -> void:
	var free := cannot_cast() == ""
	if not free and (casting.casting() or casting.showing()):
		casting.drop()
	var one := player
	if free:
		one = casting.target if casting.casting() else character_at(get_viewport().get_mouse_position())
	_mark.visible = one != player
	if one == player:
		casting.aim("")
	else:
		_mark.position = _feet(one) + Vector3(0, 0.015, 0)
		casting.aim(_name_of(one), _camera.unproject_position(_feet(one) + Vector3(0, one.height() + 0.2, 0)))
	var mine: bool = changed.has(player) and not (bag or map or spells)
	casting.count_down(player.form.get_meta("thing").names[0] if mine else "", changed[player] if mine else 0.0)


## A name was heard: the player casts, the spell flies to whoever it is for, and they change. A name
## that will do nothing is answered at once.
func _on_said(target: Character, heard: String, score: float) -> void:
	var turn := casting.turn
	var asked := Shapeshift.find(heard)
	if cannot_cast() == "" and not asked.is_empty() and (asked.id != Shapeshift.BACK or changed.has(target)):
		var away := target.global_position - player.global_position
		if target != player and seat < 0:
			player.rotation.y = atan2(away.x, away.z)
		player.hop(SpellFx.WIND_UP)
		SpellFx.swirl(self, _feet(player), player.height())
		await get_tree().create_timer(SpellFx.WIND_UP).timeout
		if turn != casting.turn or not is_instance_valid(target):
			return
		if target != player:
			await SpellFx.bolt(self, _feet(player) + Vector3(0, player.height() * 0.6, 0),
				_feet(target) + Vector3(0, target.height() * 0.5, 0)).landed
			if turn != casting.turn or not is_instance_valid(target):
				return
	casting.show_result(cast_transform(target, heard, score), score)


## Covers a change with a puff, and has what comes of it spring up out of it.
func _puff(one: Character) -> void:
	SpellFx.puff(self, _feet(one), one.height())
	one.pop()


## Casts the Transform spell on `target` with what was heard and its score. Returns what came of it:
## {"done": true, "id", "seconds", "weak"}, or {"done": false, "reason"}: "not learned", "busy",
## "unknown" for no name in what was heard, or "nothing to change back".
func cast_transform(target: Character, heard: String, score: float) -> Dictionary:
	var why := cannot_cast()
	if why != "":
		return {"done": false, "reason": why}
	var asked := Shapeshift.find(heard)
	if asked.is_empty():
		return {"done": false, "reason": "unknown"}
	if asked.id == Shapeshift.BACK:
		if not changed.has(target):
			return {"done": false, "reason": "nothing to change back"}
		change_back(target)
		return {"done": true, "id": asked.id, "seconds": 0.0, "weak": false}
	changed[target] = Shapeshift.seconds(score, target != player)
	_shape(target, Shapeshift.thing(asked.id))
	_puff(target)
	return {"done": true, "id": asked.id, "seconds": changed[target], "weak": Shapeshift.weak(score)}


func change_back(one: Character) -> void:
	if changed.erase(one):
		one.change_back()
		_puff(one)


func _shape(one: Character, thing: Dictionary) -> void:
	var indoors := not (area_name in OPEN_AIR or area_name == "yard")
	var shape := Form.of(thing, float(Shapeshift.data().indoor_size) if indoors else 0.0)
	shape.set_meta("thing", thing)
	one.become(shape)
	one.form.position.y = _feet(one).y - one.global_position.y


## Where a character's feet would be if they stood: on the floor, even for one sitting down.
func _feet(one: Character) -> Vector3:
	var at := one.global_position
	return Vector3(at.x, area.floor_height(Vector2(at.x, at.z)), at.z)


## Counts the spell down, and keeps what stands in for a seated character on the floor.
func _wear_off(delta: float) -> void:
	for one: Character in changed.keys():
		changed[one] -= delta
		if changed[one] <= 0.0:
			change_back(one)
		else:
			one.form.position.y = _feet(one).y - one.global_position.y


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
	area.walker = player.position
	var p := area.pushed_out(Vector2(player.position.x, player.position.z) + wish * (RUN if running else WALK) * delta)
	player.position = Vector3(p.x, player.position.y, p.y)
	area.climb(p)
	_step(delta)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(wish.x, wish.y), 1.0 - exp(-14.0 * delta))
	player.play("Run" if running else "Walk")


## Where the player stands at `spot`, on whatever floor is there.
func _on_floor(spot: Vector2) -> Vector3:
	return Vector3(spot.x, area.floor_height(spot), spot.y)


## Moves the player up or down towards the floor under them.
func _step(delta: float) -> void:
	area.walker = player.position
	var height := area.floor_height(Vector2(player.position.x, player.position.z))
	player.position.y = maxf(lerpf(player.position.y, height, 1.0 - exp(-CLIMB * delta)), height - area.max_sink)


## The door within reach, or {}.
func nearby_door() -> Dictionary:
	for door in area.doors:
		if seat < 0 and area.level == 0 \
				and Vector2(player.position.x, player.position.z).distance_to(door.at) < DOOR_REACH:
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
		if seat < 0 and d < reach and not changed.has(person.character):  # a thing cannot talk
			best = person
			reach = d
	return best


func talk_to(person: Dictionary) -> void:
	if changed.has(person.character):
		return
	change_back(player)
	close_bag()
	close_map()
	close_farm()
	close_spells()
	var npc := Npc.load_file(person.file)
	var away: Vector2 = person.at - Vector2(player.position.x, player.position.z)
	player.rotation.y = atan2(away.x, away.y)
	player.play("Idle")
	var character: Character = person.character
	_listener = {"character": character, "facing": character.rotation.y,
		"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	character.rotation.y = atan2(-away.x, -away.y)  # they turn to the player
	if area_name in OPEN_AIR:  # out in the open the camera comes in, over the player's shoulder
		_pitch = 0.25
		_distance = 5.5
		_yaw = _talk_yaw(character, _distance * cos(_pitch))
	_shop = npc.shop
	_give_tools(npc)
	dialog = Dialog.new(Conversation.new(api, npc))
	dialog.inventory = inventory
	dialog.closed.connect(_end_talk)
	dialog.feedback_shown.connect(func(shown: bool) -> void:
		if book:
			book.visible = not shown)  # the book would cover it
	add_child(dialog)
	_taskbar.visible = false


## Over the player's shoulder, or, where something would stand in the way, from further round.
func _talk_yaw(character: Character, out: float) -> float:
	var at := Vector2(character.position.x, character.position.z)
	for turn in TALK_TURNS:
		var yaw := wrapf(character.rotation.y + turn, -PI, PI)
		var camera := at + Vector2(sin(yaw), cos(yaw)) * out
		# Nor from over higher ground, whose bushes and walls would be all there was to see.
		var clear := area.floor_height(camera) - character.position.y < 0.6
		for post in area.posts:
			var foot := Vector2(post.x, post.y)
			clear = clear and Geometry2D.get_closest_point_to_segment(foot, at, camera).distance_to(foot) > post.z
		if clear:
			return yaw
	return wrapf(character.rotation.y + TALK_TURNS[0], -PI, PI)


## A character can do what the tools in their data name. What a tool does is the game's: it fixes the
## prices and asks the player, whoever the character is.
func _give_tools(npc: Npc) -> void:
	var shop := Shop.open(npc.shop) if npc.has_tool("get_menu") or npc.has_tool("sell_item") or npc.has_tool("take_order") else null
	_menu = shop
	var registration := Registration.new(inventory, func() -> Dictionary:
		return {"take": dialog.conversation.take_id, "text": dialog.conversation.heard} if dialog else {"take": "", "text": ""})
	var can := {
		# Lambdas, which keep the registration alive for as long as the character can be asked.
		"check_idiom": func(arguments: Dictionary) -> Dictionary:
			var answer := registration.check(arguments)
			if answer.ok and dialog:
				_offer_spell({"idiom": answer.idiom, "meaning": answer.meaning, "type": answer.type})
			return answer,
		"register_spell": func(arguments: Dictionary) -> Dictionary:
			var answer := registration.register(arguments)
			if answer.registered and dialog:
				_show_new_spell(inventory.spell(Idioms.key_of(answer.idiom)))
			return answer,
		"get_menu": func(_arguments: Dictionary) -> Dictionary: return shop.menu(inventory),
		"take_order": func(arguments: Dictionary) -> Dictionary:
			return shop.take_order(str(arguments.get("item", "")), inventory),
		"serve_bill": func(_arguments: Dictionary) -> Dictionary:
			return await shop.serve_bill(inventory, ask_to_buy.bind(shop.fish.get(shop.order, {}))),
		"sell_item": func(arguments: Dictionary) -> Dictionary:
			return await shop.sell(str(arguments.get("item", "")), inventory, ask_to_buy),
		"show_book": func(_arguments: Dictionary) -> Dictionary:
			_open_book()
			if shop:
				return {"open": true, "next": "Say the menu is open and recommend one thing on it."}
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
		"list_weapons": func(_arguments: Dictionary) -> Dictionary: return wardrobe.list_clothes(),
		"sell_weapon": func(arguments: Dictionary) -> Dictionary:
			return await wardrobe.sell_clothes(arguments, ask_to_wear),
		"list_furniture": func(arguments: Dictionary) -> Dictionary:
			return Furniture.list(inventory, str(arguments.get("kind", ""))),
		"request_materials": func(arguments: Dictionary) -> Dictionary:
			return Furniture.request_materials(str(arguments.get("item", "")), inventory),
		"sell_furniture": func(arguments: Dictionary) -> Dictionary:
			return await Furniture.sell(str(arguments.get("item", "")), inventory, ask_to_buy_furniture),
		"list_seeds": func(arguments: Dictionary) -> Dictionary:
			return SeedTrade.list(inventory, str(arguments.get("family", ""))),
		"sell_seed": func(arguments: Dictionary) -> Dictionary:
			return await SeedTrade.sell_seed(str(arguments.get("sound", "")), inventory, ask_to_buy_seed),
		"buy_harvest": func(arguments: Dictionary) -> Dictionary:
			return await SeedTrade.buy_harvest(str(arguments.get("plant", "")), int(arguments.get("count", 0)),
				inventory, ask_to_sell_harvest),
		"list_houses": func(_arguments: Dictionary) -> Dictionary: return Estate.list(inventory),
		"show_house": func(arguments: Dictionary) -> Dictionary: return _show_house(str(arguments.get("house", ""))),
		"buy_house": func(arguments: Dictionary) -> Dictionary:
			return await Estate.buy_house(str(arguments.get("house", "")), inventory, ask_to_buy_estate),
		"expand_island": func(_arguments: Dictionary) -> Dictionary:
			return await Estate.expand(inventory, ask_to_buy_estate),
		"explain_plot": func(_arguments: Dictionary) -> Dictionary: return Lessons.explain_plot(inventory),
		"check_crop": func(_arguments: Dictionary) -> Dictionary: return Lessons.check_crop(inventory),
	}
	for tool: Dictionary in npc.tools:
		if can.has(tool.name):  # one the game has not got yet is answered as such
			npc.handlers[tool.name] = can[tool.name]
	if FITTING.has(npc.shop):  # the player tries things on themselves there
		_open_wardrobe(npc)


func _open_wardrobe(npc: Npc) -> void:
	wardrobe = Wardrobe.new(inventory, npc.shop)
	wardrobe.changed.connect(_dress)
	npc.context = func() -> String:
		return wardrobe.scene(npc.shop != "barber", book.tab if book else "") if wardrobe else ""


## The `show_house` tool: Penny's listings, open at that house, or at the wider island.
func _show_house(said: String) -> Dictionary:
	var id := Estate.LAND if said.to_lower().contains(Estate.LAND) else Estate.find(said)
	_open_book()
	var listings := book as EstateBook
	if listings and id != "":
		listings.pick(id)
	if id == "" or id == Estate.LAND:
		return {"open": true, "next": "Say the listings are open and suggest one house."}
	var entry: Dictionary = Estate.data().houses[id]
	return {"open": true, "house": Estate.name_of(id), "about": entry.about,
		"price": Estate.words(Estate.price_of(entry), Estate.acorns_of(entry)), "next": "Say one nice thing about this house."}


## Opens the shop's book of choices and has the player step out to try them. Only the character opens
## it, when the player asks them.
func _open_book() -> void:
	if book or dialog == null:
		return
	if _shop == "seeds":
		book = SeedBook.new(inventory, ask_to_buy_seed, ask_to_sell_harvest)
		book.closed.connect(_close_book)
		book.visible = not dialog.is_showing_feedback()
		add_child(book)
		dialog.set_book(_close_book)
		return
	if _shop == "estate":
		book = EstateBook.new(inventory, ask_to_buy_estate)
		book.closed.connect(_close_book)
		book.visible = not dialog.is_showing_feedback()
		add_child(book)
		dialog.set_book(_close_book)
		return
	if _shop == "furniture":
		book = FurnitureBook.new(inventory, ask_to_buy_furniture)
		book.closed.connect(_close_book)
		book.visible = not dialog.is_showing_feedback()
		add_child(book)
		dialog.set_book(_close_book)
		return
	if _shop in ["cafe", "restaurant"]:
		book = MenuBook.new("Coffee menu" if _shop == "cafe" else "Restaurant menu", _menu, inventory, ask_to_buy)
		book.closed.connect(_close_book)
		book.visible = not dialog.is_showing_feedback()
		add_child(book)
		dialog.set_book(_close_book)
		return
	if wardrobe == null:
		return
	book = LookBook.new(wardrobe, _shop != "barber", ask_to_wear)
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
	_close_book()
	if wardrobe == null:
		return
	wardrobe = null
	_dress()  # what was not paid for comes off


## Shuts the book: what was not paid for comes off, and the player steps back.
func _close_book() -> void:
	if book == null:
		return
	if wardrobe:
		wardrobe.revert()
	dialog.set_book(Callable())
	remove_child(book)
	book.queue_free()
	book = null
	if wardrobe == null:  # the catalogue leaves the player where they are
		return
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
	_close_spell_card()
	if _listener.is_empty():  # a call: there is nobody standing there
		if card:
			card.answer(false)
		_close_book()
		remove_child(dialog)
		dialog.queue_free()
		dialog = null
		if arrange:
			arrange.calling = false
		return
	_listener.character.rotation.y = _listener.facing
	if area_name in OPEN_AIR:  # the camera came in for this talk
		_yaw = _listener.yaw
		_pitch = _listener.pitch
		_distance = _listener.distance
	if card:
		card.answer(false)
	_close_wardrobe()
	remove_child(dialog)
	dialog.queue_free()
	dialog = null
	_listener = {}
	_taskbar.visible = true


func toggle_bag() -> void:
	if bag:
		close_bag()
		return
	if dialog or lesson or planting or fishing or practice or fight:
		return
	close_map()
	close_spells()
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
	if dialog or lesson or planting or fishing or practice or fight:
		return
	close_bag()
	close_spells()
	map = MapScreen.new({"home": "home", "yard": "home", "farm": "farm", "waterfall": "waterfall",
		"academy": "academy", "barracks": "barracks", "forest": "forest",
		"forge": "barracks"}.get(area_name, "square"))
	map.closed.connect(close_map)
	map.travel.connect(func(place: String) -> void:
		if place in ["farm", "waterfall"]:  # one arrives by their west gate, facing in
			go_to(place, null, PI / 2)
		elif place in ["academy", "barracks"]:  # off its bridge, on the east side
			go_to(place, null, -PI / 2)
		elif place == "forest":  # through its gate, facing north
			go_to(place, null, PI)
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


func toggle_spells() -> void:
	if spells:
		close_spells()
		return
	if dialog or lesson or planting or fishing or practice or fight or arrange:
		return
	close_bag()
	close_map()
	spells = SpellBook.new(inventory, api)
	spells.closed.connect(close_spells)
	add_child(spells)
	_taskbar.held = "spells"
	_purse.visible = false  # the book covers its corner
	if seat < 0:
		player.play("Idle")


## The yard's open ground, where idiom spells are practised.
func in_yard() -> bool:
	return area_name == "barracks" and seat < 0 \
		and Vector2(player.position.x, player.position.z).distance_to(YARD) < YARD_REACH


## E in the training yard: the player faces the dummies, and picks a spell.
func start_practice() -> void:
	change_back(player)
	close_bag()
	close_map()
	close_spells()
	player.position = _on_floor(PRACTICE_SPOT)
	player.rotation.y = atan2(DUMMY.x - PRACTICE_SPOT.x, DUMMY.y - PRACTICE_SPOT.y)
	player.play("Idle")
	_before = {"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	_yaw = PRACTICE_VIEW.yaw
	_pitch = PRACTICE_VIEW.pitch
	_distance = PRACTICE_VIEW.distance
	practice = PracticeScreen.new(inventory, api)
	practice.closed.connect(stop_practice)
	practice.aimed.connect(_aim_practice)
	practice.cast.connect(_cast_practice)
	add_child(practice)
	_taskbar.visible = false


func stop_practice() -> void:
	if practice == null:
		return
	get_tree().call_group(SpellFx.GROUP, "queue_free")
	remove_child(practice)
	practice.queue_free()
	practice = null
	_target.visible = false
	_yaw = _before.yaw
	_pitch = _before.pitch
	_distance = _before.distance
	_taskbar.visible = true


## Puts the ring under whoever the picked spell is for.
func _aim_practice(team: bool) -> void:
	_target.position = (player.position if team else _on_floor(DUMMY)) + Vector3(0, 0.02, 0)
	_target.visible = true


## A practised spell takes effect: on the player for a team's spell, else on the dummy, with what it
## gave rising from there.
func _cast_practice(spell: Dictionary, power: int, fizzled: bool) -> void:
	var team := Idioms.for_team(spell.type)
	var at := player.position if team else _on_floor(DUMMY)
	var tall := player.height() if team else DUMMY_TALL
	get_tree().call_group(SpellFx.GROUP, "queue_free")
	# A blow such as the star volley flies in from the caster; a spell on oneself has nowhere to come from.
	IdiomFx.play(self, spell.animation, at, tall, player.position if not team else at, fizzled)
	var amount := SpellCard.number(spell.type, power)
	SpellFx.number(self, "+" + amount if spell.type == "support" else amount, SpellCard.COLOURS[spell.type].lightened(0.45),
		at + Vector3(0, tall, 0) + _camera.global_basis.x * 0.75, 0.6 if fizzled else 1.0)


## While the spell is not yet theirs, Ivy's check shows it at the side.
func _offer_spell(offer: Dictionary) -> void:
	_close_spell_card()
	spell_card = SpellCard.new(offer, false)
	add_child(spell_card)


## The new spell, with the strength the game rolled for it.
func _show_new_spell(spell: Dictionary) -> void:
	_close_spell_card()
	spell_card = SpellCard.new(spell, true)
	spell_card.closed.connect(_close_spell_card)
	spell_card.book_asked.connect(func() -> void:
		_end_talk()
		toggle_spells()
		spells.spell = Idioms.key_of(spell.idiom)
		spells.turn_to("Idioms"))
	add_child(spell_card)


func _close_spell_card() -> void:
	if spell_card == null:
		return
	remove_child(spell_card)
	spell_card.queue_free()
	spell_card = null


func close_spells() -> void:
	if spells == null:
		return
	remove_child(spells)
	spells.queue_free()
	spells = null
	_taskbar.held = ""
	_purse.visible = true


## The Mumble near enough to fight, or null.
func nearby_mumble() -> Mumble:
	if area_name != "forest" or seat >= 0:
		return null
	var best: Mumble = null
	var reach := FOE_REACH
	for one: Mumble in area.mumbles:
		var d := Vector2(player.position.x - one.position.x, player.position.z - one.position.z).length()
		if d < reach:
			best = one
			reach = d
	return best


## E by a Mumble, with a Strike spell to hand: the player steps back to face it, and the fight begins.
func start_fight(foe: Mumble) -> void:
	if fight or not Battle.ready_with(inventory.spells):
		return
	change_back(player)
	casting.drop()
	close_bag()
	close_map()
	close_spells()
	var at := Vector2(foe.position.x, foe.position.z)
	var start := _standoff(at, float(STANDOFF[foe.kind]))
	player.position = _on_floor(start)
	player.rotation.y = atan2(at.x - start.x, at.y - start.y)
	player.play("Idle")
	_foe = foe
	_foe.face(start)
	_before = {"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	var back := start - at
	_yaw = wrapf(atan2(back.x, back.y) + FIGHT_VIEW.turn, -PI, PI)
	_pitch = FIGHT_VIEW.pitch
	_distance = FOE_VIEW[foe.kind]
	var middle := at.lerp(start, 0.5)
	area.clearing = Vector3(middle.x, middle.y, FIGHT_VIEW.clearing)
	for one: Mumble in area.mumbles:  # only the one fought is in the picture
		one.visible = one == foe or Vector2(one.position.x, one.position.z).distance_to(at) > FIGHT_VIEW.crowd
	fight = BattleScreen.new(Battle.new(Mumble.Kind.find_key(foe.kind).to_lower()), inventory, api)
	fight.heads = _heads
	fight.cast.connect(_cast_in_fight)
	fight.struck.connect(_foe_strikes)
	fight.won.connect(_foe_beaten)
	fight.again.connect(_fight_again)
	fight.closed.connect(_leave_fight)
	add_child(fight)
	_taskbar.visible = false
	_purse.visible = false


## Where on the screen the two heads are, for the health that hangs over them.
func _heads() -> Array:
	return [_camera.unproject_position(player.position + Vector3(0, player.height() + 0.25, 0)),
		_camera.unproject_position(_foe.position + Vector3(0, float(FOE_TALL[_foe.kind]) + 0.5, 0))]


## A clear place to stand `far` from a Mumble at `at`: as near as may be to the side the player came from.
func _standoff(at: Vector2, far: float) -> Vector2:
	var came := (Vector2(player.position.x, player.position.z) - at).angle()
	var walker: Vector3 = area.walker
	area.walker = Vector3(at.x, area.floor_height(at), at.y)  # far from any spot tried: no step is too high
	var best := Vector2(player.position.x, player.position.z)
	for i in 16:
		var turn := (i + 1) / 2 * TAU / 16.0 * (1 if i % 2 else -1)
		var spot := at + Vector2.from_angle(came + turn) * far
		if area.pushed_out(spot).distance_to(spot) < 0.05:
			best = spot
			break
	area.walker = walker
	return best


func stop_fight() -> void:
	if fight == null:
		return
	get_tree().call_group(SpellFx.GROUP, "queue_free")
	get_tree().call_group(CrystalDrop.GROUP, "queue_free")
	fight.recorder.drop()
	remove_child(fight)
	fight.queue_free()
	fight = null
	area.clearing = Vector3.ZERO
	for one: Mumble in area.mumbles:
		one.visible = true
	_foe = null
	_yaw = _before.yaw
	_pitch = _before.pitch
	_distance = _before.distance
	_taskbar.visible = true
	_purse.visible = true


## Leaving costs nothing; who has lost wakes by the camp's fire.
func _leave_fight() -> void:
	var lost := fight.battle.phase == Battle.LOST
	stop_fight()
	if lost:
		var fire: Array = area.layout.fire
		var spot := Vector2(fire[0], fire[2]) + BY_THE_FIRE
		area.walker = Vector3(spot.x, area.floor_height(spot), spot.y)
		player.position = _on_floor(area.pushed_out(spot))
		_look_at = player.position + Vector3(0, area.look_height, 0)


func _fight_again() -> void:
	var foe := _foe
	stop_fight()
	start_fight(foe)


## A spell said in a fight takes effect: on the player for a team's spell, else on the Mumble.
func _cast_in_fight(spell: Dictionary, power: int, fizzled: bool) -> void:
	var team := Idioms.for_team(spell.type)
	var at: Vector3 = player.position if team else _foe.position
	var tall: float = player.height() if team else FOE_TALL[_foe.kind]
	get_tree().call_group(SpellFx.GROUP, "queue_free")
	IdiomFx.play(self, spell.animation, at, tall, player.position if not team else at, fizzled)
	var amount := SpellCard.number(spell.type, power)
	SpellFx.number(self, "+" + amount if spell.type == "support" else amount, SpellCard.COLOURS[spell.type].lightened(0.45),
		at + Vector3(0, minf(tall, 1.4), 0) + _camera.global_basis.x * (1.5 if tall > 1.5 else 0.75), 0.6 if fizzled else 1.0)
	if spell.type == "strike":
		_foe.flinch()


## The Mumble uses its skill, and what it did is told over whom it did it to.
func _foe_strikes(did: Dictionary) -> void:
	if did.has("damage") and did.damage > 0 and did.kind != "drain" and did.fx != "dash":
		_foe.lunge()
	var tall: float = FOE_TALL[_foe.kind]
	var lands := BattleFx.play(self, did.fx, _foe, tall, player.position, player.height())
	var right := _camera.global_basis.x
	var you := player.position + Vector3(0, player.height() * 0.6, 0) - right * 0.9
	var its := _foe.position + Vector3(0, tall * 0.6, 0) + right * (0.6 + tall * 0.4)
	if did.damage > 0:
		_number("−%d" % did.damage, Color("ff8a7a"), you, lands)
	elif did.blocked > 0:
		_number("Blocked", SpellCard.COLOURS.guard.lightened(0.45), you, lands)
	if did.healed > 0:
		_number("+%d" % did.healed, SpellCard.COLOURS.support.lightened(0.45), its, lands)


func _number(text: String, colour: Color, at: Vector3, after: float) -> void:
	var label := SpellFx.number(self, text, colour, at)
	label.visible = false
	label.create_tween().tween_callback(label.show).set_delay(after)


## The Mumble comes apart, and can be walked through from now.
func _foe_beaten() -> void:
	area.remove_mumble(_foe)
	_foe.come_apart()
	IdiomFx.play(self, "feathers", _foe.position, FOE_TALL[_foe.kind], _foe.position)
	var drop := CrystalDrop.new(Battle.data().mumbles[fight.battle.kind].crystal)
	drop.position = _foe.position + Vector3(0, CrystalDrop.FLOATS_AT, 0)
	add_child(drop)


## The fishing place whose step the player is at, or -1.
func nearby_spot() -> int:
	if area_name != "waterfall" or seat >= 0:
		return -1
	var at := Vector2(player.position.x, player.position.z)
	for i in area.spots.size():
		var spot: Array = area.spots[i].at
		if at.distance_to(Vector2(spot[0], spot[1])) < SPOT_REACH \
				and absf(player.position.y - area.floor_height(Vector2(spot[0], spot[1]))) < 0.6:
			return i
	return -1


## E at a step: the line goes in, and the view comes round to the water.
func start_fishing(index: int) -> void:
	change_back(player)
	close_bag()
	close_map()
	close_spells()
	var spot: Dictionary = area.spots[index]
	player.rotation.y = spot.facing
	player.play("Idle")
	_before = {"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	_yaw = wrapf(spot.facing + PI + float(FISHING_TURNS.get(spot.name, FISHING_VIEW.turn)), -PI, PI)
	_pitch = FISHING_VIEW.pitch
	_distance = FISHING_VIEW.distance
	fishing = FishingScreen.new(inventory, api, spot.fish)
	fishing.closed.connect(stop_fishing)
	add_child(fishing)
	_taskbar.visible = false


func stop_fishing() -> void:
	if fishing == null:
		return
	remove_child(fishing)
	fishing.queue_free()
	fishing = null
	_yaw = _before.yaw
	_pitch = _before.pitch
	_distance = _before.distance
	_taskbar.visible = true


## The Home button: in front of the player's own door.
func go_home() -> void:
	if dialog == null and lesson == null and planting == null and fishing == null and practice == null:
		go_to("yard", null, 0.0)  # by the front door


## The confirm card for something from the menu; `fish` is what a dish takes besides acorns.
func ask_to_buy(id: String, price: int, fish := {}) -> bool:
	var item: Dictionary = Inventory.catalogue()[id]
	var name: String = item.name.to_lower()
	var article := "an" if name.left(1) in ["a", "e", "i", "o", "u"] else "a"
	var title := "Buy %s %s?" % [article, name] if fish.is_empty() else "Pay for the %s?" % name
	return await _ask(id, title, item.about, price, "Buy" if fish.is_empty() else "Pay", name, false,
		MenuBook.fish_marks(fish, inventory))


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


## The confirm card for a seed.
func ask_to_buy_seed(id: String, price: int) -> bool:
	var item: Dictionary = Inventory.catalogue()[id]
	return await _ask(id, "Buy a %s?" % item.name, item.about, price, "Take it" if price == 0 else "Buy", item.name)


## The confirm card for selling some of the harvest.
func ask_to_sell_harvest(material: String, count: int, price: int) -> bool:
	var what := Farm.amount(material, count)
	return await _ask(material, "Sell %s?" % what, "You have %d." % inventory.how_many(material), price, "Sell", what, true)


## Shows the confirm card while the character asks, and waits for the answer.
func _ask(picture: String, title: String, about: String, price: int, yes_word: String, item: String,
		earning := false, materials: Array[Control] = []) -> bool:
	if dialog == null or card:
		return false
	card = ConfirmCard.new(load(Inventory.picture(picture)), title, about, price, inventory.acorns, yes_word)
	card.aside = book != null  # the new look stays in sight
	card.earning = earning
	card.materials = materials
	if Farm.is_seed(picture):
		card.free_note = "A free seed, so you can always start again."
	return await _put(card, item, price, earning)


## Puts the card up, the character asking aloud about `item` at `price`, and gives the answer.
func _put(shown: ConfirmCard, item: String, price: Variant, earning := false) -> bool:
	card = shown
	card.answered.connect(func(_yes: bool) -> void: card = null)
	add_child(card)
	var talk := dialog
	talk.set_asking(true)
	talk.conversation.ask_about(item, price, earning)  # not awaited
	var yes: bool = await card.answered
	if is_instance_valid(talk):
		talk.conversation.stop_asking()
		talk.set_asking(false)
	return yes


## The confirm card for a house, or for a wider island (Estate.LAND), paid in acorns and magic crystals.
func ask_to_buy_estate(id: String) -> bool:
	if dialog == null or card:
		return false
	var land := id == Estate.LAND
	var entry: Dictionary = Estate.wider(inventory.island) if land else Estate.data().houses[id]
	var name: String = entry.name if land else Estate.name_of(id)
	var price := Estate.price_of(entry)
	var acorns := Estate.acorns_of(entry)
	var shown := ConfirmCard.new(EstateBook.square("island_%d" % (inventory.island + 1) if land else id),
		"Buy the %s?" % name.to_lower(), entry.about, acorns, inventory.acorns, "Buy")
	shown.aside = book != null
	shown.photo = true
	shown.materials = Estate.marks(price, inventory)
	shown.note = "%d acorns left. %s" % [inventory.acorns - acorns,
		"Everything on your island stays." if land else "Your furniture goes to storage."]
	return await _put(shown, name.to_lower(), Estate.words(price, acorns))


## The confirm card for a piece of furniture, paid in acorns and materials.
func ask_to_buy_furniture(id: String) -> bool:
	var item: Dictionary = Inventory.catalogue()[id]
	var name: String = item.name.to_lower()
	var article := "an" if name.left(1) in ["a", "e", "i", "o", "u"] else "a"
	return await _ask(id, "Buy %s %s?" % [article, name], item.about, Furniture.price_of(id), "Buy", name, false,
		Furniture.material_marks(id, inventory))


## Arranging the furniture at home or in the yard: the view rises, and pieces are picked up and put
## down with the mouse, or by ringing Juno.
func start_arranging() -> void:
	if arrange or dialog or bag or map or spells or lesson or planting or area.furnishings == null:
		return
	change_back(player)
	if seat >= 0:
		_stand_up()
	player.play("Idle")
	player.visible = false  # out of the way of the furniture
	_hint.offset_left = 270  # clear of the panel
	_hint.offset_right = 0
	_before = {"yaw": _yaw, "pitch": _pitch, "distance": _distance}
	_pitch = 0.9
	_distance = 10.0 if area_name == "home" else 14.0
	_pan = Vector2.ZERO
	area.keep_pieces = true
	arrange = ArrangeScreen.new(area.furnishings)
	arrange.picked.connect(pick_stored)
	arrange.turn_pressed.connect(turn_held)
	arrange.put_away_pressed.connect(put_held_away)
	arrange.call_pressed.connect(call_juno)
	arrange.done.connect(func() -> void:
		if holding.is_empty():
			stop_arranging.call_deferred()
		else:
			drop_held())  # Esc first lets go of what is in hand
	add_child(arrange)
	_taskbar.visible = false


func stop_arranging() -> void:
	if arrange == null:
		return
	_end_talk()
	drop_held()
	area.keep_pieces = false
	remove_child(arrange)
	arrange.queue_free()
	arrange = null
	_yaw = _before.yaw
	_pitch = _before.pitch
	_distance = _before.distance
	_taskbar.visible = true
	player.visible = true
	_hint.offset_left = 0
	_hint.offset_right = -510
	_clear_player()


## Moves the player out of whatever has been put down on them.
func _clear_player() -> void:
	player.position = _on_floor(area.pushed_out(Vector2(player.position.x, player.position.z)))


## Takes a stored piece in hand.
func pick_stored(id: String) -> void:
	drop_held()
	if arrange == null or inventory.how_many(id) == 0:
		return
	_grab = Vector2.ZERO
	_hold({"id": id, "index": -1, "turn": 0}, Vector2(_look_at.x, _look_at.z))


## Takes a standing piece in hand; `pointer` is where on the floor it was taken hold of.
func pick_up(index: int, pointer := Vector2.INF) -> void:
	drop_held()
	if arrange == null:
		return
	var piece: Dictionary = area.furnishings.pieces()[index]
	var at := Vector2(piece.x, piece.z)
	_grab = Vector2.ZERO if pointer == Vector2.INF else at - pointer
	area.furnishings.held = index
	area.furnishings.refresh()
	_hold({"id": piece.id, "index": index, "turn": piece.turn}, at)


func _hold(what: Dictionary, at: Vector2) -> void:
	holding = what
	_ghost = Furnishings.model(what.id)
	add_child(_ghost)
	arrange.holding = what.id
	move_held(at)


## Carries the held piece to a place on the floor, and shows whether it can go there.
func move_held(at: Vector2) -> void:
	if holding.is_empty():
		return
	held_at = Furnishings.snap(holding.id, at.snappedf(0.05))
	_ghost.position = Vector3(held_at.x, area.floor_height(held_at) + 0.04, held_at.y)
	_ghost.rotation.y = deg_to_rad(holding.turn)
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(0.3, 0.9, 0.4, 0.35) if area.furnishings.fits(holding.id, held_at, holding.turn,
		holding.index) else Color(0.95, 0.25, 0.25, 0.5)
	for mesh: MeshInstance3D in [_ghost] + _ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = tint


func turn_held() -> void:
	if holding.is_empty():
		return
	holding.turn = posmod(holding.turn + (90 if Furniture.is_tile(holding.id) else 45), 360)
	move_held(held_at)


## Puts the held piece down where it is. False, keeping it in hand, when it cannot go there.
func put_down() -> bool:
	if holding.is_empty() or not area.furnishings.fits(holding.id, held_at, holding.turn, holding.index):
		return false
	var what := holding
	var at := held_at
	_let_go()
	if what.index < 0:
		inventory.place(area_name, what.id, at.x, at.y, what.turn, area.level)
	else:
		inventory.move(area_name, what.index, at.x, at.y, what.turn)
	area.furnishings.refresh()
	_clear_player()
	if what.index < 0 and Furniture.is_tile(what.id) and inventory.how_many(what.id) > 0:
		pick_stored(what.id)  # a path or a field is laid a square at a time
		move_held(at)
	return true


## Lets go of the held piece, leaving it where it was.
func drop_held() -> void:
	if holding.is_empty():
		return
	_let_go()
	area.furnishings.refresh()


func put_held_away() -> void:
	if holding.is_empty():
		return
	var index: int = holding.index
	_let_go()
	if index >= 0 and not inventory.put_away(area_name, index):
		arrange.say("Harvest the plant first.")
	area.furnishings.refresh()


func _let_go() -> void:
	holding = {}
	area.furnishings.held = -1
	remove_child(_ghost)
	_ghost.queue_free()
	_ghost = null
	if arrange:
		arrange.holding = ""


## A click on the floor while arranging: picks up what is there, or puts down what is in hand.
func click_floor(screen: Vector2) -> void:
	var from := _camera.project_ray_origin(screen)
	var way := _camera.project_ray_normal(screen)
	var point: Variant = Plane(Vector3.UP, area.floor_y(area.level)).intersects_ray(from, way)
	if not holding.is_empty():
		if point != null:
			move_held(Vector2(point.x, point.z) + _grab)
		put_down()
		return
	var index: int = area.furnishings.piece_hit(from, way)
	if index >= 0:
		pick_up(index, Vector2.INF if point == null else Vector2(point.x, point.z))


## Rings Juno, who moves things as the player says.
func call_juno() -> void:
	if arrange == null or dialog:
		return
	drop_held()
	var npc := Npc.load_file("res://data/npcs/juno.json").on_the_phone()
	_shop = "furniture"  # she sells over the phone too
	_give_tools(npc)
	npc.handlers.merge({
		"place_item": func(arguments: Dictionary) -> Dictionary: return _say_where(arguments, true),
		"move_item": func(arguments: Dictionary) -> Dictionary: return _say_where(arguments, false),
		"turn_item": _say_turn,
		"put_away": _say_put_away,
	})
	npc.context = func() -> String: return area.furnishings.describe() if area.furnishings else ""
	_listener = {}
	dialog = Dialog.new(Conversation.new(api, npc))
	dialog.inventory = inventory
	dialog.closed.connect(_end_talk)
	dialog.feedback_shown.connect(func(shown: bool) -> void:
		if book:
			book.visible = not shown)
	add_child(dialog)
	arrange.calling = true


## The piece Juno is asked to move: {"id", "index" (-1 for one in storage)}, or {"error"}. With
## `from_storage`, a stored one is taken before a standing one.
func _named(said: String, from_storage: bool) -> Dictionary:
	var furnishings := area.furnishings
	var standing := Furniture.find(said, furnishings.pieces().map(func(p: Dictionary) -> String: return p.id))
	var stored := Furniture.find(said, inventory.ids("furniture"))
	var at := Vector2(player.position.x, player.position.z)
	if stored != "" and (from_storage or standing == ""):
		return {"id": stored, "index": -1}
	if standing != "":
		return {"id": standing, "index": furnishings.nearest(standing, at)}
	return {"error": "there is no %s here or in storage" % said}


## The `place_item` and `move_item` tools.
func _say_where(arguments: Dictionary, from_storage: bool) -> Dictionary:
	drop_held()
	var what := _named(str(arguments.get("item", "")), from_storage)
	if what.has("error"):
		return {"done": false, "reason": what.error}
	var furnishings := area.furnishings
	var spot := furnishings.spot_for(what.id, str(arguments.get("relation", "next to")),
		str(arguments.get("target", "middle")), Vector2(cos(_yaw), -sin(_yaw)), what.index)
	if spot.has("error"):
		return {"done": false, "reason": spot.error, "places": spot.get("places", [])}
	var index: int = what.index
	if index < 0:
		inventory.place(area_name, what.id, spot.x, spot.z, spot.turn, area.level)
		index = furnishings.pieces().size() - 1
	else:
		inventory.move(area_name, index, spot.x, spot.z, spot.turn)
	furnishings.refresh()
	_clear_player()
	return {"done": true, "item": Furniture.name_of(what.id), "now": furnishings.where(index)}


func _say_turn(arguments: Dictionary) -> Dictionary:
	drop_held()
	var what := _named(str(arguments.get("item", "")), false)
	if what.has("error") or what.index < 0:
		return {"done": false, "reason": "it is not standing here"}
	var piece: Dictionary = area.furnishings.pieces()[what.index]
	var turn: float = piece.turn + {"left": 90, "right": -90}.get(str(arguments.get("direction", "")), 180)
	if not area.furnishings.fits(what.id, Vector2(piece.x, piece.z), turn, what.index):
		return {"done": false, "reason": "there is no room to turn it there"}
	inventory.move(area_name, what.index, piece.x, piece.z, turn)
	area.furnishings.refresh()
	_clear_player()
	return {"done": true, "item": Furniture.name_of(what.id)}


func _say_put_away(arguments: Dictionary) -> Dictionary:
	drop_held()
	var what := _named(str(arguments.get("item", "")), false)
	if what.has("error") or what.index < 0:
		return {"done": false, "reason": "it is not standing here"}
	if not inventory.put_away(area_name, what.index):
		return {"done": false, "reason": "something is growing in it: it has to be harvested first"}
	area.furnishings.refresh()
	return {"done": true, "item": Furniture.name_of(what.id), "now": "in storage"}


## The planted or empty plot the player is standing by, or -1. Only those in the yard are planted.
func nearby_plot(planted: Variant = null) -> int:
	if area_name != "yard" or seat >= 0 or area.furnishings == null:
		return -1
	return area.furnishings.plot_near(Vector2(player.position.x, player.position.z), PLOT_REACH, planted)


## E at a plot: grow what is in it, or choose a seed to put in it.
func use_plot(index: int) -> void:
	change_back(player)
	var piece: Dictionary = area.furnishings.pieces()[index]
	var at := Vector2(piece.x, piece.z) - Vector2(player.position.x, player.position.z)
	if at.length() > 0.05:
		player.rotation.y = atan2(at.x, at.y)
	player.play("Idle")
	if piece.has("crop"):
		open_lesson(index)
		return
	_plot = index
	planting = PlantPanel.new(inventory)
	planting.closed.connect(close_farm)
	planting.chosen.connect(plant)
	add_child(planting)


func plant(seed_id: String) -> void:
	if not inventory.plant("yard", _plot, seed_id):
		return
	var index := _plot
	close_farm()
	area.furnishings.refresh()
	_clear_player()
	open_lesson(index)


func open_lesson(index: int) -> void:
	close_farm()
	_plot = index
	lesson = LessonScreen.new(inventory, api, index)
	lesson.closed.connect(close_farm)
	lesson.grew.connect(func() -> void: area.furnishings.refresh.call_deferred())
	lesson.plant_again.connect(func(seed_id: String) -> void:
		close_farm()
		plant(seed_id))
	_taskbar.visible = false
	add_child(lesson)


func close_farm() -> void:
	for screen: CanvasLayer in [lesson, planting]:
		if screen:
			remove_child(screen)
			screen.queue_free()
	if lesson:
		_taskbar.visible = true
	lesson = null
	planting = null


## The card over the nearest plant within reach.
func _draw_plot_tag() -> void:
	var index := -1 if dialog or bag or map or spells or arrange or lesson or planting else nearby_plot(true)
	_plot_tag.visible = index >= 0
	if index < 0:
		return
	var piece: Dictionary = area.furnishings.pieces()[index]
	var run := SoundRun.from_dict(piece.crop.sound, piece.crop.run)
	_tag_title.text = Farm.crop_title(piece.crop.sound)
	_tag_next.text = "Next: " + run.next_step()
	_plot_tag.reset_size()
	var above := _camera.unproject_position(Vector3(piece.x, 0.95, piece.z))
	_plot_tag.position = above - Vector2(_plot_tag.size.x / 2.0, _plot_tag.size.y)


## The E key: talk, stand up, use a door, plant or grow, or sit down.
func use() -> void:
	if dialog or bag or map or spells or arrange or lesson or planting or fishing or practice or fight:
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
	var plot := nearby_plot()
	if plot >= 0:
		use_plot(plot)
		return
	var place := nearby_spot()
	if place >= 0:
		start_fishing(place)
		return
	if in_yard():
		start_practice()
		return
	if nearby_mumble():
		start_fight(nearby_mumble())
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
	_wear_off(delta)
	var x := float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
	var z := float(_key(KEY_S) or _key(KEY_DOWN)) - float(_key(KEY_W) or _key(KEY_UP))
	if arrange:  # the same keys move the view instead
		_pan += Vector2(x, z).rotated(-_yaw) * 5.0 * delta
		_pan = _pan.clamp(-Vector2.ONE * (9 + YardArea.GROWN[area.island]), Vector2.ONE * (9 + YardArea.GROWN[area.island])) if area_name == "yard" else _pan.clamp(Vector2(-3, -2.5), Vector2(3, 2.5))
	elif dialog == null and bag == null and map == null and spells == null and lesson == null and planting == null \
			and fishing == null and practice == null and fight == null:
		# the player stands still while a screen is open
		walk(Vector2(x, z).rotated(-_yaw), _key(KEY_SHIFT), delta)  # relative to the camera
	_ring.position = player.position + Vector3(0, 0.015, 0)
	_ring.visible = seat < 0 and arrange == null and fight == null and not (practice and _target.visible
		and _target.position.distance_to(_ring.position) < 0.1)
	_arrange_button.visible = area.furnishings != null and arrange == null and dialog == null and bag == null \
		and map == null and spells == null and lesson == null and planting == null
	var door := nearby_door()
	var person := nearby_npc()
	_hint.visible = dialog == null and bag == null and map == null and spells == null and lesson == null \
		and planting == null and fishing == null and practice == null and fight == null
	if arrange:
		_hint.text = "R: turn   X: put away   Esc: let go" if not holding.is_empty() else "Click: pick up   F: done"
	elif not person.is_empty():
		_hint.text = "E: talk to " + person.name
	elif seat >= 0:
		_hint.text = "E: stand up"
	elif not door.is_empty():
		_hint.text = "E: " + door.label
	elif nearby_plot() >= 0:
		_hint.text = "E: grow" if area.furnishings.pieces()[nearby_plot()].has("crop") else "E: plant a seed"
	elif nearby_spot() >= 0:
		_hint.text = "E: fish here — " + String(area.spots[nearby_spot()].name)
	elif in_yard():
		_hint.text = "E: practise spells"
	elif nearby_mumble():
		var called: String = Battle.data().mumbles[Mumble.Kind.find_key(nearby_mumble().kind).to_lower()].name
		_hint.text = "E: fight the " + called if Battle.ready_with(inventory.spells) \
			else "A %s. Fighting it takes a Strike spell: see Ivy at the barracks" % called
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
	if arrange:  # on the middle of the room, or round the player in the yard
		var middle := Vector2.ZERO if area_name == "home" else Vector2(player.position.x, player.position.z)
		goal = Vector3(middle.x + _pan.x, area.floor_y(area.level) + 0.3, middle.y + _pan.y)
	elif dialog and book == null and area_name in OPEN_AIR:  # on whoever is speaking, above the talk screen
		goal = _listener.character.position + Vector3(0, 0.15, 0)
	elif fishing:  # out over the water, where the float is
		goal = player.position + Vector3(sin(player.rotation.y), 0, cos(player.rotation.y)) * FISHING_VIEW.ahead \
			+ Vector3(0, -0.2, 0)
	elif practice:  # between the player and the dummy, above the panel
		goal = player.position.lerp(_on_floor(DUMMY), 0.5) + Vector3(0, PRACTICE_VIEW.aim, 0)
	elif fight:  # between the player and the Mumble, above the card
		goal = player.position.lerp(_foe.position, 0.5) + Vector3(0, FIGHT_VIEW.aim * _distance, 0)
	_look_at = _look_at.lerp(goal, 1.0 - exp(-6.0 * delta))
	var wanted := area.sight_pitch(_look_at, player.position + Vector3(0, 0.35, 0), _yaw, _pitch, _zoom) - _pitch
	_lift = lerpf(_lift, wanted, 1.0 - exp(-5.0 * delta))
	var back := Vector3(sin(_yaw) * cos(_pitch + _lift), sin(_pitch + _lift), cos(_yaw) * cos(_pitch + _lift))
	_camera.look_at_from_position(_look_at + back * _zoom, _look_at)
	area.clear_view(_look_at, _camera.position)
	_draw_casting()
	_hint.visible = _hint.visible and not casting.showing()
	_draw_plot_tag()


## How high above the player's feet the camera aims. An area that aims high, to take in its roofs, comes
## down as the camera zooms in, so the player keeps their place in the picture.
func _aim_height() -> float:
	var near := minf(0.6, area.look_height)
	return clampf(area.look_height * _zoom / area.start_view.z, near, area.look_height)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_Q:
		if event.echo:
			return
		if event.pressed:
			start_casting(character_at(get_viewport().get_mouse_position()))
		else:
			casting.release()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			use()
		elif event.physical_keycode == KEY_F:
			if arrange:
				stop_arranging()
			else:
				start_arranging()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw = clampf(wrapf(_yaw - event.relative.x * 0.005, -PI, PI), area.yaw_limits.x, area.yaw_limits.y)
		_pitch = clampf(_pitch + event.relative.y * 0.004, 0.25, 1.2)
	elif event is InputEventMouseMotion and arrange and not holding.is_empty():
		var point: Variant = Plane(Vector3.UP, area.floor_y(area.level)).intersects_ray(_camera.project_ray_origin(event.position),
			_camera.project_ray_normal(event.position))
		if point != null:
			move_held(Vector2(point.x, point.z) + _grab)
	elif event is InputEventMouseButton and arrange and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_at = event.position
		else:
			if event.position.distance_to(_pressed_at) < 8.0:  # not a drag that turned the view
				click_floor(event.position)
			_pressed_at = Vector2.INF
	elif event is InputEventMouseButton and arrange and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		turn_held()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(4.0, _distance - 0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(20.0, _distance + 0.6)
