## A place the player can walk in. Subclasses build the scenery and fill in these.
class_name Area
extends Node3D

const NIGHT_SKY := Color("26306b")  # what windows show after dark
const MAX_STEP := 0.25  # the highest floor to step up on to: kerbs and doorsteps, not bench seats
const FOOT := 0.08      # how far the feet reach from the middle of a character

var circles: Array = []  # [x, z, radius]
var rects: Array = []    # [x0, x1, z0, z1]
var room: Array = [0, 0, 0, 0]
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


## How high the floor is under a character's feet at `p`, so they step up rather than sink into it.
func floor_height(p: Vector2) -> float:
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
