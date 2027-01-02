## The furniture standing in the player's home or yard, as their save says: the models, what walks
## round them, the seats and lamps they bring, and where a piece may go. A piece faces +z when unturned,
## and `turn` is in degrees about the upright. Paving and plots are tiles: they keep to a grid.
class_name Furnishings
extends Node3D

const MODELS := ["res://assets/furniture/furniture.glb", "res://assets/furniture/outdoor.glb"]
const ROOMS := ["home", "yard"]
const GAP := 0.08        # left between pieces put down by voice
const DOORWAY := 0.45    # kept clear round a door and where the player arrives
const SPILL := 0.06      # how far a footprint may reach past the walls: a bed stands right against one
## The Mobile renderer lights one mesh with 8 lamps at most. The room is one mesh; the island is cut
## into squares, each lit only by the lamps near it, so the yard can hold more.
const MAX_LAMPS := {"home": 8, "yard": 16}
## The island's own path: its painting runs on from square to square, and kerb stones line its long sides.
const PAVING := "cobbles"
const PAINTING := 2.4    # metres one painting of it covers
const KERB := 0.465      # from a square's middle to its kerb
const TUFT := 0.392      # and to the grass round a field of plots
## The walls a piece can be said to be against, and the other places in a room worth naming.
const WALLS := ["left wall", "right wall", "back wall", "window", "house", "front door", "back of the house"]
const RELATIONS := ["next to", "left of", "right of", "in front of", "behind", "under", "in the middle of"]

var area: Area
var room := ""
var inventory: Inventory
var held := -1  # the index of the piece picked up and not yet put down: it is hidden and in no one's way
var _nodes: Array[Node3D] = []
var _edging: Array[Node3D] = []  # kerb stones and tufts of grass, which belong to no one piece
var _own: Array[Dictionary] = []  # each floor's own rects and seats, without any furniture
var _lamps := 0         # how many lamps are the area's own
var _buildings: Array[Dictionary]  # the area's own, that can hide the player
static var _models: Array[Node] = []


func _init(in_area: Area, room_name: String, with_inventory: Inventory) -> void:
	area = in_area
	room = room_name
	inventory = with_inventory


func _ready() -> void:
	var level := area.level
	for n in maxi(1, area.floors.size()):
		area.set_level(n)
		_own.append({"rects": area.rects.duplicate(), "seats": area.seats.duplicate()})
	area.set_level(level)
	_lamps = area.daylight.lamps.size()
	_buildings = area.buildings.duplicate()
	if area.house != Houses.FIRST and room == "yard":  # indoors, moving has stored everything already
		_store_what_the_house_covers()
	refresh()


## A bigger house can take ground that something stood on: what stands there goes into storage. Paving
## stays under it, and so does a planted plot.
func _store_what_the_house_covers() -> void:
	var list := pieces()
	for i in range(list.size() - 1, -1, -1):
		if Furniture.shape(list[i].id).flat:
			continue
		var taken := corners(footprint(list[i].id, Vector2(list[i].x, list[i].z), list[i].turn), SPILL)
		if area.rects.any(func(rect: Array) -> bool: return rect.size() == 4 and _overlap(taken, _rect_corners(rect))):
			inventory.put_away(room, i)


static func _rect_corners(rect: Array) -> PackedVector2Array:
	return PackedVector2Array([Vector2(rect[0], rect[2]), Vector2(rect[1], rect[2]), Vector2(rect[1], rect[3]),
		Vector2(rect[0], rect[3])])


## What stands here: the save's own list, [{"id", "x", "z", "turn"}].
func pieces() -> Array:
	return inventory.rooms.get(room, [])


## A new node of a piece's model, standing at the middle of nowhere.
static func model(id: String) -> Node3D:
	if _models.is_empty():
		for path: String in MODELS:
			_models.append((load(path) as PackedScene).instantiate())
		for models in _models:
			var paving := models.get_node_or_null(PAVING) as MeshInstance3D
			if paving:  # painted by where a square stands, not the same picture on each one
				var painting := paving.mesh.surface_get_material(0) as BaseMaterial3D
				painting.uv1_triplanar = true
				painting.uv1_world_triplanar = true
				painting.uv1_scale = Vector3.ONE / PAINTING
	var found: Node = null
	for models in _models:
		if found == null:
			found = models.get_node_or_null(id)
	var piece := found.duplicate() as Node3D
	piece.transform = Transform3D.IDENTITY
	return piece


## Puts everything where the list says, after it has changed.
func refresh() -> void:
	for node: Node3D in _nodes + _edging:
		remove_child(node)
		node.queue_free()
	_nodes.clear()
	_edging.clear()
	area.taken.clear()
	area.buildings = _buildings.duplicate()
	area.daylight.keep_lamps(_lamps)
	var level := area.level
	var list := pieces()
	for n in _own.size():
		area.set_level(n)
		area.rects = _own[n].rects.duplicate()
		area.seats = _own[n].seats.duplicate()
	for i in list.size():
		var piece: Dictionary = list[i]
		area.set_level(mini(int(piece.get("floor", 0)), _own.size() - 1))
		var shape := Furniture.shape(piece.id)
		var at := Vector2(piece.x, piece.z)
		var turn := deg_to_rad(piece.turn)
		var node := model(piece.id)
		node.name = "piece%d" % i
		node.position = Vector3(at.x, area.floor_height(at), at.y)
		node.rotation.y = turn
		var plant := Farm.on_plot(piece)
		if plant:
			plant.rotation.y = -turn  # its sign faces the same way on every plot
			node.add_child(plant)
		add_child(node)
		_nodes.append(node)
		if i == held:
			continue
		if shape.has("view"):  # a tree or a tall lamp: cut from the picture when it is in the way
			var view: Array = shape.view
			var meshes := node.find_children("*", "MeshInstance3D", true, false)
			if node is MeshInstance3D:
				meshes.append(node)
			area.buildings.append({"frame": node.transform, "edges": false, "cut": false, "piece": true,
				"boxes": [AABB(Vector3(view[0], view[4], view[2]), Vector3(view[1] - view[0], view[5] - view[4], view[3] - view[2]))],
				"meshes": meshes})
		area.add_piece(shape, at, turn, node.position.y)
		for lamp: Array in shape.lamps:
			if area.daylight.lamps.size() >= MAX_LAMPS[room]:
				break
			var spot := Vector2(lamp[0], lamp[2]).rotated(-turn) + at
			area.daylight.add_lamp(Vector3(spot.x, lamp[1] + node.position.y, spot.y), Color(lamp[3]), 3.0,
				lamp[4], lamp[5])
	area.set_level(level)
	area.daylight.shine()
	show_floors()
	_lay_edging()


## Puts out of the picture what stands on a floor that is.
func show_floors() -> void:
	var list := pieces()
	for i in _nodes.size():
		_nodes[i].visible = i != held and not area.hidden(int(list[i].get("floor", 0)))


## Whether a piece stands on the floor the player is on.
func _here(piece: Dictionary) -> bool:
	return int(piece.get("floor", 0)) == area.level


## Along the sides of squares that have no square beside them: a kerb stone by a path, where that side is
## three or more long (so none lies across a path's end), and a few tufts of grass round a plot.
func _lay_edging() -> void:
	var cell := float(Furniture.data().cell)
	var list := pieces()
	var squares := {}  # square -> the tile on it
	var rounds: Array[Vector2] = []
	for i in list.size():
		if i == held:
			continue
		var at := Vector2(list[i].x, list[i].z)
		if Furniture.is_tile(list[i].id):
			squares[Vector2i((at / cell).floor())] = list[i].id
		elif list[i].id == "round_paving":
			rounds.append(at)
	for square: Vector2i in squares:
		var path: bool = squares[square] == PAVING
		if not path and not Furniture.is_plot(squares[square]):
			continue
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if squares.has(square + side):
				continue
			var at := (Vector2(square) + Vector2(0.5, 0.5)) * cell + Vector2(side) * (KERB if path else TUFT)
			if path and (_long(squares, square, side) < 3 or _on_round_paving(rounds, at)):
				continue
			var node := model("kerb" if path else "tuft")
			node.name = "%s%d" % ["kerb" if path else "tuft", _edging.size()]
			node.position = Vector3(at.x, area.floor_height(at), at.y)
			node.rotation.y = -Vector2(side).angle()  # its own +x points away from the square
			add_child(node)
			_edging.append(node)


## How many squares of path lie in a row along one side, this one among them.
static func _long(squares: Dictionary, square: Vector2i, side: Vector2i) -> int:
	var count := 1
	for way: Vector2i in [Vector2i(side.y, side.x), -Vector2i(side.y, side.x)]:
		var next := square + way
		while squares.get(next) == PAVING and not squares.has(next + side):
			count += 1
			next += way
	return count


static func _on_round_paving(rounds: Array[Vector2], at: Vector2) -> bool:
	var reach: float = Furniture.shape("round_paving").size[0] / 2.0 + 0.1
	return rounds.any(func(middle: Vector2) -> bool: return middle.distance_to(at) < reach)


## The floor a piece takes standing at `at`: {"centre": Vector2, "half": Vector2, "turn": radians}.
static func footprint(id: String, at: Vector2, turn: float) -> Dictionary:
	var shape := Furniture.shape(id)
	var radians := deg_to_rad(turn)
	return {"centre": at + Vector2(shape.centre[0], shape.centre[1]).rotated(-radians),
		"half": Vector2(shape.size[0], shape.size[1]) / 2.0, "turn": radians}


static func corners(box: Dictionary, shrink := 0.0) -> PackedVector2Array:
	var half: Vector2 = (box.half - Vector2(shrink, shrink)).max(Vector2.ZERO)
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(box.centre + (corner * half).rotated(-box.turn))
	return out


## Where a tile goes when it is carried to `at`: the middle of that square of the grid.
static func snap(id: String, at: Vector2) -> Vector2:
	if not Furniture.is_tile(id):
		return at
	var cell := float(Furniture.data().cell)
	return (at / cell).floor() * cell + Vector2(cell, cell) / 2.0


## Whether a piece can stand there: in the room, out of the doorways and, unless it lies flat, on no
## other piece, tree or wall. A tile keeps off walls and other tiles, and nothing stands on a plot.
## `ignore` is the index of the piece being moved.
func fits(id: String, at: Vector2, turn: float, ignore := -1) -> bool:
	var box := footprint(id, at, turn)
	var shape := corners(box, SPILL)
	var bounds: Array = area.furnish_room if area.furnish_room else area.room
	for corner in shape:
		if corner.x < bounds[0] or corner.x > bounds[1] or corner.y < bounds[2] or corner.y > bounds[3]:
			return false
		if not area.rim.is_empty() and not Geometry2D.is_point_in_polygon(corner, area.rim):
			return false
	var flat: bool = Furniture.shape(id).flat
	var tile := Furniture.is_tile(id)
	var list := pieces()
	for i in list.size():
		var piece: Dictionary = list[i]
		if i == ignore or i == held or not _here(piece):
			continue
		if tile and Furniture.is_tile(piece.id):
			if Vector2(piece.x, piece.z).distance_to(at) < float(Furniture.data().cell) / 2.0:
				return false
		elif (Furniture.is_plot(piece.id) and not flat) or (Furniture.is_plot(id) and not Furniture.shape(piece.id).flat):
			if _overlap(shape, corners(footprint(piece.id, Vector2(piece.x, piece.z), piece.turn), SPILL)):
				return false
	if flat and not tile:
		return true
	if not flat:
		for door: Dictionary in area.doors:
			for clear: Vector2 in [door.at, door.at.move_toward(Vector2.ZERO, 0.7)]:
				if _near(box, clear, DOORWAY):
					return false
	for stair: Dictionary in area.stairs:
		if area.level in [int(stair.to), int(stair.to) - 1] and _overlap(shape, _rect_corners(stair.rect)):
			return false
	for rect: Array in _own[area.level].rects:
		var turned: float = rect[6] if rect.size() > 4 else 0.0
		var about := Vector2(rect[4], rect[5]) if rect.size() > 4 else Vector2.ZERO
		var other := {"centre": about + Vector2((rect[0] + rect[1]) / 2.0, (rect[2] + rect[3]) / 2.0).rotated(-turned),
			"half": Vector2(rect[1] - rect[0], rect[3] - rect[2]) / 2.0, "turn": turned}
		if _overlap(shape, corners(other)):
			return false
	for circle: Array in area.circles:
		if _near(box, Vector2(circle[0], circle[1]), circle[2] - SPILL):
			return false
	for i in list.size():
		var piece: Dictionary = list[i]
		if flat or i == ignore or i == held or not _here(piece) or Furniture.shape(piece.id).flat:
			continue
		if _overlap(shape, corners(footprint(piece.id, Vector2(piece.x, piece.z), piece.turn), 0.02)):
			return false
	return true


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polygons(a, b).is_empty() or Geometry2D.is_point_in_polygon(a[0], b) \
		or Geometry2D.is_point_in_polygon(b[0], a)


## Whether a circle touches a footprint.
static func _near(box: Dictionary, point: Vector2, radius: float) -> bool:
	var own: Vector2 = (point - box.centre).rotated(box.turn)
	return own.distance_to(own.clamp(-box.half, box.half)) < radius


## The piece under a point on the floor, a standing one before a rug, or -1.
func piece_at(point: Vector2) -> int:
	var found := -1
	var list := pieces()
	for i in list.size():
		var piece: Dictionary = list[i]
		if not _here(piece) or not _near(footprint(piece.id, Vector2(piece.x, piece.z), piece.turn), point, 0.05):
			continue
		if not Furniture.shape(piece.id).flat:
			return i
		found = i
	return found


## The piece the eye looks at from `from` towards `way`: the nearest standing one the line meets, or
## else what lies under the point it reaches on the floor. -1 for none.
func piece_hit(from: Vector3, way: Vector3) -> int:
	var best := -1
	var reach := INF
	for i in _nodes.size():
		if i == held or not _here(pieces()[i]) or Furniture.shape(pieces()[i].id).flat:
			continue
		var own: Transform3D = _nodes[i].transform.affine_inverse()
		for mesh: MeshInstance3D in [_nodes[i]] + _nodes[i].find_children("*", "MeshInstance3D", true, false):
			var hit: Variant = mesh.get_aabb().intersects_ray(own * from, own.basis * way)
			if hit != null and (_nodes[i].transform * (hit as Vector3)).distance_to(from) < reach:
				reach = (_nodes[i].transform * (hit as Vector3)).distance_to(from)
				best = i
	if best >= 0:
		return best
	var floor_point: Variant = Plane(Vector3.UP, area.floor_y(area.level)).intersects_ray(from, way)
	return -1 if floor_point == null else piece_at(Vector2(floor_point.x, floor_point.z))


## The index of the piece of this kind nearest `to`, or -1.
func nearest(id: String, to: Vector2) -> int:
	var best := -1
	var list := pieces()
	for i in list.size():
		if list[i].id == id and _here(list[i]) and (best < 0 or Vector2(list[i].x, list[i].z).distance_to(to) < Vector2(list[best].x, list[best].z).distance_to(to)):
			best = i
	return best


## The places worth naming here, with those the house puts elsewhere.
func _marks() -> Dictionary:
	return (Furniture.data().marks[room] as Dictionary).merged(area.marks, true)


## Where to put a piece that is asked for, say, "next to the window". `target` is one of the room's
## marks or the name of a piece in it; `right` is the screen's right on the floor, as the player sees
## it. {"x", "z", "turn"}, or {"error": why not}.
func spot_for(id: String, relation: String, target: String, right: Vector2, ignore := -1) -> Dictionary:
	right = right.snapped(Vector2.ONE)
	if right.length() != 1.0:
		right = Vector2.RIGHT
	var shape := Furniture.shape(id)
	var half := Vector2(shape.size[0], shape.size[1]) / 2.0
	var centre := Vector2(shape.centre[0], shape.centre[1])
	var wanted := target.to_lower().strip_edges().trim_prefix("the ")
	var marks := _marks()
	if wanted in ["room", "yard", "garden", "house"] and (relation == "in the middle of" or not marks.has(wanted)):
		wanted = "middle"
	var anchor: Vector2
	var facing := 0.0  # which way the target faces, in degrees
	var reach := {}    # the target's footprint, when it is a piece
	var wall := false
	if marks.has(wanted):
		anchor = Vector2(marks[wanted].at[0], marks[wanted].at[1])
		facing = marks[wanted].facing
		wall = wanted in WALLS
	else:
		var names := pieces().filter(_here).map(func(p: Dictionary) -> String: return p.id)
		var other := Furniture.find(wanted, names)
		var index := nearest(other, Vector2.ZERO) if other != "" else -1
		if index < 0 or index == ignore:
			return {"error": "there is no %s here" % wanted, "places": marks.keys()}
		var piece: Dictionary = pieces()[index]
		reach = footprint(piece.id, Vector2(piece.x, piece.z), piece.turn)
		anchor = reach.centre
		facing = piece.turn
	var forward := Vector2.DOWN.rotated(-deg_to_rad(facing))
	var turn := facing
	var tries: Array = []  # [where the piece's footprint would be centred, the way to search on]
	var flat_under: bool = relation == "under" and shape.flat
	if relation == "under" and not shape.flat and not wall:
		return {"error": "only a rug can go under something"}
	if flat_under:
		tries = [[anchor, forward]]
	elif relation == "in the middle of" or wanted == "middle":
		tries = [[anchor, forward]]
	elif wall:
		var base := anchor + forward * (half.y + 0.02)
		var along := Vector2(absf(forward.y), absf(forward.x))  # the wall's own direction
		if along.dot(right) < 0:
			along = -along
		if relation in ["left of", "right of"]:
			var sign := -1.0 if relation == "left of" else 1.0
			tries = [[base + along * sign * (half.x + 0.7), along * sign]]
		else:
			tries = [[base, forward]]
	else:
		var sides := {"left of": [-right], "right of": [right], "in front of": [forward], "behind": [-forward],
			"next to": [right, -right, forward], "under": [forward]}
		for way: Vector2 in sides.get(relation, sides["next to"]):
			if relation == "in front of":
				turn = facing + 180.0  # it faces what it stands before
			var away := _extent(reach, way) + _extent(footprint(id, Vector2.ZERO, turn), way) + GAP if not reach.is_empty() \
				else half.y + 0.1
			tries.append([anchor + way * away, way])
	if Furniture.is_tile(id):
		turn = snappedf(turn, 90.0)
	for angle: float in [turn, turn + 90.0, turn - 90.0, turn + 180.0]:
		var offset := centre.rotated(-deg_to_rad(angle))
		for attempt: Array in tries:
			var base: Vector2 = attempt[0]
			var onward: Vector2 = attempt[1]
			var side := Vector2(-onward.y, onward.x)
			var steps := 4 if not wall and not reach.is_empty() else 12
			var best := {}
			var cost := INF
			for step in steps:
				for aside in range(-12, 13):
					var here := base + onward * step * 0.12 + side * aside * 0.12
					var at := snap(id, here - offset)
					var price := step * 0.12 + absf(aside * 0.12) * 1.1
					if price < cost and fits(id, at, angle, ignore):
						cost = price
						best = {"x": at.x, "z": at.y, "turn": angle}
			if not best.is_empty():
				return best
		if wall:
			break  # against a wall it keeps its back to it
	return {"error": "there is no room for it there"}


## How far a footprint reaches from its middle towards `way`.
static func _extent(box: Dictionary, way: Vector2) -> float:
	var own: Vector2 = way.rotated(box.turn).abs()
	return own.x * box.half.x + own.y * box.half.y


## Where a piece stands, in words: against a wall, near a window or a door, next to another.
func where(index: int) -> String:
	var piece: Dictionary = pieces()[index]
	var box := footprint(piece.id, Vector2(piece.x, piece.z), piece.turn)
	var said: Array[String] = []
	var marks := _marks()
	for mark: String in marks:
		var at := Vector2(marks[mark].at[0], marks[mark].at[1])
		if mark == "middle":
			if box.centre.distance_to(at) < 1.2:
				said.append("in the middle")
		elif mark in ["left wall", "right wall", "back wall"]:
			var forward := Vector2.DOWN.rotated(-deg_to_rad(marks[mark].facing))
			if (box.centre - at).dot(forward) - _extent(box, forward) < 0.3:
				said.append("against the " + mark)
		elif _near(box, at, 1.0):
			said.append("near the " + mark)
	var list := pieces()
	var closest := ""
	var gap := 0.35
	for i in list.size():
		if i == index or Furniture.shape(list[i].id).flat:
			continue
		var other := footprint(list[i].id, Vector2(list[i].x, list[i].z), list[i].turn)
		var away: Vector2 = (other.centre - box.centre).normalized()
		var space: float = box.centre.distance_to(other.centre) - _extent(box, away) - _extent(other, away)
		if space < gap:
			gap = space
			closest = Furniture.name_of(list[i].id)
	if closest != "":
		said.append("next to the " + closest)
	return ", ".join(said) if not said.is_empty() else "out on its own"


## What the helper on the phone is told of this room.
func describe() -> String:
	var here: Array[String] = []
	var list := pieces()
	for i in list.size():
		here.append("%s (%s)" % [Furniture.name_of(list[i].id), where(i)])
	var stored: Array[String] = []
	for id: String in inventory.ids("furniture"):
		stored.append("%d %s" % [inventory.how_many(id), Furniture.name_of(id)])
	return "The player is arranging %s. Standing there now: %s. In storage: %s. Places you can name: %s." % [
		"the room inside their house" if room == "home" else "the yard outside their house",
		"; ".join(here) if not here.is_empty() else "nothing",
		", ".join(stored) if not stored.is_empty() else "nothing", ", ".join(_marks().keys())]


## The plot nearest `to` within `reach`, or -1: a planted one, an empty one, or either.
func plot_near(to: Vector2, reach: float, planted: Variant = null) -> int:
	var best := -1
	var list := pieces()
	for i in list.size():
		if not Farm.can_hold(list[i].id) or (planted != null and list[i].has("crop") != planted):
			continue
		var away := Vector2(list[i].x, list[i].z).distance_to(to)
		if away < reach:
			reach = away
			best = i
	return best
