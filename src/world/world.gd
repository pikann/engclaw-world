## The game: the player, the follow camera, and moving between areas.
## WASD or arrows walk, Shift runs, E uses a door or a seat, drag turns, wheel zooms, Tab shows it all.
extends Node3D

var _areas := {"town": TownArea, "cafe": CafeArea}
const WALK := 1.5
const RUN := 2.8
const SEAT_REACH := 0.8
const DOOR_REACH := 0.9
const TALK_REACH := 1.8
const MENU := {"items": [{"name": "espresso", "price": 12}, {"name": "cappuccino", "price": 18},
	{"name": "matcha latte", "price": 20}, {"name": "croissant", "price": 15}]}

var area: Area
var area_name := ""
var player: Character
var seat := -1
var dialog: Dialog  # set while the player is talking with someone
var api: LocalApi
var _stood_at := Vector3.ZERO
var _ring := MeshInstance3D.new()
var _camera := Camera3D.new()
var _hint := Label.new()
var _yaw := 0.42
var _pitch := 0.6
var _distance := 9.0
var _overview := false
var _look_at := Vector3.ZERO


func _ready() -> void:
	player = Character.make(Character.PLAYER)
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
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_outline_color", Color("1b1830"))
	_hint.add_theme_constant_override("outline_size", 8)
	var layer := CanvasLayer.new()
	layer.add_child(_hint)
	add_child(layer)
	api = Connection.open(self)
	go_to("town")


## Switches area, putting the player at `at` (or the area's own start).
func go_to(name: String, at: Variant = null, facing := PI) -> void:
	_end_talk()
	if area:
		remove_child(area)
		area.queue_free()
	area_name = name
	area = _areas[name].new()
	add_child(area)
	seat = -1
	var spot: Vector2 = area.spawn if at == null else at
	player.position = Vector3(spot.x, 0, spot.y)
	player.rotation.y = facing
	player.play("Idle", 0.0)
	_yaw = area.start_view.x
	_pitch = area.start_view.y
	_distance = area.start_view.z
	_look_at = player.position + Vector3(0, area.look_height, 0)


## One frame of movement. `wish` is a direction on the ground, in world space.
func walk(wish: Vector2, running: bool, delta: float) -> void:
	if wish == Vector2.ZERO:
		if seat < 0:
			player.play("Idle")
		return
	if seat >= 0:
		_stand_up()
	wish = wish.normalized()
	var p := area.pushed_out(Vector2(player.position.x, player.position.z) + wish * (RUN if running else WALK) * delta)
	player.position = Vector3(p.x, 0, p.y)
	player.rotation.y = lerp_angle(player.rotation.y, atan2(wish.x, wish.y), 1.0 - exp(-14.0 * delta))
	player.play("Run" if running else "Walk")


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


## The character within reach, or {}.
func nearby_npc() -> Dictionary:
	for person in area.people:
		if seat < 0 and Vector2(player.position.x, player.position.z).distance_to(person.at) < TALK_REACH:
			return person
	return {}


func talk_to(person: Dictionary) -> void:
	var npc := Npc.load_file(person.file)
	npc.handlers["get_menu"] = func(_arguments: Dictionary) -> Dictionary: return MENU
	var away: Vector2 = person.at - Vector2(player.position.x, player.position.z)
	player.rotation.y = atan2(away.x, away.y)
	player.play("Idle")
	dialog = Dialog.new(Conversation.new(api, npc))
	dialog.closed.connect(_end_talk)
	add_child(dialog)


func _end_talk() -> void:
	if dialog == null:
		return
	dialog.conversation.leave()
	remove_child(dialog)
	dialog.queue_free()
	dialog = null


## The E key: talk, stand up, use a door, or sit down.
func use() -> void:
	if dialog:
		return
	if not nearby_npc().is_empty():
		talk_to(nearby_npc())
		return
	if seat >= 0:
		_stand_up()
		return
	var door := nearby_door()
	if not door.is_empty():
		go_to(door.to, door.spawn, door.facing)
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
	if dialog == null:  # the player stands still while talking
		walk(Vector2(x, z).rotated(-_yaw), _key(KEY_SHIFT), delta)  # relative to the camera
	_ring.position = Vector3(player.position.x, 0.015, player.position.z)
	_ring.visible = seat < 0
	var door := nearby_door()
	var person := nearby_npc()
	_hint.visible = dialog == null
	if not person.is_empty():
		_hint.text = "E: talk to " + person.name
	elif seat >= 0:
		_hint.text = "E: stand up"
	elif not door.is_empty():
		_hint.text = "E: " + door.label
	elif nearby_seat() >= 0:
		_hint.text = "E: sit down"
	else:
		_hint.text = "WASD: walk   Shift: run   drag: turn   scroll: zoom   Tab: whole area"
	var goal := area.overview_centre if _overview else player.position + Vector3(0, area.look_height, 0)
	_look_at = _look_at.lerp(goal, 1.0 - exp(-6.0 * delta))
	var back := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.look_at_from_position(_look_at + back * (area.overview_distance if _overview else _distance), _look_at)
	area.clear_view(_look_at, _look_at if _overview else _camera.position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			use()
		elif event.physical_keycode == KEY_TAB:
			_overview = not _overview
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw = clampf(wrapf(_yaw - event.relative.x * 0.005, -PI, PI), area.yaw_limits.x, area.yaw_limits.y)
		_pitch = clampf(_pitch + event.relative.y * 0.004, 0.25, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(4.0, _distance - 0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(20.0, _distance + 0.6)
