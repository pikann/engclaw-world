## The fishing waterfall: tall cliffs in a horseshoe round a lake, on an island as big as the town square.
## Water falls from the top and from two ledges, stairs climb to them, bridges cross in front of the
## falls and a path runs behind. Seven places each have a step and a rod to fish with. Fishing itself is not built yet.
class_name WaterfallArea
extends IslandArea

const SCENE := preload("res://assets/waterfall/waterfall.glb")
const LAYOUT := "res://assets/waterfall/layout.json"
const CABIN := 0       # places among the buildings
const MILL := 1
const SHADOWS := 3     # fish to be seen at each place
const STEEPEST := 1.3  # how far the camera tips to look down behind a cliff
const LEAD_FOOT := 0.34  # how far ahead of the player their foot is, in stair steps
const DEPTH := -0.14   # from a rock's ground to just over its water, so they read as shadows in it

var spots: Array = []  # {"name", "fish", "at": [x, z], "facing", "swim": [x, z, half x, half z, the rock's height]}
var _curtains: Array = []  # [the box of a fall, its materials]: thinned while it hides the player
var _islets: Array = []  # [height of its ground, the line of its coast]
var _ramps: Array = []  # bridges, stairs and decks: {"a", "b" on the ground, "za", "zb", "arch", "half" its width}
var _wheel: Node3D
var _fish: Array[MeshInstance3D] = []


func _ready() -> void:
	var model := SCENE.instantiate()
	add_child(model)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	rim = _line(layout.rim)
	holes = layout.holes.map(_line)
	seats = layout.seats
	spots = layout.spots
	_islets = layout.islets.map(func(i: Dictionary) -> Array: return [i.z, _line(i.line)])
	_ramps = layout.ramps.map(func(r: Dictionary) -> Dictionary:
		return r.merged({"a": Vector2(r.a[0], r.a[1]), "b": Vector2(r.b[0], r.b[1])}, true))
	_stand(model, layout.models)
	add_buildings(model, layout.buildings, "cut_%d")  # the houses, the stall and the trees
	_pour(model)
	_hang_curtains(model)
	_strew(layout.strewn)
	_wheel = _turning("paddles", _point(layout.wheel), MILL)
	_light_the_hearth(_point(layout.smoke), CABIN)
	_stock()
	spawn = Vector2(layout.arrive[0], layout.arrive[1])
	start_view = Vector3(-0.75, 0.5, 20.0)
	look_height = 2.8
	max_sink = 0.02  # trailing behind the stairs would put the player's legs inside them
	doors = [{"at": Vector2(layout.gate[0], layout.gate[1]), "to": "town", "spawn": TownArea.FROM_WATERFALL,
		"facing": PI, "label": "go to the square"}]
	daylight = Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(_point(at), Color("ffb35c"), 3.8, 0.0, 1.4)
	add_child(daylight)
	add_townsfolk("waterfall")


## The ground is at several heights, so the floor is that of the bridge or deck one is on, or else of the
## highest ledge or cliff top one is on, or the ground below.
func floor_height(p: Vector2) -> float:
	for ramp: Dictionary in _ramps:
		var way: Vector2 = ramp.b - ramp.a
		var t: float = (p - ramp.a).dot(way) / way.length_squared()
		if t >= 0.0 and t <= 1.0 and p.distance_to(ramp.a + way * t) <= ramp.half:
			if ramp.has("steps"):
				return _tread(ramp, t)
			return lerpf(ramp.za, ramp.zb, t) + ramp.arch * sin(PI * t)
	var height := 0.0
	var nearest := INF
	for islet: Array in _islets:
		if Geometry2D.is_point_in_polygon(p, islet[1]):
			return islet[0]
		var away := p.distance_squared_to(Walking._on_line(p, islet[1]))
		if away < nearest:
			nearest = away
			height = islet[0]
	return height


## Stairs are walked on their treads, not on a slope running under them: the height is that of the tread
## under the leading foot, rising just before it is reached.
func _tread(ramp: Dictionary, t: float) -> float:
	var at: float = t * ramp.steps + 1.0 + LEAD_FOOT
	var reached := floorf(at) + smoothstep(0.55, 1.0, at - floorf(at))
	return lerpf(ramp.za, ramp.zb, minf(reached / ramp.steps, 1.0))


## Round the back the cliffs stand between the camera and the player, so it rises until it sees over them.
func sight_pitch(look: Vector3, chest: Vector3, yaw: float, pitch: float, far: float) -> float:
	while pitch < STEEPEST:
		var camera := look + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * far
		if _sees(chest, camera):
			break
		pitch += 0.04
	return pitch


func _sees(from: Vector3, to: Vector3) -> bool:
	var steps := int(from.distance_to(to) / 0.3)
	for i in range(1, steps):
		var at := from.lerp(to, float(i) / steps)
		var flat := Vector2(at.x, at.z)
		if flat.distance_to(Vector2(from.x, from.z)) < 0.6:
			continue  # the ground underfoot
		for islet: Array in _islets:
			if at.y < islet[0] + 0.15 and Geometry2D.is_point_in_polygon(flat, islet[1]):
				return false
	return true


## A fall between the player and the camera is thinned, so they can be seen walking behind it.
func clear_view(from: Vector3, to: Vector3) -> void:
	super(from, to)
	var chest := from + Vector3.DOWN * (look_height - 0.8)
	for curtain: Array in _curtains:
		var box: AABB = curtain[0]
		var veil := 0.3 if box.intersects_segment(chest, to) != null else 1.0
		for water: ShaderMaterial in curtain[1]:
			water.set_shader_parameter("veil", veil)


## Gathers each fall off the cliffs: its box, and the water of its pieces.
func _hang_curtains(model: Node) -> void:
	var falls := {}  # its number -> [box, materials]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var called := String(mesh.get_parent().name)
		if not called.contains("fall"):
			continue
		for i in mesh.mesh.get_surface_count():
			var water := mesh.get_surface_override_material(i) as ShaderMaterial
			if not water:
				continue
			var box := mesh.global_transform * mesh.get_aabb()
			var number := called.get_slice("fall", 1)
			if falls.has(number):
				falls[number][0] = falls[number][0].merge(box)
				falls[number][1].append(water)
			else:
				falls[number] = [box, [water]]
	_curtains = falls.values()


## The wheel goes round, the chimney smokes and the fish shadows swim.
func _process(delta: float) -> void:
	_time += delta
	_smoke()
	_wheel.rotation.x -= delta * 0.7  # its foot goes with the stream, to the front
	_swim()


## Puts the shadows of the fish in the water at each place.
func _stock() -> void:
	var shape := _fish_shape()
	for spot: Dictionary in spots:
		for i in SHADOWS:
			var fish := MeshInstance3D.new()
			fish.mesh = shape
			fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fish.scale = Vector3.ONE * (1.0 - 0.18 * i)
			add_child(fish)
			_fish.append(fish)
	_swim()


## Each goes round its own loop inside the place's water, head first, its tail waving.
func _swim() -> void:
	for i in _fish.size():
		var swim: Array = spots[i / SHADOWS].swim
		var lane := i % SHADOWS
		var way := -1.0 if i % 2 else 1.0
		var turn := way * _time * (0.32 + 0.07 * lane) + i * 2.4
		var reach := 1.0 - 0.27 * lane
		var half := Vector2(swim[2], swim[3]) * reach
		_fish[i].position = Vector3(swim[0] + cos(turn) * half.x, swim[4] + DEPTH + lane * 0.002, swim[1] + sin(turn) * half.y)
		var ahead := Vector2(-sin(turn) * half.x, cos(turn) * half.y) * way
		_fish[i].rotation.y = atan2(ahead.x, ahead.y) + sin(_time * 6.0 + i) * 0.14


## A flat fish seen from above, its head towards +z.
static func _fish_shape() -> ArrayMesh:
	var outline := PackedVector2Array([Vector2(0, 0.34), Vector2(0.09, 0.24), Vector2(0.12, 0.08), Vector2(0.08, -0.12),
		Vector2(0.025, -0.24), Vector2(0.11, -0.38), Vector2(0, -0.32), Vector2(-0.11, -0.38), Vector2(-0.025, -0.24),
		Vector2(-0.08, -0.12), Vector2(-0.12, 0.08), Vector2(-0.09, 0.24)])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in Geometry2D.triangulate_polygon(outline):
		tool.add_vertex(Vector3(outline[i].x, 0, outline[i].y))
	var mesh := tool.commit()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.albedo_color = Color(0.05, 0.16, 0.22, 0.62)
	mesh.surface_set_material(0, dark)
	return mesh
