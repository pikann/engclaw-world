## Hushwood, the forest: one great island made after its design painting. The Forest Gate and its camp at
## the south, the streams, the Glowcap Glade to the west, Stillwater on its cliff, the ruins on their
## terrace to the east, the Watchtree in the middle and the Great Hush, grey, to the north.
## The island and the models are assets/forest/*.glb, and layout.json says where everything stands.
class_name ForestArea
extends IslandArea

const LAYOUT := "res://assets/forest/layout.json"
const ISLAND := preload("res://assets/forest/island.glb")
const KIT := preload("res://assets/forest/kit.glb")
const GROUND := preload("res://assets/forest/ground.webp")
const MOOD := preload("res://assets/forest/mood.png")
const WATCHTREE := preload("res://assets/forest/watchtree.glb")
const WATCHTREE_HIDERS := "res://assets/forest/watchtree.json"
const CLOUDS := [preload("res://assets/forest/cloud0.png"), preload("res://assets/forest/cloud1.png"), preload("res://assets/forest/cloud2.png")]
const PAINT := preload("res://src/world/forest.gdshader")
const SKY := preload("res://src/world/forest_sky.gdshader")
const CHUNK := 40.0   # what is strewn is drawn a square of this at a time
const CELL := 8.0     # the grid that solid things are looked up in
const DECK_RISE := 0.3   # the jetty's walk over its shore
const LOG_TOP := 1.6
const SEAT_TOP := 0.38  # how high the camp's logs are to sit on, as the barracks' are
const TREE_REACH := 12.0  # how far about the Watchtree's foot its steps and landings are
## Where the Mumbles stand, all in the Great Hush: [x, z, which way it faces]. Each kind has its own part,
## side by side from the east, where the path comes in, to the west.
const MUMBLES := {
	# on the right
	Mumble.Kind.MURMUR: [[58.5, -29.5, -2.33], [51.5, -50.0, -0.34], [37.0, -55.0, -0.01], [43.5, -40.5, -0.86],
		[60.5, -43.0, -1.31], [34.0, -45.0, -0.71], [52.5, -38.0, -0.69], [43.0, -49.0, -0.68],
		[44.0, -56.5, -0.49], [62.0, -36.0, -0.93]],
	# in the middle
	Mumble.Kind.HUSH: [[15.0, -58.0, -0.54], [14.0, -42.5, -2.80], [6.5, -70.0, -0.63], [25.0, -61.5, -0.65],
		[22.0, -49.5, -0.75], [6.0, -56.5, -0.82], [12.0, -50.5, 0.39], [22.0, -41.5, 2.30],
		[6.0, -43.0, -2.49]],
	# on the left
	Mumble.Kind.GRUMBLE: [[-21.5, -56.0, 1.71], [-10.5, -63.5, -0.21], [-11.5, -47.5, -2.86], [-3.0, -50.0, 2.57],
		[-26.5, -49.5, 1.64], [-3.5, -67.5, 0.04], [-9.0, -55.0, 2.90], [-19.5, -48.5, 2.30]],
}
const DAY := {"angle": Vector3(-0.8, 0.75, 0), "sky": Color("8fc0dc"), "ambient": Color("cfd2e4"), "ambient_energy": 0.5,
	"white": 1.8, "sun": Color("ffeccb"), "sun_energy": 1.0, "fill": Color("ffe3c4"), "fill_energy": 0.35, "glow": 0.0}
## species -> [how far it thins from the sight line for a size of one, from how high, how it sways, how far off
## it is drawn, whether it casts a shadow]. Those not in the forest's kit are the farm's own models.
const HOW := {"oak_a": [0.62, 0.9, 0.008, 0.0, true], "oak_b": [0.62, 0.9, 0.008, 0.0, true], "oak_c": [0.62, 0.9, 0.008, 0.0, true],
	"pine_a": [0.48, 0.9, 0.004, 0.0, true], "pine_b": [0.48, 0.9, 0.004, 0.0, true], "willow_a": [0.52, 0.9, 0.018, 0.0, true],
	"glow_a": [0.52, 0.9, 0.006, 0.0, true], "glow_b": [0.52, 0.9, 0.006, 0.0, true], "dead_a": [0.16, 1.4, 0.0, 0.0, true],
	"dead_b": [0.16, 1.4, 0.0, 0.0, true], "dead_c": [0.16, 1.4, 0.0, 0.0, true], "shroom_blue": [0.45, 1.0, 0.0, 0.0, true],
	"shroom_violet": [0.45, 1.0, 0.0, 0.0, true], "shroom_pink": [0.45, 1.0, 0.0, 0.0, true], "shroom_gold": [0.45, 1.0, 0.0, 0.0, true],
	"bush": [0.0, 0.0, 0.0, 130.0, true], "flower-bush": [0.0, 0.0, 0.0, 110.0, true], "tuft": [0.0, 0.0, 0.0, 60.0, false],
	"fern": [0.0, 0.0, 0.0, 80.0, false], "flowers": [0.0, 0.0, 0.0, 55.0, false], "reed": [0.0, 0.0, 0.0, 90.0, false],
	"rock": [0.0, 0.0, 0.0, 0.0, true], "rock-flat": [0.0, 0.0, 0.0, 0.0, true], "lamp-post": [0.0, 0.0, 0.0, 0.0, true],
	"fence": [0.0, 0.0, 0.0, 0.0, true], "crate": [0.0, 0.0, 0.0, 0.0, true], "barrel": [0.0, 0.0, 0.0, 0.0, true],
	"bench": [0.0, 0.0, 0.0, 0.0, true]}
## What each kind of tree's leaves are tinted with, over the farm tree's own greens.
const LEAVES := {"o": ["ffffff", "fbffe6", "fff6e4"], "m": ["e4f2da", "d8eed0"], "d": ["c6dec6", "bcd6c2"],
	"p": ["d6f0e6", "c8e6dc"], "w": ["f6fcbe", "eefab4"], "t": ["ffffff"]}

var layout: Dictionary
var mumbles: Array[Mumble] = []  # those still standing
var clearing := Vector3.ZERO     # x, z and radius of a fight: no tree between it and the camera; radius 0 is none
var _mumble_solids := {}         # Mumble -> its circles, to take away when it is beaten
var _rng := RandomNumberGenerator.new()
var _grid := {}        # cell -> circles
var _plateaus: Array = []  # [height, line]
var _ramps: Array = []     # {"foot", "top", "h", "half"}
var _water: Array = []     # the shores of the water on the low ground, as the island was cut
var _lake := PackedVector2Array()
var _shore := PackedVector2Array()
var _decks: Array = []     # {"a", "b", "half", "kind", "y"}
var _curtains: Array = []  # [the box of a fall, its materials]: thinned while it hides the player
var _climb: Climbing       # the steps, landings and lookout up the Watchtree
var _tree := Vector2.ZERO  # its foot
var _land: Dictionary       # the hillsides' heights, on a grid
var _species := {}     # name -> [[Mesh, where it is within the model]]
var _batches := {}     # [name, square] -> [[Transform3D, Color]]
var _painted := {}     # [the model's own material, how it is seen through] -> ShaderMaterial
var _materials: Array[ShaderMaterial] = []
var _haze: Array = []  # [MeshInstance3D, where it hangs, how far it drifts]
var _sky := ShaderMaterial.new()


func _ready() -> void:
	_rng.seed = 7
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	_read_the_land()
	_climb = Climbing.new(layout.climb)
	_tree = _flat(layout.watchtree.foot)
	_light()
	_raise_the_island()
	var kit := KIT.instantiate()
	for mesh: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		_species[String(mesh.name)] = [[mesh.mesh, Transform3D.IDENTITY]]
	kit.free()
	_grow_the_woods()
	_stand_the_watchtree()
	_strew_the_ground()
	_stand_the_rest()
	_draw_batches()
	_hang_the_air()
	var spawn_at: Array = layout.spawn
	spawn = Vector2(spawn_at[0], spawn_at[1])
	start_view = Vector3(0.0, 0.62, 15.0)
	look_height = 1.0
	max_sink = 0.05  # trailing behind the steps would put the player's legs inside them
	var out: Vector2 = _flat(layout.town_bridge[1])
	var way: Vector2 = (out - _flat(layout.town_bridge[0])).normalized()
	doors = [{"at": out + way * 3.5, "to": "barracks", "spawn": BarracksArea.FROM_FOREST, "facing": -PI / 2,
		"label": "go to the barracks"}]
	add_townsfolk("forest")
	for person: Dictionary in people:  # solid in the forest's own grid too
		_solid(person.at, 0.25)
	_stand_the_mumbles()
	# what a talk's camera goes round rather than look through
	posts.append(Vector3(layout.fire[0], layout.fire[2], 1.2))
	for lamp: Array in layout.lamps:
		posts.append(Vector3(lamp[0], lamp[2], 0.5))


static func _flat(p: Array) -> Vector2:
	return Vector2(p[0], p[p.size() - 1])


func _read_the_land() -> void:
	_shore = PackedVector2Array(layout.rim.map(_flat))
	for plateau: Dictionary in layout.plateaus:
		_plateaus.append([float(plateau.h), _line(plateau.poly)])
	for ramp: Dictionary in layout.ramps:
		_ramps.append({"foot": _flat(ramp.foot), "top": _flat(ramp.top), "h": float(ramp.h), "half": ramp.width / 2.0})
	_water = layout.water.low.map(_line)
	_lake = _line(layout.lake)
	_land = layout.land
	var high: float = layout.heights.lake
	for deck: Array in [["bridge", 1.3, "arch", 0.0], ["log", 0.9, "log", 0.0], ["jetty", 1.3, "plank", high], ["town_bridge", 1.4, "rope", 0.0]]:
		var a := _flat(layout[deck[0]][0])
		var b := _flat(layout[deck[0]][1])
		var way := (b - a).normalized()
		match deck[2]:
			"arch", "plank":
				a -= way * (1.6 if deck[0] == "jetty" else 0.8)
				b += way * (0.2 if deck[0] == "jetty" else 0.8)
			"log":
				a -= way * 2.4
				b += way * 2.4
			"rope":
				b += way * 5.0  # two metres of it on the rock it lands on
		_decks.append({"a": a, "b": b, "half": float(deck[1]), "kind": deck[2], "y": deck[3]})
	var xs := Array(_shore).map(func(p: Vector2) -> float: return p.x)
	var zs := Array(_shore).map(func(p: Vector2) -> float: return p.y)
	room = [xs.min() - 20.0, xs.max() + 20.0, zs.min() - 20.0, zs.max() + 30.0]


# ------------------------------------------------------------------ the light and the island

func _light() -> void:
	daylight = Daylight.new()
	add_child(daylight)
	var world: WorldEnvironment = daylight.find_children("*", "WorldEnvironment", false, false)[0]
	var sky := Sky.new()
	_sky.shader = SKY
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	world.environment.sky = sky
	world.environment.background_mode = Environment.BG_SKY
	var fire: Array = layout.fire
	daylight.add_lamp(Vector3(fire[0], 1.4, fire[2]), Color("ff8a3c"), 8.0, 0.8, 2.2)
	daylight.turned.connect(_dusk)


func _dusk(dusk: float) -> void:
	_sky.set_shader_parameter("forest_dusk", dusk)
	_sky.set_shader_parameter("forest_white", lerpf(Daylight.DAY.white, Daylight.EVENING.white, dusk))


## The forest's paint in place of a model's own, with the same picture and colour on it. What glows
## keeps its own.
func _lit(own: Material, how: Array, picture: Texture2D = null, many := false) -> Material:
	var flat := own as BaseMaterial3D
	if not flat or flat.emission_enabled:
		return own
	var key := [own, how[0], how[1], how[2], many]
	if _painted.has(key):
		return _painted[key]
	var material := ShaderMaterial.new()
	material.shader = PAINT
	var extent: Array = layout.extent
	material.set_shader_parameter("mood", MOOD)
	material.set_shader_parameter("extent", Vector4(extent[0], extent[1], extent[2], extent[3]))
	if picture or flat.albedo_texture:
		material.set_shader_parameter("paint", picture if picture else flat.albedo_texture)
	material.set_shader_parameter("base", Color.WHITE if picture else flat.albedo_color)
	material.set_shader_parameter("vertex_colours", flat.vertex_color_use_as_albedo)
	if flat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		material.set_shader_parameter("cutoff", 0.4)
	material.set_shader_parameter("rough", flat.roughness)
	var called := flat.resource_name
	# only what is drawn many at a time has a tint of its own to take
	material.set_shader_parameter("tinted", many and (called.begins_with("Leaves") or called.begins_with("clump") or called.begins_with("Texture_Leaves")))
	var leaves := called.begins_with("Leaves") or called.begins_with("clump")
	material.set_shader_parameter("reach", how[0] if leaves else 0.0)  # a tree in the way keeps its trunk
	material.set_shader_parameter("from_height", how[1])
	material.set_shader_parameter("tall", how[0] > 0.0)
	material.set_shader_parameter("sway", how[2])
	_painted[key] = material
	_materials.append(material)
	return material


## A copy of `mesh` in the forest's paint: the farm's own meshes are left as they are for the farm.
func _painted_mesh(mesh: Mesh, how: Array) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for i in copy.get_surface_count():
		copy.surface_set_material(i, _lit(mesh.surface_get_material(i), how, null, true))
	return copy


func _raise_the_island() -> void:
	var island := ISLAND.instantiate()
	add_child(island)
	_pour(island)  # the farm's water
	var plain := [0.0, 0.0, 0.0]
	var falls := {}  # the fall's name -> [box, materials]
	for mesh: MeshInstance3D in island.find_children("*", "MeshInstance3D", true, false):
		var called := String(mesh.name)
		var holder := String(mesh.get_parent().name)
		if holder.begins_with("fall"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box := mesh.global_transform * mesh.get_aabb()
			var one: Array = falls.get_or_add(holder, [box, []])
			one[0] = (one[0] as AABB).merge(box)
			for i in mesh.mesh.get_surface_count():
				var water := mesh.get_surface_override_material(i) as ShaderMaterial
				if water:
					one[1].append(water)
			continue
		if called.begins_with("water") or called.begins_with("lake"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i)
			var ground := own.resource_name == "ground"
			mesh.set_surface_override_material(i, _lit(own, plain, GROUND if ground else null))
	_curtains = falls.values()


# ------------------------------------------------------------------ what is there many of

## Puts one of `species` in the world, to be drawn with the others of its square.
func _put(species: String, at: Vector3, size := 1.0, yaw := 0.0, tint := Color.WHITE, tall := 1.0) -> void:
	var square := Vector2i((Vector2(at.x, at.z) / CHUNK).floor())
	var place := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size, size * tall, size)), at)
	_batches.get_or_add([species, square], []).append([place, tint.srgb_to_linear()])


func _draw_batches() -> void:
	var painted := {}  # species -> [[Mesh, where it is within the model]]
	for key: Array in _batches:
		var called: String = key[0]
		var how: Array = HOW[called]
		if not painted.has(called):
			painted[called] = _parts(called).map(func(part: Array) -> Array: return [_painted_mesh(part[0], how), part[1]])
		var list: Array = _batches[key]
		for part: Array in painted[called]:
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.mesh = part[0]
			many.instance_count = list.size()
			for i in list.size():
				many.set_instance_transform(i, list[i][0] * part[1])
				many.set_instance_custom_data(i, list[i][1])
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			if not how[4]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if how[3] > 0.0:
				node.visibility_range_end = how[3] + CHUNK
			add_child(node)


## The meshes of a species, and where each is within its model: the kit's, or one of the farm's.
func _parts(called: String) -> Array:
	if not _species.has(called):
		var model := _model(called)
		var parts: Array = []
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var own := Transform3D.IDENTITY
			var node: Node3D = part
			while node != model:
				own = node.transform * own
				node = node.get_parent()
			parts.append([part.mesh, own])
		model.free()
		_species[called] = parts
	return _species[called]


func _solid(at: Vector2, radius: float) -> void:
	var circle := [at.x, at.y, radius]
	_grid.get_or_add(Vector2i((at / CELL).floor()), []).append(circle)
	circles.append(circle)


func _wall(a: Vector2, b: Vector2, half: float) -> void:
	var middle := (a + b) / 2.0
	var long := a.distance_to(b) / 2.0
	rects.append([-long, long, -half, half, middle.x, middle.y, -(b - a).angle()])


func _block(at: Vector2, half: Vector2, yaw := 0.0) -> void:
	rects.append([-half.x, half.x, -half.y, half.y, at.x, at.y, yaw])


func _one(list: Array) -> String:
	return list[_rng.randi() % list.size()]


func _grow_the_woods() -> void:
	var models := {"o": ["oak_a", "oak_b", "oak_c"], "m": ["oak_a", "oak_b", "oak_c"], "d": ["oak_b", "oak_c", "oak_a"],
		"p": ["pine_a", "pine_b"], "w": ["willow_a"], "t": ["glow_a", "glow_b"]}
	var trunks := {"o": 0.085, "m": 0.085, "d": 0.085, "p": 0.07, "w": 0.1, "t": 0.11}
	for tree: Array in layout.trees:  # [x, y, z, kind, how wide, chance]
		var kind: String = tree[3]
		var at := Vector3(tree[0], tree[1], tree[2])
		var wide: float = tree[4]
		_put(_one(models[kind]), at, wide, _rng.randf() * TAU, Color(_one(LEAVES[kind])), _rng.randf_range(0.92, 1.1))
		_solid(Vector2(at.x, at.z), clampf(wide * trunks[kind], 0.3, 1.0))
	for tree: Array in layout.dead:  # [x, y, z, how tall, chance]
		var at := Vector3(tree[0], tree[1], tree[2])
		_put(_one(["dead_a", "dead_b", "dead_c"]), at, tree[3], _rng.randf() * TAU)
		_solid(Vector2(at.x, at.z), tree[3] * 0.09)


## The Watchtree: the Coven Academia's kind of great tree, green, with its platform up the trunk. Its
## crown comes in pieces, and a piece between the player and the camera is left out whole.
func _stand_the_watchtree() -> void:
	var watch: Dictionary = layout.watchtree
	var foot := Vector3(watch.foot[0], 0, watch.foot[2])
	var model := Node3D.new()
	add_child(model)
	model.add_child(WATCHTREE.instantiate())
	var hiders: Array = JSON.parse_string(FileAccess.get_file_as_string(WATCHTREE_HIDERS)).hiders
	add_buildings(model, hiders, "crown_%d")
	for i in hiders.size():
		if not hiders[i].get("trunk", false):
			buildings[buildings.size() - hiders.size() + i].near = 3.0  # a bough right by the camera fills the screen
	var painted := {}  # its leaves in the forest's paint, which can open a window in them
	for mesh: MeshInstance3D in model.find_children("leaves_*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if not painted.has(own):
				var unlit := own.duplicate() as BaseMaterial3D
				unlit.emission_enabled = false  # the paint gives the leaves their faint glow itself
				var paint := _lit(unlit, [0.0, 0.0, 0.0]) as ShaderMaterial
				paint.set_shader_parameter("glow", 0.06)
				painted[own] = paint
			mesh.set_surface_override_material(i, painted[own])
	_solid(Vector2(foot.x, foot.z), 4.6)
	for i in 10:
		_solid(Vector2(foot.x, foot.z) + Vector2.from_angle(i * TAU / 10.0) * 5.6, 0.8)


## What was strewn over the ground, each place looked at when the island was made.
func _strew_the_ground() -> void:
	var tints := {"tuft": ["ffffff", "f0ffd8", "d8f0d0"], "fern": ["ffffff", "d0e8d0"], "bush": ["ffffff", "e4f2da", "fbffe6"]}
	for kind: String in layout.strewn:
		var shades: Array = tints.get(kind, ["ffffff"])
		for at: Array in layout.strewn[kind]:  # [x, y, z, turn, size]
			_put(kind, Vector3(at[0], at[1], at[2]), at[4], at[3], Color(_one(shades)))
	for circle: Array in layout.solids:
		_solid(Vector2(circle[0], circle[1]), circle[2])


func _stand_the_rest() -> void:
	for lamp: Array in layout.lamps:  # [x, y, z, which way its lantern is out]
		var way := Vector2(sin(lamp[3]), cos(lamp[3]))
		_put("lamp-post", Vector3(lamp[0], lamp[1], lamp[2]), 1.15, lamp[3])
		daylight.add_lamp(Vector3(lamp[0] + way.x * 1.15, lamp[1] + 2.4, lamp[2] + way.y * 1.15), Color("ffb35c"), 7.0, 0.0, 1.8)
		_solid(Vector2(lamp[0], lamp[2]), 0.3)
	for fence: Array in layout.fences:
		var a := _flat(fence[0])
		var b := _flat(fence[1])
		var count := maxi(1, roundi(a.distance_to(b) / 2.0))
		for i in count:
			var p := a.lerp(b, (i + 0.5) / count)
			var turned := atan2(a.y - b.y, b.x - a.x)
			var place := Transform3D(Basis(Vector3.UP, turned) * Basis.from_scale(Vector3(a.distance_to(b) / count / 2.0 * 1.04, 1.3, 1.3)), Vector3(p.x, 0, p.y))
			_batches.get_or_add(["fence", Vector2i((p / CHUNK).floor())], []).append([place, Color.WHITE])
	var camp := Vector3(layout.fire[0], 0, layout.fire[2])
	for crate: Array in layout.crates:  # [x, y, z, size]
		_solid(Vector2(crate[0], crate[2]), 0.74 * crate[3])
	_put("barrel", Vector3(layout.barrel[0], 0, layout.barrel[2]), 1.5, 0.3)
	_solid(_flat(layout.barrel), 0.55)
	_block(_flat(layout.seats[0]), Vector2(0.28, 0.8), deg_to_rad(-7.0))
	_block(_flat(layout.seats[1]), Vector2(0.8, 0.28), deg_to_rad(9.0))
	for log: Array in layout.seats:  # one place to sit on each log, facing the fire
		var to_fire := _flat(layout.fire) - _flat(log)
		seats.append([log[0], log[2], atan2(to_fire.x, to_fire.y), log[1] + SEAT_TOP])
	_block(_flat(layout.woodpile), Vector2(1.2, 0.9), deg_to_rad(-30.0))
	_solid(_flat(layout.chopping), 0.5)
	daylight.add_lamp(camp + Vector3(0, 1.4, 0), Color("ff9a3c"), 9.0, 0.5, 2.2)
	for at: Array in layout.mushrooms:  # [x, y, z, colour, how wide the cap]
		_put("shroom_" + at[3], Vector3(at[0], at[1], at[2]), at[4], _rng.randf() * TAU)
		if at[4] > 2.0:
			_solid(Vector2(at[0], at[2]), at[4] * 0.17)
	# the ruins' walls and stones, the camp and the gate, all in the island model
	for wall: Array in layout.walls:
		_wall(_flat(wall[0]), _flat(wall[1]), 0.6)
	for stone: Array in layout.stones:
		_block(Vector2(stone[0], stone[2]), Vector2(stone[3] * 0.25, 0.55))
	for post: Array in layout.gate:
		_solid(_flat(post), 0.5)
	_block(_flat(layout.tent), Vector2(2.9, 2.35), deg_to_rad(-30.0))
	_solid(_flat(layout.fire), 1.35)
	_solid(_flat(layout.sign), 0.3)


func _stand_the_mumbles() -> void:
	for kind: Mumble.Kind in MUMBLES:
		for spot: Array in MUMBLES[kind]:
			var at := Vector2(spot[0], spot[1])
			var mumble := Mumble.new(kind)
			mumble.position = Vector3(at.x, floor_height(at), at.y)
			mumble.rotation.y = spot[2]
			add_child(mumble)
			mumbles.append(mumble)
			match kind:
				Mumble.Kind.HUSH:  # long in the body: solid at the shoulder and at the hip
					var ahead := Vector2(sin(spot[2]), cos(spot[2])) * 0.22
					_mumble_solids[mumble] = [[at.x + ahead.x, at.y + ahead.y, 0.25], [at.x - ahead.x, at.y - ahead.y, 0.25]]
				Mumble.Kind.GRUMBLE:
					_mumble_solids[mumble] = [[at.x, at.y, 0.6]]
				_:
					_mumble_solids[mumble] = [[at.x, at.y, 0.22]]
			for circle: Array in _mumble_solids[mumble]:
				_solid(Vector2(circle[0], circle[1]), circle[2])


## Takes a beaten Mumble out of the way: it can be walked through, until the forest is come to again.
func remove_mumble(mumble: Mumble) -> void:
	mumbles.erase(mumble)
	for circle: Array in _mumble_solids.get(mumble, []):
		for cell: Array in _grid.values():
			cell.erase(circle)
	_mumble_solids.erase(mumble)


# ------------------------------------------------------------------ what hangs in the air

func _soft(colour: Color, size: Vector2, at: Vector3, flat := false, add := false) -> MeshInstance3D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(0.5, 0.0)
	return _sprite(disc, colour, size, at, flat, add)


func _sprite(picture: Texture2D, colour: Color, size: Vector2, at: Vector3, flat := false, add := false) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = picture
	material.albedo_color = colour
	if add:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if not flat:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.position = at
	if flat:
		node.rotation.x = -PI / 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _hang_the_air() -> void:
	var i := 0
	for cloud: Array in layout.clouds:  # [x, y, z, how wide]
		var puff := _sprite(CLOUDS[i % 3], Color(1, 1, 1, 0.94), Vector2(cloud[3], cloud[3] * 0.5625) * 1.15, Vector3(cloud[0], cloud[1], cloud[2]))
		puff.sorting_offset = -100.0
		i += 1
	# spray where the water lands, and mist under the island's edge
	var source: Array = layout.streams.tumble[0]
	for spray in 3:
		var at := Vector3(source[0] + _rng.randf_range(-2.0, 2.0), _rng.randf_range(0.4, 1.4), source[1] + _rng.randf_range(-3.5, -2.0))
		_haze.append([_soft(Color(0.86, 0.94, 0.96, 0.28), Vector2.ONE * _rng.randf_range(2.0, 3.0), at), at, 0.25])
	for stream: Array in [layout.streams.tumble, layout.streams.brook]:
		var end: Array = stream[-1]
		for spray in 6:
			var at := Vector3(end[0] + _rng.randf_range(-6, 6), _rng.randf_range(-28, -20), end[1] + _rng.randf_range(0, 5))
			_haze.append([_soft(Color(0.93, 0.95, 0.97, 0.55), Vector2(1.7, 1.0) * _rng.randf_range(7.0, 12.0), at), at, 0.6])
	# mist lying along the foot of the Hush's cliff, so the wood fades up into the grey
	var south: Array = layout.plateaus[2].poly
	for edge in south.size():
		var a := _flat(south[edge])
		var b := _flat(south[(edge + 1) % south.size()])
		for j in int(a.distance_to(b) / 7.0) + 1:
			var p := a.lerp(b, (j + _rng.randf()) / (int(a.distance_to(b) / 7.0) + 1))
			if _within(p + Vector2(0, 2.5), _shore) and not _within(p + Vector2(0, 2.5), _plateaus[2][1]) and p.x < 44.0:
				var at := Vector3(p.x + _rng.randf_range(-2, 2), _rng.randf_range(2.5, 7.5), p.y + _rng.randf_range(1.0, 4.0))
				_haze.append([_soft(Color(0.55, 0.66, 0.68, 0.22), Vector2(2.0, 0.9) * _rng.randf_range(6.0, 9.0), at), at, 1.2])
	# the Hush: its dark smoke above, and pale wisps that creep between the trunks
	var hush: Array = layout.plateaus[2].poly
	for smoke in 16:
		var p: Array = hush[_rng.randi_range(0, 6)]
		var at := Vector3(p[0] * 0.85 + _rng.randf_range(-6, 6), layout.heights.hush + _rng.randf_range(9, 20), p[1] * 0.92 + _rng.randf_range(-3, 5))
		_haze.append([_soft(Color(0.2, 0.22, 0.27, 0.26), Vector2(1.5, 1.0) * _rng.randf_range(8.0, 15.0), at), at, 1.5])
	for wisp in 26:
		var tree: Array = layout.dead[_rng.randi() % layout.dead.size()]
		var at := Vector3(tree[0] + _rng.randf_range(-4, 4), tree[1] + _rng.randf_range(0.5, 2.2), tree[2] + _rng.randf_range(-2, 4))
		_haze.append([_soft(Color(0.8, 0.83, 0.86, 0.3), Vector2(6.0, 1.1) * _rng.randf_range(0.7, 1.4), at), at, 2.2])
	var glade: Array = layout.glade
	_soft(Color(0.35, 0.95, 0.85, 0.09), Vector2(24, 17), Vector3(glade[0], 0.2, glade[1]), true, true)
	for mote in 40:
		var at := Vector3(glade[0] + _rng.randf_range(-13, 13), _rng.randf_range(0.5, 6.0), glade[1] + _rng.randf_range(-8, 8))
		_haze.append([_soft(Color(0.65, 1.0, 0.92, 0.75), Vector2.ONE * _rng.randf_range(0.12, 0.3), at, false, true), at, 0.5])
	var fire := Campfire.new()
	fire.position = Vector3(layout.fire[0], 0.15, layout.fire[2])
	add_child(fire)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i in _haze.size():
		var one: Array = _haze[i]
		one[0].position = one[1] + Vector3(sin(now * 0.35 + i) * one[2], sin(now * 0.6 + i * 2.0) * one[2] * 0.3, 0)


# ------------------------------------------------------------------ walking

static func _within(p: Vector2, poly: PackedVector2Array) -> bool:
	var inside := false  # Geometry2D misjudges a few exact spots
	var j := poly.size() - 1
	for i in poly.size():
		var a := poly[i]
		var b := poly[j]
		if (a.y > p.y) != (b.y > p.y) and p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x):
			inside = not inside
		j = i
	return inside


static func _nearest(p: Vector2, line: PackedVector2Array) -> float:
	return p.distance_to(Walking._on_line(p, line))


## Where along a ramp or a deck `p` is: [0 at its start to 1 at its end, how far off to the side].
static func _along(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var way := b - a
	var t := (p - a).dot(way) / way.length_squared()
	return Vector2(t, (p - a).dot(way.orthogonal().normalized()))


func _ramp_at(p: Vector2) -> Dictionary:
	for ramp: Dictionary in _ramps:
		var at := _along(p, ramp.foot, ramp.top)
		if at.x >= -0.05 and at.x <= 1.2 and absf(at.y) <= ramp.half:
			return ramp
	return {}


func _ground_height(p: Vector2) -> float:
	for plateau: Array in _plateaus:
		if _within(p, plateau[1]):
			return plateau[0]
	var ramp := _ramp_at(p)
	if ramp.is_empty():
		return _hillside(p)
	return ramp.h * clampf(_along(p, ramp.foot, ramp.top).x, 0.0, 1.0)


func _hillside(p: Vector2) -> float:
	var cell: Vector2 = (p - Vector2(_land.from[0], _land.from[1])) / float(_land.step)
	var cols := int(_land.cols)
	if cell.x < 0.0 or cell.y < 0.0 or cell.x >= cols - 1 or cell.y >= int(_land.rows) - 1:
		return 0.0
	var at := Vector2i(cell)
	var t := cell - Vector2(at)
	var i := at.y * cols + at.x
	var h: Array = _land.heights
	return lerpf(lerpf(h[i], h[i + 1], t.x), lerpf(h[i + cols], h[i + cols + 1], t.x), t.y)


func _deck_at(p: Vector2) -> Dictionary:
	for deck: Dictionary in _decks:
		var at := _along(p, deck.a, deck.b)
		if at.x >= 0.0 and at.x <= 1.0 and absf(at.y) <= deck.half:
			return deck
	return {}


func floor_height(p: Vector2) -> float:
	if p.distance_to(_tree) < TREE_REACH:
		var level := _climb.floor_near(p, walker.y, -0.2)
		if not is_nan(level):
			return level
	var deck := _deck_at(p)
	if deck.is_empty():
		return _ground_height(p)
	var t := _along(p, deck.a, deck.b).x
	var long: float = deck.a.distance_to(deck.b)
	var ends := smoothstep(0.0, 1.0, minf(t, 1.0 - t) * long / 1.8)  # up on to it and down again
	if deck.kind == "arch":
		return 0.03 + 0.2 * sin(PI * t)
	match deck.kind:
		"log":
			return LOG_TOP * ends
		"rope":
			return 0.07 - 1.4 * sin(PI * clampf(t * (long / (long - 2.0)), 0.0, 1.0))  # level again on the rock
	return deck.y + 0.03 + DECK_RISE * minf(1.0, t * long / 1.4)  # flush at its foot, level to its end


func pushed_out(p: Vector2) -> Vector2:
	if p.distance_to(_tree) < TREE_REACH:
		return _climb.stepped(walker, p, _on_ground)
	return _on_ground(p)


func _on_ground(p: Vector2) -> Vector2:
	var near: Array = []
	var key := Vector2i((p / CELL).floor())
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			near.append_array(_grid.get(key + Vector2i(x, z), []))
	p = Walking.pushed_out(p, near, rects, room)
	var stood := Vector2(walker.x, walker.z)
	var deck := _deck_at(p)
	if deck.is_empty() or deck.half - absf(_along(p, deck.a, deck.b).y) < 0.25:
		var on := _deck_at(stood)
		if not on.is_empty() and not _dry(p):  # kept between a bridge's rails
			# a hair inside the ends: on the very end, rounding can put one off the deck, and from there ashore
			var at := _along(p, on.a, on.b)
			var way: Vector2 = on.b - on.a
			p = on.a + way * clampf(at.x, 0.002, 0.998) + way.orthogonal().normalized() * clampf(at.y, -on.half + 0.25, on.half - 0.25)
		elif deck.is_empty():
			p = _onto_land(p)
	if p.distance_to(stood) < 1.5:  # no stepping off a cliff, or up one
		for try: Vector2 in [p, Vector2(p.x, stood.y), Vector2(stood.x, p.y)]:
			if _level_with(try, stood) and _footing(try):
				return try
		return stood
	return p


## Whether there is something under `p`: the island or a deck.
func _footing(p: Vector2) -> bool:
	return _within(p, _shore) or not _deck_at(p).is_empty()


func _level_with(p: Vector2, stood: Vector2) -> bool:
	var height := _ground_height(p)
	if absf(height - _ground_height(stood)) > 0.7 or absf(floor_height(p) - floor_height(stood)) > 0.45:
		return false  # the second: a log or a jetty is got on to at its ends, not over its side
	if not _ramp_at(p).is_empty():
		return true
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:  # clear of the rocks of a face
		var beside := p + side * 0.8
		if absf(_ground_height(beside) - height) > 0.9 and _ramp_at(beside).is_empty() and height < 1.0:
			return false
	return true


## The shore of the low water `p` is in, or an empty line if it is on dry ground.
func _shore_about(p: Vector2) -> PackedVector2Array:
	var found := PackedVector2Array()
	var times := 0
	for shore: PackedVector2Array in _water:
		if _within(p, shore):
			times += 1  # an island in the water is a shore inside a shore
			found = shore
	return found if times % 2 == 1 else PackedVector2Array()


## Whether `p` is on the island and out of its water.
func _dry(p: Vector2) -> bool:
	return _within(p, _shore) and not _within(p, _lake) and _shore_about(p).is_empty()


func _onto_land(p: Vector2) -> Vector2:
	if not _within(p, _shore):
		var edge := Walking._on_line(p, _shore)
		p = edge + (edge - p).normalized() * 0.08  # just inside: on the line itself the ground is not sure
	p = Walking._out_of_hole(p, _lake) if _within(p, _lake) else p
	var shore := _shore_about(p)
	return p if shore.is_empty() else Walking._out_of_hole(p, shore)


## The camera goes higher where the raised ground would stand between it and the player.
func sight_pitch(look: Vector3, chest: Vector3, yaw: float, pitch: float, far: float) -> float:
	var tilt := pitch
	while tilt < 1.25 and far < 60.0:
		var eye := look + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * far
		var clear := true
		for i in range(1, 13):
			var at := chest.lerp(eye, i / 12.0)
			if at.y < _ground_height(Vector2(at.x, at.z)) + 0.2:
				clear = false
				break
		if clear:
			break
		tilt += 0.08
	return tilt


## A tree between the player and the camera is left out, above its foot; a fall there is thinned.
func clear_view(from: Vector3, to: Vector3) -> void:
	var near := from.distance_to(to) <= 45.0  # not when looking at the whole island
	super(from if near else Vector3(1e5, 0, 1e5), to if near else Vector3(1e5, 1, 1e5))
	var chest := from + Vector3.DOWN * (look_height - 0.8)
	for curtain: Array in _curtains:
		var veil := 0.3 if near and (curtain[0] as AABB).intersects_segment(chest, to) != null else 1.0
		for water: ShaderMaterial in curtain[1]:
			water.set_shader_parameter("veil", veil)
	var hero := from
	var eye := to
	if from.distance_to(to) > 45.0:  # looking at the whole island
		hero = Vector3(1e5, 0, 1e5)
		eye = hero
	# up the Watchtree its crown stands all about the player: a way is left through the leaves
	var aloft := walker.y - _ground_height(Vector2(walker.x, walker.z)) > 5.0
	for material in _materials:
		material.set_shader_parameter("window", 4.5 if aloft else 0.0)
		material.set_shader_parameter("forest_hero", hero)
		material.set_shader_parameter("forest_eye", eye)
		material.set_shader_parameter("clearing", clearing)
