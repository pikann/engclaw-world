## Sproutsong Farm: Grandpa Moss's farm on its own island, as big as the town square. A stream runs
## from the windmill hill round the ancient tree's islet and off the front. The player learns here and
## plants at home, so its crops are only scenery. The ground, the collision shapes and the places of the
## models that stand on it were made together.
class_name FarmArea
extends Area

const SCENE := preload("res://assets/sproutsong/farm.glb")
const LAYOUT := "res://assets/sproutsong/layout.json"
const WATER := preload("res://src/world/farm_water.gdshader")
const MODELS := "res://assets/sproutsong/models/%s.glb"
const PATCH := 12.0      # what is strewn is drawn a patch of ground at a time, so each is lit by its own lamps
const PUFFS := 6         # of smoke from Moss's chimney
const HOUSE := 0         # places among the buildings
const TREE := 1
const MILL := 4
const WHEEL_HOUSE := 5

var _chimes: Array[Node3D] = []  # each hung from its own point, to swing
var _notes: Array[Node3D] = []
var _hens: Array[Node3D] = []
var _sheep: Array[Node3D] = []
var _hill: Dictionary  # the windmill's: how high it is, place by place, and its path
var _sails: Node3D
var _wheel: Node3D
var _puffs: Array[MeshInstance3D] = []
var _chimney := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	var farm := SCENE.instantiate()
	add_child(farm)
	add_floors(farm)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	circles = layout.circles
	rects = layout.rects
	room = layout.room
	rim = _line(layout.rim)
	holes = layout.holes.map(_line)
	seats = layout.seats
	_hill = layout.hill
	_stand(farm, layout.models)
	add_buildings(farm, layout.buildings, "cut_%d")  # the houses and the trees
	_pour(farm)
	_strew(layout.strewn)
	for i in layout.chimes.size():
		_chimes.append(_hang(farm, "chime%d" % i, _point(layout.chimes[i]), TREE))
	for i in layout.notes.size():
		_notes.append(_hang(farm, "note%d" % i, _point(layout.notes[i]), TREE))
	_sails = _turning("sails", _point(layout.sails), MILL)
	_wheel = _turning("paddles", _point(layout.wheel), WHEEL_HOUSE)  # the water wheel's
	for at: Array in layout.hens:
		_hens.append(_animal("hen", at))
	for at: Array in layout.sheep:
		_sheep.append(_animal("sheep", at))
	_chimney = _point(layout.smoke)
	_light_the_hearth()
	spawn = Vector2(layout.arrive[0], layout.arrive[1])
	start_view = Vector3(-1.1, 0.45, 15.0)
	look_height = 1.8
	doors = [{"at": Vector2(layout.gate[0], layout.gate[1]), "to": "town", "spawn": TownArea.FROM_FARM,
		"facing": -PI / 2, "label": "go to the square"}]
	daylight = Daylight.new()
	for at: Array in layout.lamps:
		daylight.add_lamp(_point(at), Color("ffb35c"), 3.8, 0.0, 1.4)
	add_child(daylight)
	add_townsfolk("farm")


## The windmill's hill is climbed by its path: its ground is a grid of heights, and walls keep
## everyone to the path and the top.
func floor_height(p: Vector2) -> float:
	var cell: Vector2 = (p - Vector2(_hill.from[0], _hill.from[1])) / float(_hill.step)
	var cols := int(_hill.cols)
	if cell.x < 0.0 or cell.y < 0.0 or cell.x >= cols - 1 or cell.y >= int(_hill.rows) - 1:
		return super(p)
	var at := Vector2i(cell)
	var t := cell - Vector2(at)
	var i := at.y * cols + at.x
	var h: Array = _hill.heights
	var height := lerpf(lerpf(h[i], h[i + 1], t.x), lerpf(h[i + cols], h[i + cols + 1], t.x), t.y)
	return maxf(height, super(p))


static func _line(points: Array) -> PackedVector2Array:
	return PackedVector2Array(points.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))


static func _point(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


## Sets the stream, the pool on the hill and the two waterfalls running.
func _pour(model: Node) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i)
			if not own or own.resource_name != "s_water":
				continue
			var water := ShaderMaterial.new()
			water.shader = WATER
			var falling := String(mesh.get_parent().name).contains("fall")
			var low := (mesh.global_transform * mesh.get_aabb()).position.y
			water.set_shader_parameter("falling", falling)
			if falling and low < -2.0:  # the fall off the island ends in the air
				water.set_shader_parameter("ends_at", low)
			mesh.set_surface_override_material(i, water)


## Stands the models that are one of a kind. What is high in a building goes under its "cut_" node, to
## be cleared from the camera's way.
func _stand(farm: Node3D, models: Array) -> void:
	for entry: Array in models:  # [name, x, y, z, turn, scale, building or -1]
		var model := _model(entry[0])
		model.position = Vector3(entry[1], entry[2], entry[3])
		model.rotation.y = entry[4]
		model.scale = Vector3.ONE * entry[5]
		farm.add_child(model)
		var building := int(entry[6])
		if building < 0:
			continue
		var holder: Node3D = farm.find_child("cut_%d" % building, true, false)
		if not holder:
			holder = Node3D.new()
			holder.name = "cut_%d" % building
			farm.add_child(holder)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).begins_with("base"):
				mesh.reparent(holder)


static func _model(called: String) -> Node3D:
	return load(MODELS % called).instantiate()


## Puts out what there are many of, all of one kind in one patch of ground drawn together.
func _strew(strewn: Dictionary) -> void:
	for called: String in strewn:
		var patches := {}  # patch -> where they stand
		for at: Array in strewn[called]:  # [x, y, z, turn, scale, stretch along it]
			var turned := Basis(Vector3.UP, at[3]) * Basis.from_scale(Vector3(at[4] * at[5], at[4], at[4]))
			var patch := Vector2i(floori(at[0] / PATCH), floori(at[2] / PATCH))
			patches.get_or_add(patch, []).append(Transform3D(turned, Vector3(at[0], at[1], at[2])))
		var model := _model(called)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var own := Transform3D.IDENTITY  # where the part is within the model
			var node: Node3D = part
			while node != model:
				own = node.transform * own
				node = node.get_parent()
			for places: Array in patches.values():
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.mesh = part.mesh
				many.instance_count = places.size()
				for i in places.size():
					many.set_instance_transform(i, places[i] * own)
				var drawn := MultiMeshInstance3D.new()
				drawn.multimesh = many
				add_child(drawn)
		model.free()


## A model that goes round about its own middle, part of a building and hidden with it.
func _turning(called: String, at: Vector3, building: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	var model := _model(called)
	pivot.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		buildings[building].meshes.append(mesh)
	return pivot


## A hen or a sheep at [x, z, facing], on a point of its own to move about.
func _animal(called: String, at: Array) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(at[0], 0, at[1])
	pivot.rotation.y = at[2]
	add_child(pivot)
	pivot.add_child(_model(called))
	return pivot


func _light_the_hearth() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	for i in PUFFS:
		var puff := MeshInstance3D.new()
		var haze := StandardMaterial3D.new()
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.albedo_color = Color(0.93, 0.92, 0.9, 0.0)
		puff.mesh = ball
		puff.material_override = haze
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_puffs.append(puff)
		buildings[HOUSE].meshes.append(puff)


## Gives a part of the ground's model a point to turn about. The model keeps what is low in it apart
## from the rest, so there may be two pieces. Those of a building are hidden with it.
func _hang(model: Node, part: String, at: Vector3, building := -1) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	add_child(pivot)
	for holder: String in ["cut_", "base_"]:
		var piece: Node3D = model.find_child(holder + part, true, false)
		if not piece:
			continue
		if building >= 0:
			for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				if mesh not in buildings[building].meshes:
					buildings[building].meshes.append(mesh)
		piece.reparent(pivot)
	return pivot


## The farm is busy: the chimes swing and the notes drift, the sails and the wheel go round, the hens
## peck and the sheep look about.
func _process(delta: float) -> void:
	_time += delta
	for i in _chimes.size():
		_chimes[i].rotation = Vector3(sin(_time * 1.3 + i * 2.0) * 0.07, 0, sin(_time * 1.1 + i) * 0.07)
	for i in _notes.size():
		_notes[i].position.y += cos(_time * 1.2 + i * 1.7) * 0.22 * delta
		_notes[i].rotation.y += delta * (0.6 if i % 2 else -0.5)
	_sails.rotation.z += delta * 0.45
	_wheel.rotation.x += delta * 0.7
	for i in _hens.size():
		var busy := maxf(0.0, sin(_time * 0.9 + i * 2.3))  # pecking comes in bouts
		_hens[i].rotation.x = busy * absf(sin(_time * 7.0 + i)) * 0.45
	for i in _sheep.size():  # its head is the model's, so the whole of it looks about
		(_sheep[i].get_child(0) as Node3D).rotation.y = sin(_time * 0.35 + i * 2.1) * 0.16
	for i in _puffs.size():
		var age := fposmod(_time * 0.22 + float(i) / PUFFS, 1.0)
		_puffs[i].position = _chimney + Vector3(age * age * 0.9 + sin(_time + i) * 0.06, age * 2.2, 0)
		_puffs[i].scale = Vector3.ONE * (0.22 + age * 0.5)
		(_puffs[i].material_override as StandardMaterial3D).albedo_color.a = minf(age * 5.0, 1.0 - age) * 0.6
