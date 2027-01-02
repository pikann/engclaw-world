## The Coven Academia: a round island in a night that never ends, its school built up the lantern
## tree. Stairs and rope bridges are climbed from the path to the towers in the boughs.
class_name AcademyArea
extends Area

const ASSETS := "res://assets/academy/"
## There is no day here: the same moonlit look at every hour of the town's clock.
const NIGHT := {"angle": Vector3(-0.85, -0.5, 0), "sky": Color("17153d"), "ambient": Color("6f74c4"), "ambient_energy": 0.6,
	"white": 1.35, "sun": Color("a9bcff"), "sun_energy": 0.62, "fill": Color("7a5fd0"), "fill_energy": 0.28, "glow": 0.8}
## Stars, a full moon low in the north-west and banks of cloud under the island.
const SKY := """
shader_type sky;

const vec3 MOON = vec3(-0.40, -0.11, -0.91);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 moon = normalize(MOON);
	vec3 col = mix(vec3(0.022, 0.036, 0.11), vec3(0.004, 0.006, 0.032), smoothstep(-0.6, 0.3, d.y));
	vec3 g = d * 170.0;
	float h = hash(floor(g));
	if (h > 0.996) {
		col += vec3(0.75, 0.8, 1.0) * smoothstep(0.42, 0.05, length(fract(g) - 0.5)) * (0.35 + fract(h * 911.0));
	}
	float away = length(d - moon);
	col += vec3(0.16, 0.2, 0.36) * exp(-away * 11.0);
	float disc = smoothstep(0.052, 0.049, away);
	col = mix(col, vec3(0.93, 0.95, 1.0) * (0.72 + 0.4 * fbm(d * 75.0)), disc);
	float cloud = smoothstep(0.48, 0.78, fbm(d * vec3(3.5, 11.0, 3.5))) * smoothstep(0.05, -0.3, d.y);
	col = mix(col, vec3(0.045, 0.062, 0.14) + vec3(0.07, 0.085, 0.15) * exp(-away * 4.0), cloud * 0.85);
	COLOR = col;
}
"""
const WARM := Color("ffb35c")  # the light of the lanterns
## What glows by itself and lights the ground round it: where, and in what colour.
const GLOWS := [[Vector3(-12.4, 2.4, 13.2), "7fbcff"], [Vector3(-15.5, 2.6, -1.0), "69b7ff"], [Vector3(0.0, 1.8, 12.0), "5fe0d0"],
	[Vector3(-8.8, 1.2, -6.0), "a884ff"]]
## Where fireflies drift: the middle, how far they range, and how many.
const FIREFLIES := [[Vector3(-12.4, 1.0, 13.2), Vector3(4.0, 0.8, 2.6), 30], [Vector3(-15.5, 1.3, 2.0), Vector3(5.0, 1.0, 4.0), 34],
	[Vector3(0.0, 5.0, -1.0), Vector3(11.0, 4.0, 4.0), 60], [Vector3(13.0, 1.6, 9.0), Vector3(5.0, 1.3, 5.0), 24],
	[Vector3(-14.0, 1.6, -5.0), Vector3(5.0, 1.3, 4.0), 20]]
const CIRCLE := Vector2(0.0, 12.0)  # the middle of the spell circle

var _climb: Climbing
var _trunk: Dictionary         # the building that is the great tree's trunk
var _aloft: Array = []         # the buildings that stand on it, which go with it


func _ready() -> void:
	var model := Node3D.new()
	add_child(model)
	for piece: String in ["island", "tree", "greattree", "landmarks"]:
		model.add_child(load(ASSETS + piece + ".glb").instantiate())
	var layout := _read("layout")
	var tree := _read("tree")
	circles = layout.circles
	rects = layout.rects
	for wall: Dictionary in tree.walk.ground_walls:
		if wall.has("circle"):
			circles.append(wall.circle)
		else:
			rects.append(wall.rect)
	room = layout.room
	for point: Array in layout.rim:
		rim.append(Vector2(point[0], point[1]))
	for hole: Array in layout.holes:
		holes.append(PackedVector2Array(hole.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))))
	_climb = Climbing.new({"flights": tree.walk.flights + layout.walk.flights, "decks": tree.walk.decks + layout.walk.decks,
		"walls": tree.walk.walls + layout.walk.walls})
	max_sink = 0.05  # trailing behind the stairs would put the player's legs inside them
	_place(layout)
	spawn = Vector2(20.7, 4.0)  # off the bridge, the moon arch ahead
	start_view = Vector3(1.35, 0.3, 17.0)
	look_height = 3.0
	doors = [{"at": Vector2(21.8, 4.0), "to": "town", "spawn": TownArea.FROM_ACADEMY,
		"label": "go to the square", "facing": 0.0}]

	add_buildings(model, tree.hiders, "hide_%d")
	for i in tree.hiders.size():
		if tree.hiders[i].aloft:
			_aloft.append(buildings[i])
	var crown: Array = _read("greattree").hiders
	var first := buildings.size()
	add_buildings(model, crown, "crown_%d")
	for i in crown.size():
		if crown[i].get("trunk", false):
			_trunk = buildings[first + i]
		else:  # a bough right beside the camera fills the screen
			buildings[first + i].near = 3.0
	add_buildings(model, _read("landmarks").hiders, "gate_%d")

	# the leaves cast no shadow: cut-out cards over the whole island are too dear for a laptop
	for leaf: MeshInstance3D in model.find_children("leaves_*", "MeshInstance3D", true, false):
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light()
	for swarm: Array in FIREFLIES:
		_fireflies(swarm[0], swarm[1], swarm[2])
	add_townsfolk("academy")


func _read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ASSETS + file + ".json"))


## The trees, rocks and things that stand about, as the layout places them.
func _place(layout: Dictionary) -> void:
	for at: Array in layout.placed:  # [model, x, z, turn, size]
		var from: String = ASSETS if at[0] == "lantern-tree" else "res://assets/sproutsong/models/"
		var piece: Node3D = load(from + "%s.glb" % at[0]).instantiate()
		piece.position = Vector3(at[1], 0, at[2])
		piece.rotation.y = at[3]
		piece.scale = Vector3.ONE * float(at[4])
		add_child(piece)
		for leaf: MeshInstance3D in piece.find_children("leaves_*", "MeshInstance3D", true, false):
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for at: Array in layout.props:  # [model, x, z, turn, size, height]
		var piece := _prop(at[0])
		piece.position = Vector3(at[1], at[5], at[2])
		piece.rotation.y = at[3]
		piece.scale *= float(at[4])
		add_child(piece)
		if at[0] == "yard:park_bench":
			_seat_bench(Vector2(at[1], at[2]), at[3], at[5])


## A bench to sit on. Its own shape takes the place of the layout's round one, which would keep a body
## too far off to reach the seats from the front.
func _seat_bench(at: Vector2, turn: float, height: float) -> void:
	circles = circles.filter(func(c: Array) -> bool: return not Vector2(c[0], c[1]).is_equal_approx(at))
	add_piece(Furniture.shape("park_bench"), at, turn, height)


## A model the game has for the farm, the home or the yard, or one of the Academia's own.
func _prop(which: String) -> Node3D:
	var parts := which.split(":")
	if parts.size() == 1:
		return load(ASSETS + "props/%s.glb" % which).instantiate()
	if parts[0] == "farm":
		return load("res://assets/sproutsong/models/%s.glb" % parts[1]).instantiate()
	return Furnishings.model(parts[1])


## The moonlight, the lanterns and a starry sky in place of the daylight's plain colour.
func _light() -> void:
	daylight = Daylight.new(NIGHT, NIGHT)
	for file: String in ["tree", "landmarks", "island"]:
		for at: Array in _read(file).lamps:
			daylight.add_lamp(Vector3(at[0], at[1], at[2]), WARM, 5.0, 1.7, 1.7)
	for glow: Array in GLOWS:
		daylight.add_lamp(glow[0], Color(glow[1]), 6.5, 0.6, 0.6)
	add_child(daylight)

	var shader := Shader.new()
	shader.code = SKY
	var material := ShaderMaterial.new()
	material.shader = shader
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	for world: WorldEnvironment in daylight.find_children("*", "WorldEnvironment", true, false):
		world.environment.sky = sky
		world.environment.background_mode = Environment.BG_SKY
		world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED


func _fireflies(at: Vector3, extents: Vector3, count: int) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("eaff9a")
	material.emission_enabled = true
	material.emission = Color("d8ff70")
	material.emission_energy_multiplier = 2.5
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = material
	var flies := CPUParticles3D.new()
	flies.mesh = dot
	flies.amount = count
	flies.lifetime = 7.0
	flies.preprocess = 7.0
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = extents
	flies.direction = Vector3.UP
	flies.spread = 180.0
	flies.gravity = Vector3.ZERO
	flies.initial_velocity_min = 0.1
	flies.initial_velocity_max = 0.4
	var fade := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.2, 1), Vector2(0.5, 0.35), Vector2(0.75, 1), Vector2(1, 0)]:
		fade.add_point(point)
	flies.scale_amount_curve = fade
	flies.position = at
	add_child(flies)


## A step on to a stair or a floor, or over the ground.
func pushed_out(p: Vector2) -> Vector2:
	return _climb.stepped(walker, p, _on_ground)


func _on_ground(p: Vector2) -> Vector2:
	return Walking.pushed_out(p, circles, rects, room, rim, holes)


## The stair or floor in reach of the walker's feet, else the ground with the spell circle's steps.
func floor_height(p: Vector2) -> float:
	var level := _climb.floor_near(p, walker.y, -0.2)
	if not is_nan(level):
		return level
	var out := p.distance_to(CIRCLE)
	return 0.42 if out < 5.5 else 0.28 if out < 6.0 else 0.14 if out < 6.5 else 0.0


## What stands up in the tree has nothing under it once the trunk is cut away for someone behind it
## on the ground, so it goes too; someone up there keeps their floor.
func clear_view(from: Vector3, to: Vector3) -> void:
	super(from, to)
	var bare: bool = _trunk.cut and walker.y < Climbing.STEP
	for building: Dictionary in _aloft:
		for mesh: MeshInstance3D in building.meshes:
			mesh.visible = not (building.cut or bare)
