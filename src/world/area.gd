## A place the player can walk in. Subclasses build the scenery and fill in these.
class_name Area
extends Node3D

const NIGHT_SKY := Color("26306b")  # what windows show after dark
const MAX_STEP := 0.25  # the highest floor to step up on to: kerbs and doorsteps, not bench seats
const FOOT := 0.08      # how far the feet reach from the middle of a character

var circles: Array = []  # [x, z, radius]
var rects: Array = []    # [x0, x1, z0, z1]
var room: Array = [0, 0, 0, 0]
var furnish_room: Array = []  # where furniture may stand, if that is less than where one can walk
var house := Houses.FIRST  # which house the player has, for their home and its yard
var island := 0  # how many times the home island has been widened
var marks := {}            # the places in it worth naming that are not where data/furniture.json says
## In a house with floors above the ground one. `rects`, `circles`, `seats`, `room` and `furnish_room`
## are those of the floor the player is on, `level`; `floors` keeps the others', at their number.
var level := 0
var floors: Array[Dictionary] = []  # {"y", "covers", and the five above}; empty where there is one floor
## The flights of stairs, each to floor "to" from the one below: {"rect": [x0, x1, z0, z1], "along": "x"
## or "z", "ends": where along that it begins and ends, "ys": the heights there, "to"}. A curved flight
## has "arc" for "along" and "ends": [x, z, inner radius, outer radius, from, to], its middle and the
## degrees round it (from +x towards +z) where it begins and ends; "rect" is then only what it covers.
var stairs: Array = []
var _storeys := {}  # floor -> the node of its model, above the ground one
var rim := PackedVector2Array()  # the edge of ground that is not a rectangle, if the area has one
var holes: Array = []  # PackedVector2Arrays round places nobody can go, such as a stream
var seats: Array = []    # [x, z, facing, height]
var posts: Array[Vector3] = []  # (x, z, room) of lamps and trees, that can stand in the way of a talk
var daylight: Daylight   # set by the areas that furniture can stand in
var furnishings: Furnishings  # the player's furniture, at home and in the yard
var taken := {}          # seat index -> true
## {"at": Vector2, "to": area name, "spawn": Vector2, "facing": float, "label": String}
var doors: Array[Dictionary] = []
## {"at": Vector2, "name": String, "file": path to the character's data, "character": Character}
var people: Array[Dictionary] = []
var spawn := Vector2.ZERO
var walker := Vector3.ZERO  # where the player stands, for an area with one floor over another
var yaw_limits := Vector2(-PI, PI)
var start_view := Vector3(0.42, 0.6, 9.0)  # the camera's turn, tilt and distance on arriving
var look_height := 0.6  # how far above the player's feet the camera aims on arriving
## {"frame": Transform3D, "boxes": Array of AABB in that frame, "meshes": Array of MeshInstance3D (all but the base),
## "edges": whether it is also cut down for standing at the side of the picture, "cut": bool, "piece"
## for one the player can move, and "near" for one that also goes when the camera is that close to it}
var buildings: Array[Dictionary] = []
var keep_pieces := false  # while arranging, the pieces are all shown
var _floors: Array = []  # [Rect2 on the ground, Transform3D of the mesh, its inverse, TriangleMesh]


func pushed_out(p: Vector2) -> Vector2:
	return Walking.pushed_out(p, circles, rects, room, rim, holes)


## Takes what can be stood on from a scenery model: every low surface in it but the plants.
func add_floors(model: Node) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var frame := mesh.global_transform
		var box := frame * mesh.get_aabb()
		if box.position.y >= MAX_STEP or box.end.y <= 0.0 or _is_plant(mesh.mesh):
			continue
		var ground := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		_floors.append([ground, frame, frame.affine_inverse(), mesh.mesh.generate_triangle_mesh()])


## Takes a house's upper floors from its layout and its model: the ground floor is as already set.
func add_storeys(model: Node, layout: Dictionary) -> void:
	if not layout.has("floors"):
		return
	stairs = layout.stairs
	floors = [{"y": 0.0, "covers": false}]
	for above: Dictionary in layout.floors:
		floors.append(above.duplicate(true))
		_storeys[floors.size() - 1] = model.find_child("storey_%d" % (floors.size() - 1), true, false)


## Goes to floor `to`: what blocks, what can be sat on and how far one can walk are then that floor's.
func set_level(to: int) -> void:
	if to == level or floors.is_empty():
		return
	for key: String in ["rects", "circles", "seats", "room", "furnish_room"]:
		floors[level][key] = get(key)
		set(key, floors[to].get(key, []))
	level = to
	taken.clear()
	_show_storeys()


## A floor that covers the one below is taken off while the player is under it.
func _show_storeys() -> void:
	for n: int in _storeys:
		if _storeys[n]:
			_storeys[n].visible = not floors[n].get("covers", true) or level >= n


## Whether the floor `n` is out of the picture.
func hidden(n: int) -> bool:
	return n > level and not floors.is_empty() and floors[n].get("covers", true)


## How high floor `n` is.
func floor_y(n: int) -> float:
	return 0.0 if floors.is_empty() else float(floors[n].y)


## The flight of stairs under `p` that leads from or to this floor, or {}.
func stair_at(p: Vector2) -> Dictionary:
	for stair: Dictionary in stairs:
		if (level == int(stair.to) or level == int(stair.to) - 1) and _on_stair(stair, p):
			return stair
	return {}


static func _on_stair(stair: Dictionary, p: Vector2) -> bool:
	if not stair.has("arc"):
		var rect: Array = stair.rect
		return p.x >= rect[0] and p.x <= rect[1] and p.y >= rect[2] and p.y <= rect[3]
	var arc: Array = stair.arc
	var out := p.distance_to(Vector2(arc[0], arc[1]))
	var t := _round_arc(arc, p)
	return out >= arc[2] and out <= arc[3] and t >= 0.0 and t <= 1.0


## How far round a curved flight `p` is: 0 where it begins, 1 where it ends.
static func _round_arc(arc: Array, p: Vector2) -> float:
	var at := rad_to_deg((p - Vector2(arc[0], arc[1])).angle())
	var middle: float = (arc[4] + arc[5]) / 2.0
	return 0.5 + wrapf(at - middle, -180.0, 180.0) / (arc[5] - arc[4])


static func _stair_height(stair: Dictionary, p: Vector2) -> float:
	var t: float = _round_arc(stair.arc, p) if stair.has("arc") \
		else inverse_lerp(stair.ends[0], stair.ends[1], p.x if stair.along == "x" else p.y)
	return lerpf(stair.ys[0], stair.ys[1], clampf(t, 0.0, 1.0))


## Moves the player to the floor above or below once they are more than half way there on the stairs.
func climb(p: Vector2) -> void:
	var stair := stair_at(p)
	if stair.is_empty():
		return
	var to := int(stair.to)
	var was := level
	set_level(to if _stair_height(stair, p) > (floor_y(to - 1) + floor_y(to)) / 2.0 else to - 1)
	if level != was and furnishings:
		furnishings.show_floors()


## How high the floor is under a character's feet at `p`, so they step up rather than sink into it.
func floor_height(p: Vector2) -> float:
	var stair := stair_at(p)
	if not stair.is_empty():
		return _stair_height(stair, p)
	if level > 0:
		return floor_y(level)
	var height := 0.0
	for foot: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var at := p + foot * FOOT
		for mesh: Array in _floors:
			if not mesh[0].has_point(at):
				continue
			var own: Transform3D = mesh[2]
			var hit: Dictionary = mesh[3].intersect_ray(own * Vector3(at.x, MAX_STEP, at.y), own.basis * Vector3.DOWN)
			if not hit.is_empty():
				height = maxf(height, (mesh[1] * hit.position).y)
	return height


static func _is_plant(mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		if material and (material.resource_name.begins_with("leaf") or material.resource_name.begins_with("foliage")):
			return true
	return false


## Takes the things that can stand in the camera's way from a layout: {"at": [x, z], "turn": angle,
## "boxes": [[x0, x1, z0, z1, y0, y1]], "edges": bool}. The part of each to hide is the node `holder` % its
## place in the list.
func add_buildings(model: Node, list: Array, holder: String) -> void:
	for i in list.size():
		var entry: Dictionary = list[i]
		var at: Array = entry.get("at", [0, 0])
		var frame := Transform3D(Basis(Vector3.UP, entry.get("turn", 0.0)), Vector3(at[0], 0, at[1]))
		var boxes: Array = entry.boxes.map(func(b: Array) -> AABB:
			return AABB(Vector3(b[0], b[4], b[2]), Vector3(b[1] - b[0], b[5] - b[4], b[3] - b[2])))
		var meshes := model.find_child(holder % i, true, false).find_children("*", "MeshInstance3D", true, false)
		buildings.append({"frame": frame, "boxes": boxes, "meshes": meshes, "edges": entry.get("edges", true), "cut": false})


## How far under the floor the player may trail while being moved up to it.
var max_sink := INF


## The camera's tilt, for an area whose own ground can stand between it and the player.
func sight_pitch(_look: Vector3, _chest: Vector3, _yaw: float, pitch: float, _far: float) -> float:
	return pitch


## Cuts a building down to its base while it stands between `from` (the player) and `to` (the camera),
## or pokes into the view close to the camera.
func clear_view(from: Vector3, to: Vector3) -> void:
	# the edges of the picture, half way to the player: a house there would fill the side of the screen
	var side := Vector3.UP.cross(to - from).normalized() * from.distance_to(to) * 0.5
	var edges := [to.lerp(from + side, 0.5), to.lerp(from - side, 0.5)]
	for building in buildings:
		var own: Transform3D = building.frame.affine_inverse()  # the building may stand at an angle
		var player := own * from
		var camera := own * to
		var sides: Array = edges.map(func(edge: Vector3) -> Vector3: return own * edge) if building.edges else []
		var hides: bool = not (keep_pieces and building.has("piece")) and building.boxes.any(func(box: AABB) -> bool:
			return box.grow(building.get("near", 0.0)).has_point(camera) or box.intersects_segment(player, camera) != null \
				or sides.any(func(edge: Vector3) -> bool: return box.intersects_segment(camera, edge) != null))
		if hides != building.cut:
			building.cut = hides
			for mesh: MeshInstance3D in building.meshes:
				mesh.visible = not hides


func add_character(character: Character, at: Vector3, facing: float) -> void:
	character.position = at
	character.rotation.y = facing
	add_child(character)


## Puts those who work here at the staff places of the layout, [x, z, facing, tint, height they stand
## on], as their data says. A place nobody works at has one of the crowd, in the place's tint.
func add_staff(area_name: String, places: Array) -> void:
	var working := Npc.working_at(area_name)
	for i in places.size():
		var place: Array = places[i]
		var npc: Npc = working.get(i)
		var character := Character.of(npc.look if npc else _crowd().look.merged({"tint": place[3]}))
		add_character(character, Vector3(place[0], place[4], place[1]), place[2])
		if npc:
			character.ready.connect(character.play.bind(npc.action, 0.0))
			if npc.role != "":  # those with something to say
				_can_talk(npc, character)


## Puts those who stand out in the open at their spots, where they cannot be walked through. Call it
## after the floors are in.
func add_townsfolk(area_name: String) -> void:
	for npc in Npc.standing_in(area_name):
		var at := Vector2(npc.works.spot[0], npc.works.spot[1])
		var character := Character.of(npc.look)
		add_character(character, Vector3(at.x, floor_height(at), at.y), npc.works.spot[2])
		character.ready.connect(character.play.bind(npc.action, 0.0))
		circles.append([at.x, at.y, 0.25])
		if npc.role != "":
			_can_talk(npc, character)


func _can_talk(npc: Npc, character: Character) -> void:
	people.append({"at": Vector2(character.position.x, character.position.z), "name": npc.name,
		"file": npc.file, "character": character})


## Makes a piece of furniture solid and its seats ones to sit on: `shape` as Furniture.shape gives it,
## turned by `turn` at `at`, standing at `height`.
func add_piece(shape: Dictionary, at: Vector2, turn: float, height: float) -> void:
	if not shape.flat:
		var half := Vector2(shape.size[0], shape.size[1]) / 2.0
		var centre := Vector2(shape.centre[0], shape.centre[1])
		rects.append([centre.x - half.x, centre.x + half.x, centre.y - half.y, centre.y + half.y, at.x, at.y, turn])
	for seat: Array in shape.seats:
		var spot := at + Vector2(seat[0], seat[1]).rotated(-turn)
		seats.append([spot.x, spot.y, seat[2] + turn, seat[3] + height])


## A few guests in these seats, so the room does not feel empty.
func add_guests(wanted: Array) -> void:
	var crowd := _crowd()
	for i: int in wanted:
		if i >= seats.size():
			continue
		var tint := Color.from_hsv(fmod(i * float(crowd.tint.hue_step), 1.0), crowd.tint.saturation, 1.0)
		var guest := Character.of(crowd.look.merged({"tint": tint.to_html(false)}))
		add_child(guest)
		guest.sit_on(seats[i])
		taken[i] = true


static func _crowd() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))


## Makes the panes of sky in a room's windows follow the hour.
func darken_windows_at_night(daylight: Daylight, model: Node) -> void:
	daylight.turned.connect(_darken_windows.bind(_windows(model)))


## The panes of sky in the windows, given a material of their own so it can change with the hour.
func _windows(model: Node) -> Array[StandardMaterial3D]:
	var panes: Array[StandardMaterial3D] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if material and material.resource_name == "sky":
				var own: StandardMaterial3D = material.duplicate()
				own.set_meta("by_day", [own.albedo_color, own.emission])
				mesh.set_surface_override_material(i, own)
				panes.append(own)
	return panes


func _darken_windows(dusk: float, panes: Array[StandardMaterial3D]) -> void:
	for pane in panes:
		var by_day: Array = pane.get_meta("by_day")
		pane.albedo_color = by_day[0].lerp(NIGHT_SKY, dusk)
		pane.emission = by_day[1].lerp(NIGHT_SKY, dusk)
